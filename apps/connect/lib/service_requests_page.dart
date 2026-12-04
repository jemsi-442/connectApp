import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:timezone/data/latest_all.dart' as zone_data;
import 'package:timezone/timezone.dart' as tz;

import 'account_api.dart';
import 'food_orders_page.dart' show FoodTrackingPage;
import 'assets_api.dart' show Json, formatPrice, newClientKey;

part 'service_conversation.dart';
part 'listing_inquiry_page.dart';
part 'service_message_context.dart';
part 'service_inbox.dart';
part 'notifications_page.dart';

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
}) => _memberRequest(token, 'services/$path', query: query, body: body);

Future<Json> _memberRequest(
  String token,
  String path, {
  Map<String, String>? query,
  Json? body,
}) async {
  final uri = Uri.parse(
    '$apiOrigin/api/v1/me/$path',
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
  if (response.statusCode == 204) return {};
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
        builder: (_) =>
            _VisitPage(token: widget.token, requestId: row['id'], summary: row),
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

class _ViewRequestButton extends StatelessWidget {
  const _ViewRequestButton({required this.token, required this.requestId});
  final String token;
  final int requestId;

  @override
  Widget build(BuildContext context) => TextButton(
    onPressed: () => Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => _VisitPage(token: token, requestId: requestId),
      ),
    ),
    child: const Text('View request'),
  );
}

class _VisitPage extends StatefulWidget {
  const _VisitPage({
    required this.token,
    required this.requestId,
    this.summary,
  });
  final int requestId;
  final String token;
  final Json? summary;
  @override
  State<_VisitPage> createState() => _VisitPageState();
}

class _VisitPageState extends State<_VisitPage> {
  late Json? summary = widget.summary;
  String get path => 'conversations/${widget.requestId}';
  late Future<Json> thread = fetch();
  Future<Json> fetch() async {
    final data = await _service(widget.token, path, query: {'limit': '1'});
    if (summary == null && mounted) {
      final collection = data['viewerRole'] == 'PROVIDER'
          ? 'incoming-requests'
          : 'requests';
      summary = await _service(widget.token, '$collection/${widget.requestId}');
    }
    return data;
  }

  bool writing = false;
  String? notice;
  Json? reportDraft;
  void refresh() {
    setState(() {
      thread = fetch();
    });
  }

  Future<void> write(String endpoint, Json body) async {
    if (writing) return;
    setState(() {
      writing = true;
      notice = null;
    });
    try {
      await _service(widget.token, endpoint, body: body);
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
              (summary!['marketCode'] == 'TZ' ? 'Africa/Dar_es_Salaam' : 'UTC'),
          fixedZone: latest != null,
        ),
      ),
    );
    if (mounted && body != null) {
      await write(
        "$path/visit-proposals/${(latest?['revision'] as int? ?? 0) + 1}",
        body,
      );
    }
  }

  Future<void> report({required bool review}) async {
    final body = await Navigator.of(context).push<Json>(
      MaterialPageRoute(
        builder: (_) => _VisitReportForm(review: review, draft: reportDraft),
      ),
    );
    if (!mounted || body == null) return;
    reportDraft = body;
    final id = widget.requestId;
    await write(
      review ? 'requests/$id/review' : 'incoming-requests/$id/completion',
      body,
    );
  }

  @override
  void initState() {
    super.initState();
    if (tz.timeZoneDatabase.locations.isEmpty) zone_data.initializeTimeZones();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text("Request #${widget.requestId}"),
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
                  Text(summary!['area']),
                  Text(
                    "Starting price · ${formatPrice(summary!['currency'], summary!['startingPrice'])}",
                  ),
                  if (job['preferredTime'] != null)
                    Text("Preferred time · ${job['preferredTime']}"),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      icon: const Icon(Icons.chat_bubble_outline),
                      label: const Text('Messages'),
                      onPressed: writing
                          ? null
                          : () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => _ConversationPage(
                                  token: widget.token,
                                  path: 'services/$path',
                                  title: job['title'],
                                ),
                              ),
                            ),
                    ),
                  ),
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
                  if (job['workSummary'] != null) ...[
                    Text(
                      'Work summary',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    Text(job['workSummary']),
                  ],
                  if (job['review'] case final Json review)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.star),
                      title: Text("Customer rating · ${review['rating']}/5"),
                      subtitle: review['comment'] == null
                          ? null
                          : Text(review['comment']),
                    ),
                  if (notice != null) Text(notice!),
                  if (writing)
                    const LinearProgressIndicator()
                  else if (role == 'PROVIDER' &&
                      job['status'] == 'VISIT_CONFIRMED' &&
                      start != null)
                    _CompletionAction(
                      start: start,
                      onPressed: () => report(review: false),
                    )
                  else if (role == 'CUSTOMER' &&
                      job['status'] == 'COMPLETED' &&
                      job['review'] == null)
                    FilledButton(
                      onPressed: () => report(review: true),
                      child: const Text('Review service'),
                    )
                  else if (!closed) ...[
                    if (latest != null &&
                        latest['proposedBy'] != role &&
                        start!.isAfter(DateTime.now()))
                      FilledButton(
                        onPressed: () => write(
                          "$path/visit-proposals/${latest['revision']}/confirmation",
                          {},
                        ),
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

class _CompletionAction extends StatefulWidget {
  const _CompletionAction({required this.start, required this.onPressed});
  final DateTime start;
  final VoidCallback onPressed;
  @override
  State<_CompletionAction> createState() => _CompletionActionState();
}

class _CompletionActionState extends State<_CompletionAction> {
  Timer? timer;
  @override
  void initState() {
    super.initState();
    schedule();
  }

  @override
  void didUpdateWidget(_CompletionAction old) {
    super.didUpdateWidget(old);
    if (old.start != widget.start) schedule();
  }

  void schedule() {
    timer?.cancel();
    final delay = widget.start.difference(DateTime.now());
    if (delay <= Duration.zero) return;
    // Browser timers have a limited maximum delay.
    timer = Timer(
      delay > const Duration(days: 1) ? const Duration(days: 1) : delay,
      () {
        setState(() {});
        schedule();
      },
    );
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.start.isAfter(DateTime.now())) {
      return const Text(
        'You can record completed work after the visit starts.',
      );
    }
    return FilledButton(
      onPressed: widget.onPressed,
      child: const Text('Complete visit'),
    );
  }
}

class _VisitReportForm extends StatefulWidget {
  const _VisitReportForm({required this.review, this.draft});
  final bool review;
  final Json? draft;
  @override
  State<_VisitReportForm> createState() => _VisitReportFormState();
}

class _VisitReportFormState extends State<_VisitReportForm> {
  final form = GlobalKey<FormState>();
  late int? rating = widget.draft?['rating'];
  late final details = TextEditingController(
    text: widget.draft?[widget.review ? 'comment' : 'workSummary'],
  );
  @override
  void dispose() {
    details.dispose();
    super.dispose();
  }

  void submit() {
    if (!form.currentState!.validate()) return;
    final text = details.text.trim();
    Navigator.pop(
      context,
      widget.review
          ? {'rating': rating, if (text.isNotEmpty) 'comment': text}
          : {'workSummary': text},
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(widget.review ? 'Review service' : 'Complete visit'),
    ),
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 600),
          child: Form(
            key: form,
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (widget.review) ...[
                    const Text(
                      'Your rating and comment will appear publicly with your name.',
                    ),
                    FormField<int>(
                      initialValue: rating,
                      validator: (v) => v == null ? 'Choose a rating.' : null,
                      builder: (field) => Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Wrap(
                            children: [
                              for (int n = 1; n <= 5; n++)
                                IconButton(
                                  isSelected: n == field.value,
                                  tooltip: n == 1 ? '1 star' : '$n stars',
                                  icon: Icon(
                                    n <= (field.value ?? 0)
                                        ? Icons.star
                                        : Icons.star_outline,
                                  ),
                                  onPressed: () {
                                    rating = n;
                                    field.didChange(n);
                                  },
                                ),
                            ],
                          ),
                          if (field.errorText != null)
                            Text(
                              field.errorText!,
                              style: TextStyle(
                                color: Theme.of(context).colorScheme.error,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                  TextFormField(
                    controller: details,
                    maxLines: 4,
                    maxLength: widget.review ? 1000 : 2000,
                    decoration: InputDecoration(
                      labelText: widget.review
                          ? 'Comment (optional)'
                          : 'Work summary',
                      border: const OutlineInputBorder(),
                    ),
                    validator: (value) =>
                        !widget.review && (value ?? '').trim().isEmpty
                        ? 'Describe the work you completed.'
                        : null,
                  ),
                  FilledButton(
                    onPressed: submit,
                    child: Text(
                      widget.review ? 'Publish review' : 'Save completion',
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
