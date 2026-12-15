import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:timezone/data/latest_all.dart' as zone_data;
import 'package:timezone/timezone.dart' as tz;

import 'account_api.dart';
import 'desktop_layout.dart'
    show
        connectPageBar,
        isDesktop,
        HomeArea,
        MarketplaceCards,
        ServiceDetailLayout;
import 'food_orders_page.dart' show FoodTrackingPage;
import 'assets_api.dart' show Json, formatPrice, newClientKey;
import 'assets_page.dart' show openConversationListing;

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

Future<Json> readMemberPage(
  String token,
  String path, {
  Map<String, String>? query,
}) => _memberRequest(token, path, query: query);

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
  String status = '';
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
        query: {
          if (status.isNotEmpty) 'status': status,
          if (more) 'before': next.toString(),
        },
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

  void select({required bool incomingFolder, required String statusFilter}) {
    if (incomingFolder == incoming && statusFilter == status) return;
    setState(() {
      incoming = incomingFolder;
      status = statusFilter;
      items.clear();
      next = null;
    });
    load();
  }

  Widget requestCard(Json item) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final state = item['status'] as String;
    final (icon, background, foreground) = switch (state) {
      'COMPLETED' || 'VISIT_CONFIRMED' => (
        state == 'COMPLETED' ? Icons.task_alt : Icons.event_available_outlined,
        const Color(0xffe4f5ed),
        const Color(0xff175737),
      ),
      'AWAITING_CUSTOMER' || 'AWAITING_PROVIDER' => (
        Icons.schedule,
        const Color(0xfffff1d6),
        const Color(0xff754900),
      ),
      _ => (
        Icons.inbox_outlined,
        colors.primaryContainer,
        colors.onPrimaryContainer,
      ),
    };
    final party = item['providerName'] as String?;
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => open(item),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 12,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    "Request #${item['id']}",
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: background,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 4,
                      ),
                      child: Wrap(
                        spacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Icon(icon, size: 16, color: foreground),
                          Text(
                            _statuses[state] ?? state,
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: foreground,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      item['title'],
                      style: theme.textTheme.titleLarge,
                    ),
                  ),
                  Icon(Icons.chevron_right, color: colors.primary),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                [
                  item['serviceName'],
                  if (!incoming && party != null) party,
                ].join(' · '),
              ),
              const Divider(height: 24),
              Wrap(
                spacing: 16,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(item['area'], style: theme.textTheme.bodyMedium),
                  if (item['startingPrice'] != null && item['currency'] != null)
                    Text(
                      "From ${formatPrice(item['currency'], item['startingPrice'])}",
                      style: theme.textTheme.titleSmall?.copyWith(
                        color: colors.primary,
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      backgroundColor: const Color(0xfff5f8fd),
      appBar: connectPageBar(
        context,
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
            constraints: const BoxConstraints(maxWidth: 1100),
            child: ListView(
              key: ValueKey((incoming, status)),
              padding: EdgeInsets.all(isDesktop(context) ? 24 : 16),
              children: [
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  runSpacing: 10,
                  spacing: 12,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    SegmentedButton<bool>(
                      showSelectedIcon: false,
                      segments: const [
                        ButtonSegment(value: false, label: Text('My requests')),
                        ButtonSegment(value: true, label: Text('Incoming')),
                      ],
                      selected: {incoming},
                      onSelectionChanged: (value) => select(
                        incomingFolder: value.single,
                        statusFilter: status,
                      ),
                    ),
                    PopupMenuButton<String>(
                      tooltip: 'Filter by status',
                      initialValue: status,
                      onSelected: (value) =>
                          select(incomingFolder: incoming, statusFilter: value),
                      itemBuilder: (_) => [
                        for (final entry in {
                          '': 'All statuses',
                          ..._statuses,
                        }.entries)
                          CheckedPopupMenuItem(
                            value: entry.key,
                            checked: entry.key == status,
                            child: Text(entry.value),
                          ),
                      ],
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          vertical: 12,
                          horizontal: 4,
                        ),
                        child: Wrap(
                          spacing: 6,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Icon(
                              Icons.filter_list,
                              color: theme.colorScheme.primary,
                              size: 20,
                            ),
                            Text(
                              _statuses[status] ?? 'All statuses',
                              style: theme.textTheme.titleSmall,
                            ),
                            const Icon(Icons.expand_more, size: 18),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                if (items.isNotEmpty)
                  MarketplaceCards(
                    children: [for (final item in items) requestCard(item)],
                  ),
                if (loading)
                  const LinearProgressIndicator(
                    semanticsLabel: 'Loading requests',
                  )
                else if (error != null)
                  Card(
                    margin: EdgeInsets.zero,
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        children: [
                          Text(error!, textAlign: TextAlign.center),
                          TextButton(
                            onPressed: () => load(more: retryMore),
                            child: const Text('Try again'),
                          ),
                        ],
                      ),
                    ),
                  )
                else if (items.isEmpty)
                  Card(
                    margin: EdgeInsets.zero,
                    child: Padding(
                      padding: const EdgeInsets.all(28),
                      child: Column(
                        children: [
                          Icon(
                            Icons.assignment_outlined,
                            size: 32,
                            color: theme.colorScheme.primary,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            status.isNotEmpty
                                ? 'No requests with this status.'
                                : incoming
                                ? 'No incoming requests.'
                                : 'You have no service requests yet.',
                            style: theme.textTheme.titleMedium,
                            textAlign: TextAlign.center,
                          ),
                          if (status.isNotEmpty)
                            TextButton(
                              onPressed: () => select(
                                incomingFolder: incoming,
                                statusFilter: '',
                              ),
                              child: const Text('Show all statuses'),
                            ),
                        ],
                      ),
                    ),
                  )
                else if (next != null)
                  TextButton(
                    onPressed: () => load(more: true),
                    child: const Text('More requests'),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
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

  Future<void> propose(Json job, Json? latest) async {
    final body = await Navigator.of(context).push<Json>(
      MaterialPageRoute(
        builder: (_) => _VisitEditor(
          initialZone:
              latest?['timeZone'] ??
              (summary!['marketCode'] == 'TZ' ? 'Africa/Dar_es_Salaam' : 'UTC'),
          requestTitle: job['title'],
          providerName: job['providerName'],
          area: summary!['area'],
          previousStart: latest == null
              ? null
              : DateTime.parse(latest['startsAt']),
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

  Future<void> report(Json job, {required bool review}) async {
    final body = await Navigator.of(context).push<Json>(
      MaterialPageRoute(
        builder: (_) => _VisitReportForm(
          requestId: widget.requestId,
          job: job,
          area: summary!['area'],
          review: review,
          draft: reportDraft,
        ),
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

  Widget requestSummary(Json job) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final receipt = summary!;
    return Card(
      clipBehavior: Clip.antiAlias,
      margin: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ColoredBox(
            color: colors.primaryContainer,
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    job['serviceName'],
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: colors.primary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(job['title'], style: theme.textTheme.headlineSmall),
                  const SizedBox(height: 4),
                  Text(job['providerName'], style: theme.textTheme.bodyLarge),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(job['description'], style: theme.textTheme.bodyLarge),
                const Divider(height: 24),
                Row(
                  children: [
                    Icon(
                      Icons.place_outlined,
                      color: colors.onSurfaceVariant,
                      size: 18,
                    ),
                    const SizedBox(width: 6),
                    Expanded(child: Text(receipt['area'])),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  "Starting price · ${formatPrice(receipt['currency'], receipt['startingPrice'])}",
                  style: theme.textTheme.titleSmall,
                ),
                if (job['preferredTime'] != null) ...[
                  const SizedBox(height: 8),
                  Text("Preferred time · ${job['preferredTime']}"),
                ],
                const SizedBox(height: 16),
                OutlinedButton.icon(
                  icon: const Icon(Icons.chat_bubble_outline, size: 18),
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
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget visitCard(Json job, String role) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final latest = (job['visitProposals'] as List).cast<Json>().firstOrNull;
    final start = latest == null ? null : DateTime.parse(latest['startsAt']);
    final completed = job['status'] == 'COMPLETED';
    final confirmed = job['status'] == 'VISIT_CONFIRMED';
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Service visit', style: theme.textTheme.headlineSmall),
            const SizedBox(height: 8),
            Row(
              children: [
                Icon(
                  completed
                      ? Icons.task_alt
                      : confirmed
                      ? Icons.event_available_outlined
                      : Icons.schedule,
                  size: 18,
                  color: colors.primary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _statuses[job['status']] ?? job['status'],
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: colors.primary,
                    ),
                  ),
                ),
              ],
            ),
            if (latest != null) ...[
              const Divider(height: 24),
              Text(
                confirmed || completed
                    ? 'Scheduled visit'
                    : latest['proposedBy'] == role
                    ? 'Your proposed time'
                    : role == 'CUSTOMER'
                    ? 'Time proposed by provider'
                    : 'Time proposed by customer',
                style: theme.textTheme.labelLarge,
              ),
              const SizedBox(height: 4),
              Text(
                _visitTime(context, start!, latest['timeZone']),
                style: theme.textTheme.titleLarge,
              ),
              Text(
                latest['timeZone'],
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
              if (latest['note'] != null) ...[
                const SizedBox(height: 8),
                Text(latest['note']),
              ],
            ] else if (!completed && !confirmed) ...[
              const SizedBox(height: 8),
              Text(
                role == 'CUSTOMER'
                    ? 'Waiting for the provider to propose a visit.'
                    : 'Choose a visit time to send to the customer.',
              ),
            ],
            if (job['workSummary'] != null) ...[
              const Divider(height: 24),
              Text('Work summary', style: theme.textTheme.titleMedium),
              const SizedBox(height: 4),
              Text(job['workSummary']),
            ],
            if (job['review'] case final Json review)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(Icons.star_outline, color: colors.primary),
                title: Text("Customer rating · ${review['rating']}/5"),
                subtitle: review['comment'] == null
                    ? null
                    : Text(review['comment']),
              ),
            if (notice != null)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Semantics(
                  liveRegion: true,
                  child: Text(notice!, style: TextStyle(color: colors.error)),
                ),
              ),
            if (writing)
              const LinearProgressIndicator()
            else if (role == 'PROVIDER' && confirmed && start != null)
              Padding(
                padding: const EdgeInsets.only(top: 16),
                child: _CompletionAction(
                  start: start,
                  onPressed: () => report(job, review: false),
                ),
              )
            else if (role == 'CUSTOMER' && completed && job['review'] == null)
              Padding(
                padding: const EdgeInsets.only(top: 16),
                child: FilledButton(
                  onPressed: () => report(job, review: true),
                  child: const Text('Review service'),
                ),
              )
            else if (!confirmed &&
                !completed &&
                (role == 'PROVIDER' || latest != null)) ...[
              const SizedBox(height: 16),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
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
                  OutlinedButton.icon(
                    onPressed: () => propose(job, latest),
                    icon: const Icon(Icons.edit_calendar_outlined, size: 18),
                    label: Text(
                      latest == null
                          ? 'Propose a visit'
                          : 'Suggest another time',
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xfff5f8fd),
    appBar: connectPageBar(
      context,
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
      child: FutureBuilder<Json>(
        future: thread,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(_message(snapshot.error!)),
                  TextButton(
                    onPressed: refresh,
                    child: const Text('Try again'),
                  ),
                ],
              ),
            );
          }
          final data = snapshot.requireData;
          final job = data['request'] as Json;
          return ServiceDetailLayout(
            summary: requestSummary(job),
            content: visitCard(job, data['viewerRole']),
          );
        },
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
  const _VisitEditor({
    required this.initialZone,
    required this.requestTitle,
    required this.providerName,
    required this.area,
    this.previousStart,
  });
  final String initialZone, requestTitle, providerName, area;
  final DateTime? previousStart;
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

  Future<void> chooseZone() async {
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
  }

  Future<void> chooseDate() async {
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
  }

  Future<void> chooseTime() async {
    final selected = await showTimePicker(context: context, initialTime: time);
    if (mounted && selected != null) {
      setState(() {
        time = selected;
        error = null;
      });
    }
  }

  Widget scheduleField(
    IconData icon,
    String label,
    String value,
    VoidCallback? edit,
  ) {
    final theme = Theme.of(context);
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: theme.colorScheme.outlineVariant),
      ),
      leading: Icon(icon, color: theme.colorScheme.primary),
      title: Text(label, style: theme.textTheme.labelMedium),
      subtitle: Text(value, style: theme.textTheme.titleMedium),
      trailing: Icon(
        edit == null ? Icons.lock_outline : Icons.expand_more,
        size: 18,
      ),
      onTap: edit,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final previous = widget.previousStart;
    return Scaffold(
      backgroundColor: const Color(0xfff5f8fd),
      appBar: connectPageBar(context, title: const Text('Visit proposal')),
      body: SafeArea(
        child: ServiceDetailLayout(
          summary: Card(
            margin: EdgeInsets.zero,
            clipBehavior: Clip.antiAlias,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ColoredBox(
                  color: colors.primaryContainer,
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.requestTitle,
                          style: theme.textTheme.headlineSmall,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          widget.providerName,
                          style: theme.textTheme.bodyLarge,
                        ),
                      ],
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            Icons.place_outlined,
                            size: 18,
                            color: colors.onSurfaceVariant,
                          ),
                          const SizedBox(width: 6),
                          Expanded(child: Text(widget.area)),
                        ],
                      ),
                      if (previous != null) ...[
                        const Divider(height: 24),
                        Text(
                          'Current proposal',
                          style: theme.textTheme.labelLarge,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _visitTime(context, previous, widget.initialZone),
                          style: theme.textTheme.titleMedium,
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
          content: Card(
            margin: EdgeInsets.zero,
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    previous == null
                        ? 'Propose a visit'
                        : 'Suggest another time',
                    style: theme.textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 16),
                  scheduleField(
                    Icons.public,
                    'Service time zone',
                    zone.replaceAll('_', ' '),
                    previous == null ? chooseZone : null,
                  ),
                  const SizedBox(height: 10),
                  scheduleField(
                    Icons.calendar_today_outlined,
                    'Visit date',
                    MaterialLocalizations.of(context).formatFullDate(date),
                    chooseDate,
                  ),
                  const SizedBox(height: 10),
                  scheduleField(
                    Icons.schedule,
                    'Visit time',
                    time.format(context),
                    chooseTime,
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: note,
                    maxLength: 500,
                    minLines: 2,
                    maxLines: 4,
                    decoration: InputDecoration(
                      labelText: 'Visit note (optional)',
                      alignLabelWithHint: true,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                  if (error != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Semantics(
                        liveRegion: true,
                        child: Text(
                          error!,
                          style: TextStyle(color: colors.error),
                        ),
                      ),
                    ),
                  FilledButton.icon(
                    onPressed: submit,
                    icon: const Icon(Icons.send_outlined, size: 18),
                    label: const Text('Send proposal'),
                  ),
                ],
              ),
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
    final search = query.trim().toLowerCase().replaceAll(' ', '_');
    final zones =
        tz.timeZoneDatabase.locations.keys
            .where(
              (z) =>
                  (z == 'UTC' || z.contains('/')) &&
                  z.toLowerCase().contains(search),
            )
            .toList()
          ..sort();
    if (zones.isEmpty) {
      return const Center(child: Text('No matching time zones.'));
    }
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
  const _VisitReportForm({
    required this.requestId,
    required this.job,
    required this.area,
    required this.review,
    this.draft,
  });
  final int requestId;
  final Json job;
  final String area;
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

  Widget requestCard(BuildContext context) {
    final theme = Theme.of(context);
    final job = widget.job;
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ColoredBox(
            color: theme.colorScheme.primaryContainer,
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Request #${widget.requestId}',
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: theme.colorScheme.primary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(job['title'], style: theme.textTheme.headlineSmall),
                  const SizedBox(height: 4),
                  Text(job['providerName'], style: theme.textTheme.bodyLarge),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(job['serviceName'], style: theme.textTheme.titleMedium),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Icon(
                      Icons.place_outlined,
                      size: 18,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: 6),
                    Expanded(child: Text(widget.area)),
                  ],
                ),
                if (widget.review && job['workSummary'] != null) ...[
                  const Divider(height: 24),
                  Text('Work summary', style: theme.textTheme.labelLarge),
                  const SizedBox(height: 4),
                  Text(job['workSummary']),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget ratingField(BuildContext context) {
    final theme = Theme.of(context);
    return FormField<int>(
      initialValue: rating,
      autovalidateMode: AutovalidateMode.onUserInteraction,
      validator: (value) => value == null ? 'Choose a rating.' : null,
      builder: (field) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            children: [
              for (var n = 1; n <= 5; n++)
                IconButton(
                  isSelected: field.value == n,
                  tooltip: n == 1 ? '1 star' : '$n stars',
                  iconSize: 32,
                  color: n <= (field.value ?? 0)
                      ? theme.colorScheme.primary
                      : theme.colorScheme.onSurfaceVariant,
                  icon: Icon(
                    n <= (field.value ?? 0)
                        ? Icons.star_rounded
                        : Icons.star_outline_rounded,
                  ),
                  onPressed: () {
                    rating = n;
                    field.didChange(n);
                  },
                ),
            ],
          ),
          if (field.errorText != null)
            Semantics(
              liveRegion: true,
              child: Text(
                field.errorText!,
                style: TextStyle(color: theme.colorScheme.error),
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      backgroundColor: const Color(0xfff5f8fd),
      appBar: connectPageBar(
        context,
        title: Text(widget.review ? 'Review service' : 'Complete visit'),
      ),
      body: SafeArea(
        child: ServiceDetailLayout(
          summary: requestCard(context),
          content: Card(
            margin: EdgeInsets.zero,
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Form(
                key: form,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      widget.review
                          ? 'How was the service?'
                          : 'What work did you complete?',
                      style: theme.textTheme.headlineSmall,
                    ),
                    if (widget.review) ...[
                      const SizedBox(height: 8),
                      ratingField(context),
                      const SizedBox(height: 8),
                      Text(
                        'Your rating and comment will appear publicly with your name.',
                        style: theme.textTheme.bodyMedium,
                      ),
                    ],
                    const SizedBox(height: 20),
                    TextFormField(
                      controller: details,
                      minLines: 3,
                      maxLines: 6,
                      maxLength: widget.review ? 1000 : 2000,
                      decoration: InputDecoration(
                        labelText: widget.review
                            ? 'Comment (optional)'
                            : 'Work summary',
                        alignLabelWithHint: true,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      validator: (value) =>
                          !widget.review && (value ?? '').trim().isEmpty
                          ? 'Describe the work you completed.'
                          : null,
                    ),
                    const SizedBox(height: 8),
                    FilledButton.icon(
                      onPressed: submit,
                      icon: Icon(
                        widget.review ? Icons.star_outline : Icons.task_alt,
                        size: 18,
                      ),
                      label: Text(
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
}
