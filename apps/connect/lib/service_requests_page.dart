import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:timezone/data/latest_all.dart' as zone_data;
import 'package:timezone/timezone.dart' as tz;

import 'account_api.dart';
import 'assets_api.dart' show Json, formatPrice;

const _statuses = {
  'RECEIVED': 'Received',
  'AWAITING_CUSTOMER': 'Awaiting customer',
  'AWAITING_PROVIDER': 'Awaiting provider',
  'VISIT_CONFIRMED': 'Visit confirmed',
  'COMPLETED': 'Completed',
};

class _ServiceError implements Exception {
  const _ServiceError(this.status, this.message);
  final int status;
  final String message;
}

String _message(Object e) => e is _ServiceError
    ? e.message
    : 'Could not reach the service. Please try again.';

Future<Json> _service(
  String token,
  String path, {
  Map<String, String>? query,
  Json? body,
}) async {
  final uri = Uri.parse(
    '$apiOrigin/api/v1/me/services/$path',
  ).replace(queryParameters: query);
  final headers = {'Authorization': 'Bearer $token'};
  final response =
      await (body == null
              ? http.get(uri, headers: headers)
              : http.put(
                  uri,
                  headers: {...headers, 'Content-Type': 'application/json'},
                  body: jsonEncode(body),
                ))
          .timeout(const Duration(seconds: 15));
  final data = jsonDecode(utf8.decode(response.bodyBytes)) as Json;
  if (response.statusCode != 200) {
    throw _ServiceError(
      response.statusCode,
      response.statusCode == 401
          ? 'Sign in again to view your requests.'
          : data['message'] is String
          ? data['message']
          : 'Could not complete the request.',
    );
  }
  return data;
}

class ServiceRequestsPage extends StatefulWidget {
  const ServiceRequestsPage({super.key, required this.token});
  final String token;
  @override
  State<ServiceRequestsPage> createState() => _ServiceRequestsPageState();
}

class _ServiceRequestsPageState extends State<ServiceRequestsPage> {
  final items = <Json>[];
  bool incoming = false, loading = false, retryMore = false;
  int? next;
  int revision = 0;
  String? error;
  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load({bool more = false}) async {
    final request = ++revision;
    setState(() {
      loading = true;
      retryMore = more;
      error = null;
    });
    try {
      final data = await _service(
        widget.token,
        incoming ? 'incoming-requests' : 'requests',
        query: more ? {'before': next.toString()} : null,
      );
      if (!mounted || request != revision) return;
      setState(() {
        if (!more) items.clear();
        items.addAll((data['items'] as List).cast<Json>());
        next = data['nextCursor'] as int?;
      });
    } catch (e) {
      if (mounted && request == revision) setState(() => error = _message(e));
    } finally {
      if (mounted && request == revision) setState(() => loading = false);
    }
  }

  Future<void> open(Json row) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => _VisitPage(token: widget.token, summary: row),
      ),
    );
    if (mounted) await load();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Service requests'),
      actions: [
        IconButton(
          tooltip: 'Refresh requests',
          onPressed: loading ? null : () => load(),
          icon: const Icon(Icons.refresh),
        ),
      ],
    ),
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: Column(
            children: [
              SegmentedButton<bool>(
                segments: const [
                  ButtonSegment(value: false, label: Text('My requests')),
                  ButtonSegment(value: true, label: Text('Incoming')),
                ],
                selected: {incoming},
                onSelectionChanged: (value) {
                  if (incoming == value.single) return;
                  setState(() {
                    incoming = value.single;
                    items.clear();
                    next = null;
                  });
                  load();
                },
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    for (final item in items)
                      Card(
                        child: ListTile(
                          leading: const Icon(
                            Icons.home_repair_service_outlined,
                          ),
                          title: Text(item['title']),
                          subtitle: Text(
                            "${item['serviceName']} · ${item['area']}\n${_statuses[item['status']] ?? item['status']}",
                          ),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: loading ? null : () => open(item),
                        ),
                      ),
                    if (loading)
                      const LinearProgressIndicator()
                    else if (error != null) ...[
                      Text(error!),
                      TextButton(
                        onPressed: () => load(more: retryMore),
                        child: const Text('Try again'),
                      ),
                    ] else if (items.isEmpty)
                      Text(
                        incoming
                            ? 'No incoming requests.'
                            : 'You have no service requests yet.',
                      )
                    else if (next != null)
                      TextButton(
                        onPressed: () => load(more: true),
                        child: const Text('More requests'),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _VisitPage extends StatefulWidget {
  const _VisitPage({required this.token, required this.summary});
  final String token;
  final Json summary;
  @override
  State<_VisitPage> createState() => _VisitPageState();
}

class _VisitPageState extends State<_VisitPage> {
  String get path => "conversations/${widget.summary['id']}";
  late Future<Json> thread = fetch();
  Future<Json> fetch() => _service(widget.token, path, query: {'limit': '1'});
  bool writing = false;
  String? notice;
  void refresh() {
    setState(() {
      thread = fetch();
    });
  }

  Future<void> write(String suffix, Json body) async {
    if (writing) return;
    setState(() {
      writing = true;
      notice = null;
    });
    try {
      await _service(widget.token, '$path/visit-proposals/$suffix', body: body);
    } catch (e) {
      if (mounted) {
        notice = e is _ServiceError
            ? e.message
            : 'Confirmation unavailable. Check the latest visit details before trying again.';
      }
    } finally {
      if (mounted) {
        setState(() {
          writing = false;
          thread = fetch();
        });
      }
    }
  }

  Future<void> propose(Json? latest) async {
    final body = await Navigator.of(context).push<Json>(
      MaterialPageRoute(
        builder: (_) => _VisitEditor(
          initialZone:
              latest?['timeZone'] ??
              (widget.summary['marketCode'] == 'TZ'
                  ? 'Africa/Dar_es_Salaam'
                  : 'UTC'),
          fixedZone: latest != null,
        ),
      ),
    );
    if (mounted && body != null) {
      await write("${(latest?['revision'] as int? ?? 0) + 1}", body);
    }
  }

  @override
  void initState() {
    super.initState();
    if (tz.timeZoneDatabase.locations.isEmpty) zone_data.initializeTimeZones();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text("Request #${widget.summary['id']}"),
      actions: [
        IconButton(
          tooltip: 'Refresh visit',
          onPressed: writing ? null : refresh,
          icon: const Icon(Icons.refresh),
        ),
      ],
    ),
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: FutureBuilder<Json>(
            future: thread,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const Center(child: CircularProgressIndicator());
              }
              if (snapshot.hasError) {
                return Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(_message(snapshot.error!)),
                    TextButton(
                      onPressed: refresh,
                      child: const Text('Try again'),
                    ),
                  ],
                );
              }
              final data = snapshot.requireData;
              final job = data['request'] as Json;
              final latest = (job['visitProposals'] as List)
                  .cast<Json>()
                  .firstOrNull;
              final role = data['viewerRole'];
              final closed =
                  job['status'] == 'COMPLETED' ||
                  job['status'] == 'VISIT_CONFIRMED';
              final start = latest == null
                  ? null
                  : DateTime.parse(latest['startsAt']);
              return ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Text(
                    job['title'],
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  Text(job['description']),
                  const SizedBox(height: 12),
                  Text("${job['providerName']} · ${job['serviceName']}"),
                  Text(widget.summary['area']),
                  Text(
                    "Starting price · ${formatPrice(widget.summary['currency'], widget.summary['startingPrice'])}",
                  ),
                  if (job['preferredTime'] != null)
                    Text("Preferred time · ${job['preferredTime']}"),
                  const Divider(),
                  Text(
                    _statuses[job['status']] ?? job['status'],
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  if (latest != null)
                    Card(
                      child: ListTile(
                        leading: const Icon(Icons.event_outlined),
                        title: Text(
                          _visitTime(context, start!, latest['timeZone']),
                        ),
                        subtitle: Text(
                          [
                            latest['timeZone'],
                            if (latest['note'] != null) latest['note'],
                          ].join('\n'),
                        ),
                      ),
                    ),
                  if (notice != null) Text(notice!),
                  if (writing)
                    const LinearProgressIndicator()
                  else if (!closed) ...[
                    if (latest != null &&
                        latest['proposedBy'] != role &&
                        start!.isAfter(DateTime.now()))
                      FilledButton(
                        onPressed: () =>
                            write("${latest['revision']}/confirmation", {}),
                        child: const Text('Confirm visit'),
                      ),
                    if (role == 'PROVIDER' || latest != null)
                      OutlinedButton.icon(
                        onPressed: () => propose(latest),
                        icon: const Icon(Icons.edit_calendar),
                        label: Text(
                          latest == null
                              ? 'Propose a visit'
                              : 'Suggest another time',
                        ),
                      ),
                  ],
                ],
              );
            },
          ),
        ),
      ),
    ),
  );
}

String _visitTime(BuildContext context, DateTime utc, String zone) {
  final date = tz.TZDateTime.from(utc, tz.getLocation(zone));
  final locale = MaterialLocalizations.of(context);
  return '${locale.formatMediumDate(date)} · ${locale.formatTimeOfDay(TimeOfDay.fromDateTime(date), alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context))} ${date.timeZoneName}';
}

class _VisitEditor extends StatefulWidget {
  const _VisitEditor({required this.initialZone, required this.fixedZone});
  final String initialZone;
  final bool fixedZone;
  @override
  State<_VisitEditor> createState() => _VisitEditorState();
}

class _VisitEditorState extends State<_VisitEditor> {
  late String zone = widget.initialZone;
  DateTime get today {
    final d = tz.TZDateTime.now(tz.getLocation(zone));
    return DateTime(d.year, d.month, d.day);
  }

  late DateTime date = DateTime(today.year, today.month, today.day + 1);
  TimeOfDay time = const TimeOfDay(hour: 9, minute: 0);
  final note = TextEditingController();
  String? error;
  @override
  void dispose() {
    note.dispose();
    super.dispose();
  }

  void submit() {
    final d = tz.TZDateTime(
      tz.getLocation(zone),
      date.year,
      date.month,
      date.day,
      time.hour,
      time.minute,
    );
    if (d.hour != time.hour ||
        d.minute != time.minute ||
        d.day != date.day ||
        !d.isAfter(DateTime.now())) {
      setState(() => error = 'Choose a valid future time in the service area.');
      return;
    }
    Navigator.pop(context, {
      'startsAt': d.toUtc().toIso8601String(),
      'timeZone': zone,
      if (note.text.trim().isNotEmpty) 'note': note.text.trim(),
    });
  }

  @override
  Widget build(BuildContext context) {
    final locale = MaterialLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Visit proposal')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 580),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                ListTile(
                  title: const Text('Service time zone'),
                  subtitle: Text(zone),
                  trailing: widget.fixedZone
                      ? null
                      : const Icon(Icons.expand_more),
                  onTap: widget.fixedZone
                      ? null
                      : () async {
                          final selected = await showSearch<String?>(
                            context: context,
                            delegate: _ZoneSearch(),
                          );
                          if (mounted && selected != null) {
                            setState(() {
                              zone = selected;
                              error = null;
                            });
                          }
                        },
                ),
                ListTile(
                  title: const Text('Visit date'),
                  subtitle: Text(locale.formatMediumDate(date)),
                  trailing: const Icon(Icons.calendar_today),
                  onTap: () async {
                    final first = today;
                    final selected = await showDatePicker(
                      context: context,
                      initialDate: date.isBefore(first) ? first : date,
                      firstDate: first,
                      lastDate: DateTime(9999, 12, 31),
                    );
                    if (mounted && selected != null) {
                      setState(() {
                        date = selected;
                        error = null;
                      });
                    }
                  },
                ),
                ListTile(
                  title: const Text('Visit time'),
                  subtitle: Text(time.format(context)),
                  trailing: const Icon(Icons.schedule),
                  onTap: () async {
                    final selected = await showTimePicker(
                      context: context,
                      initialTime: time,
                    );
                    if (mounted && selected != null) {
                      setState(() {
                        time = selected;
                        error = null;
                      });
                    }
                  },
                ),
                TextField(
                  controller: note,
                  maxLength: 500,
                  decoration: const InputDecoration(
                    labelText: 'Visit note (optional)',
                  ),
                ),
                if (error != null) Text(error!),
                FilledButton(
                  onPressed: submit,
                  child: const Text('Send proposal'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ZoneSearch extends SearchDelegate<String?> {
  _ZoneSearch() : super(searchFieldLabel: 'Search time zones');
  @override
  List<Widget> buildActions(BuildContext context) => [
    IconButton(
      tooltip: 'Clear',
      icon: const Icon(Icons.clear),
      onPressed: () => query = '',
    ),
  ];
  @override
  Widget buildLeading(BuildContext context) =>
      BackButton(onPressed: () => close(context, null));
  @override
  Widget buildResults(BuildContext context) => buildSuggestions(context);
  @override
  Widget buildSuggestions(BuildContext context) {
    final zones =
        tz.timeZoneDatabase.locations.keys
            .where(
              (z) =>
                  (z == 'UTC' || z.contains('/')) &&
                  z.toLowerCase().contains(query.trim().toLowerCase()),
            )
            .toList()
          ..sort();
    return ListView.builder(
      itemCount: zones.length,
      itemBuilder: (context, i) => ListTile(
        title: Text(zones[i]),
        onTap: () => close(context, zones[i]),
      ),
    );
  }
}
