part of 'service_requests_page.dart';

const _notificationTitles = {
  'SERVICE_REQUEST_RECEIVED': 'New service request',
  'SERVICE_MESSAGE_RECEIVED': 'New service message',
  'SERVICE_VISIT_PROPOSED': 'Visit proposed',
  'SERVICE_VISIT_CONFIRMED': 'Visit confirmed',
  'SERVICE_COMPLETED': 'Service completed',
  'SERVICE_REVIEW_RECEIVED': 'New customer review',
  'FOOD_ORDER_PLACED': 'New food order',
  'FOOD_ORDER_STATUS_CHANGED': 'Food order updated',
  'FRIENDS_MESSAGE_RECEIVED': 'New friend message',
  'ASSET_MESSAGE_RECEIVED': 'New listing message',
  'FOOD_MESSAGE_RECEIVED': 'New food order message',
};

class NotificationsPage extends StatefulWidget {
  const NotificationsPage({super.key, required this.token});
  final String token;

  @override
  State<NotificationsPage> createState() => _NotificationsPageState();
}

class _NotificationsPageState extends State<NotificationsPage> {
  final items = <Json>[];
  bool unreadOnly = false, loading = false, retryMore = false, writing = false;
  int? cursor, unreadCount;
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
      final result = await _memberRequest(
        widget.token,
        'notifications',
        query: {
          if (unreadOnly) 'unread': 'true',
          if (more) 'before': cursor.toString(),
        },
      );
      if (!mounted || revision != request) return;
      setState(() {
        if (!more) items.clear();
        items.addAll((result['items'] as List).cast<Json>());
        cursor = result['nextCursor'];
        unreadCount = result['unreadCount'];
      });
    } catch (e) {
      if (mounted && revision == request) setState(() => error = _message(e));
    } finally {
      if (mounted && revision == request) setState(() => loading = false);
    }
  }

  Widget? destination(Json n) {
    final id = n['requestId'];
    if (id is int) {
      if (n['type'] == 'SERVICE_MESSAGE_RECEIVED' && n['messageId'] is int) {
        return _ServiceMessageContext(
          token: widget.token,
          path: 'conversations/$id',
          title: 'Request #$id',
          anchor: n['messageId'],
          linkedRequestId: id,
        );
      }
      return _VisitPage(token: widget.token, requestId: id);
    }
    if (n['type'] == 'FOOD_ORDER_PLACED' ||
        n['type'] == 'FOOD_ORDER_STATUS_CHANGED') {
      return FoodTrackingPage(
        token: widget.token,
        orderId: n['orderId'],
        incoming: n['type'] == 'FOOD_ORDER_PLACED',
      );
    }
    return null;
  }

  Future<void> select(Json n, {Widget? target}) async {
    if (loading || writing) return;
    if (n['readAt'] == null) {
      setState(() => writing = true);
      try {
        await _memberRequest(
          widget.token,
          "notifications/${n['id']}/read",
          body: {},
        );
        if (!mounted) return;
        setState(() {
          n['readAt'] = DateTime.now().toUtc().toIso8601String();
          if (unreadOnly) items.remove(n);
          if ((unreadCount ?? 0) > 0) unreadCount = unreadCount! - 1;
        });
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text(_message(e))));
        }
        return;
      } finally {
        if (mounted) setState(() => writing = false);
      }
    }
    if (target != null &&
        mounted &&
        ModalRoute.of(context)?.isCurrent == true) {
      await Navigator.of(
        context,
      ).push(MaterialPageRoute(builder: (_) => target));
    }
  }

  Widget tile(Json n) {
    final unread = n['readAt'] == null;
    final at = DateTime.parse(n['createdAt']).toLocal();
    final locale = MaterialLocalizations.of(context);
    final detail = [
      if (n['requestId'] != null) "Request #${n['requestId']}",
      if (n['orderId'] != null) "Order #${n['orderId']}",
      if (n['status'] != null)
        (n['status'] as String).toLowerCase().replaceAll('_', ' '),
      locale.formatShortDate(at),
      locale.formatTimeOfDay(
        TimeOfDay.fromDateTime(at),
        alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context),
      ),
    ].join(' · ');
    final target = destination(n);
    final enabled = !loading && !writing;
    return Card(
      child: ListTile(
        title: Text(
          _notificationTitles[n['type']] ?? 'Account update',
          style: TextStyle(
            fontWeight: unread ? FontWeight.bold : FontWeight.normal,
          ),
        ),
        subtitle: Text(detail),
        trailing: unread
            ? IconButton(
                tooltip: 'Mark as read',
                icon: const Icon(Icons.mark_email_read_outlined),
                onPressed: enabled ? () => select(n) : null,
              )
            : target == null
            ? null
            : const Icon(Icons.chevron_right),
        onTap: enabled && (unread || target != null)
            ? () => select(n, target: target)
            : null,
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Notifications'),
      actions: [
        IconButton(
          tooltip: 'Refresh notifications',
          icon: const Icon(Icons.refresh),
          onPressed: loading || writing ? null : () => load(),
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
                segments: [
                  const ButtonSegment(value: false, label: Text('All')),
                  ButtonSegment(
                    value: true,
                    label: Text(
                      unreadCount == null ? 'Unread' : 'Unread ($unreadCount)',
                    ),
                  ),
                ],
                selected: {unreadOnly},
                onSelectionChanged: writing
                    ? null
                    : (selection) {
                        if (selection.single == unreadOnly) return;
                        setState(() {
                          unreadOnly = selection.single;
                          items.clear();
                          cursor = null;
                        });
                        load();
                      },
              ),
              if (loading || writing) const LinearProgressIndicator(),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    for (final n in items) tile(n),
                    if (error != null) ...[
                      Text(error!),
                      TextButton(
                        onPressed: writing ? null : () => load(more: retryMore),
                        child: const Text('Try again'),
                      ),
                    ] else if (!loading && cursor != null)
                      TextButton(
                        onPressed: writing ? null : () => load(more: true),
                        child: const Text('Older notifications'),
                      )
                    else if (!loading && items.isEmpty)
                      Text(
                        unreadOnly
                            ? 'No unread notifications.'
                            : 'No notifications yet.',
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
