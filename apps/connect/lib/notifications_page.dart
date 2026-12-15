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

String notificationTitle(String type) =>
    _notificationTitles[type] ?? 'Account update';

class InboxReadNotification extends Notification {
  const InboxReadNotification();
}

class HomeInboxEntry extends StatefulWidget {
  const HomeInboxEntry.notifications({super.key, required this.token})
    : messages = false,
      badgeRevision = null;
  const HomeInboxEntry.messages({super.key, required this.token})
    : messages = true,
      badgeRevision = null;
  const HomeInboxEntry.badge({
    super.key,
    required this.token,
    required this.messages,
    required int revision,
  }) : badgeRevision = revision;
  final int? badgeRevision;
  final bool messages;
  final String token;

  @override
  State<HomeInboxEntry> createState() => _HomeInboxEntryState();
}

class _HomeInboxEntryState extends State<HomeInboxEntry> {
  int? count;
  int revision = 0;
  bool visible = false;
  late final AppLifecycleListener lifecycle;

  @override
  void initState() {
    super.initState();
    lifecycle = AppLifecycleListener(onResume: refresh);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final current = ModalRoute.isCurrentOf(context) ?? true;
    if (visible == current) return;
    visible = current;
    if (current) {
      refresh();
    } else {
      revision++;
    }
  }

  @override
  void didUpdateWidget(HomeInboxEntry oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.token != widget.token ||
        oldWidget.messages != widget.messages) {
      revision++;
      count = null;
      refresh();
    } else if (widget.badgeRevision != oldWidget.badgeRevision) {
      refresh();
    }
  }

  @override
  void dispose() {
    lifecycle.dispose();
    super.dispose();
  }

  Future<void> refresh() async {
    if (!visible) return;
    final request = ++revision;
    try {
      final data = await _memberRequest(
        widget.token,
        widget.messages ? 'messages/marketplace/unread-count' : 'notifications',
        query: widget.messages ? null : {'limit': '1', 'unread': 'true'},
      );
      if (mounted && request == revision) {
        setState(
          () => count =
              data[widget.messages ? 'unreadThreads' : 'unreadCount'] as int,
        );
      }
    } catch (_) {
      // Keep the last known count and let the inbox handle connection errors.
    }
  }

  void open() {
    final token = widget.token;
    final messages = widget.messages;
    Navigator.of(context).push(
      MaterialPageRoute(
        settings: RouteSettings(
          name: messages ? HomeArea.messages.name : HomeArea.notifications.name,
          arguments: messages ? HomeArea.messages : HomeArea.notifications,
        ),
        builder: (_) => messages
            ? ConversationInboxPage.marketplace(token: token)
            : NotificationsPage(
                token: token,
                onUnreadChanged: (value) {
                  if (mounted && widget.token == token && value != count) {
                    setState(() => count = value);
                  }
                },
              ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final label = widget.messages
        ? (count == 1 ? '1 unread conversation' : '$count unread conversations')
        : (count == 1
              ? '1 unread notification'
              : '$count unread notifications');
    if (widget.badgeRevision != null) {
      if ((count ?? 0) <= 0) return const SizedBox.shrink();
      return Semantics(
        label: label,
        excludeSemantics: true,
        child: Badge.count(
          count: count!,
          backgroundColor: const Color(0xffed3444),
          textColor: Colors.white,
        ),
      );
    }
    final icon = Semantics(
      label: count == null ? null : label,
      excludeSemantics: true,
      child: Badge.count(
        count: count ?? 0,
        isLabelVisible: (count ?? 0) > 0,
        child: Icon(
          widget.messages
              ? Icons.chat_bubble_outline
              : Icons.notifications_outlined,
        ),
      ),
    );
    if (widget.messages) {
      return Card(
        child: ListTile(
          leading: icon,
          title: const Text('Messages'),
          subtitle: const Text('Listings, food orders and services'),
          trailing: const Icon(Icons.chevron_right),
          onTap: open,
        ),
      );
    }
    return IconButton(tooltip: 'Notifications', icon: icon, onPressed: open);
  }
}

class NotificationsPage extends StatefulWidget {
  const NotificationsPage({
    super.key,
    required this.token,
    this.onUnreadChanged,
  });
  final ValueChanged<int>? onUnreadChanged;
  final String token;

  @override
  State<NotificationsPage> createState() => _NotificationsPageState();
}

class _NotificationsPageState extends State<NotificationsPage> {
  final items = <Json>[];
  bool unreadOnly = false, loading = false, retryMore = false, writing = false;
  int? cursor, unreadCount, readThroughId;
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
        if (!more) {
          items.clear();
          readThroughId = result['readThroughId'] as int?;
        }
        items.addAll((result['items'] as List).cast<Json>());
        cursor = result['nextCursor'];
        unreadCount = result['unreadCount'];
      });
      widget.onUnreadChanged?.call(unreadCount!);
    } catch (e) {
      if (mounted && revision == request) setState(() => error = _message(e));
    } finally {
      if (mounted && revision == request) setState(() => loading = false);
    }
  }

  Future<void> markAllRead() async {
    final boundary = readThroughId;
    if (boundary == null || writing || loading) return;
    setState(() => writing = true);
    try {
      await _memberRequest(
        widget.token,
        'notifications/$boundary/read-through',
        body: {},
      );
      if (mounted) {
        const InboxReadNotification().dispatch(context);
        await load();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(_message(e))));
      }
    } finally {
      if (mounted) setState(() => writing = false);
    }
  }

  Widget? destination(Json n) {
    final id = n['requestId'];
    if (id is int) {
      if (n['type'] == 'SERVICE_MESSAGE_RECEIVED' && n['messageId'] is int) {
        return _MessageContext(
          token: widget.token,
          path: 'services/conversations/$id',
          title: 'Request #$id',
          anchor: n['messageId'],
          linkedRequestId: id,
        );
      }
      return _VisitPage(token: widget.token, requestId: id);
    }
    if (n['type'] == 'ASSET_MESSAGE_RECEIVED' &&
        n['conversationId'] is int &&
        n['messageId'] is int) {
      return _MessageContext(
        token: widget.token,
        path: "assets/conversations/${n['conversationId']}",
        title: 'Listing messages',
        anchor: n['messageId'],
      );
    }
    if (n['type'] == 'FOOD_MESSAGE_RECEIVED' &&
        n['orderId'] is int &&
        n['messageId'] is int) {
      final orderId = n['orderId'] as int;
      return _MessageContext(
        token: widget.token,
        path: 'food/conversations/$orderId',
        title: 'Order #$orderId',
        anchor: n['messageId'],
        foodOrderId: orderId,
      );
    }
    if (n['type'] == 'FOOD_ORDER_PLACED' ||
        n['type'] == 'FOOD_ORDER_STATUS_CHANGED') {
      if (n['orderId'] is! int) return null;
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
        widget.onUnreadChanged?.call(unreadCount!);
        const InboxReadNotification().dispatch(context);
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

  Iterable<Widget> notificationRows(
    BuildContext context, {
    required bool wide,
  }) sync* {
    final now = DateTime.now();
    final yesterday = DateTime(now.year, now.month, now.day - 1);
    DateTime? previous;
    for (final item in items) {
      final at = DateTime.parse(item['createdAt']).toLocal();
      if (!DateUtils.isSameDay(previous, at)) {
        final label = DateUtils.isSameDay(now, at)
            ? 'Today'
            : DateUtils.isSameDay(yesterday, at)
            ? 'Yesterday'
            : MaterialLocalizations.of(context).formatFullDate(at);
        yield Padding(
          padding: const EdgeInsets.fromLTRB(4, 12, 4, 8),
          child: Semantics(
            header: true,
            child: Text(label, style: Theme.of(context).textTheme.titleMedium),
          ),
        );
      }
      previous = at;
      yield tile(item, at, wide: wide);
    }
  }

  Widget tile(Json n, DateTime at, {required bool wide}) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final unread = n['readAt'] == null;
    final type = n['type'];
    final icon = switch (type) {
      'SERVICE_VISIT_PROPOSED' ||
      'SERVICE_VISIT_CONFIRMED' => Icons.event_outlined,
      'SERVICE_REVIEW_RECEIVED' => Icons.star_outline,
      'FOOD_ORDER_PLACED' ||
      'FOOD_ORDER_STATUS_CHANGED' => Icons.restaurant_outlined,
      'ASSET_MESSAGE_RECEIVED' => Icons.sell_outlined,
      'SERVICE_MESSAGE_RECEIVED' ||
      'FOOD_MESSAGE_RECEIVED' ||
      'FRIENDS_MESSAGE_RECEIVED' => Icons.chat_bubble_outline,
      'SERVICE_COMPLETED' ||
      'SERVICE_REQUEST_RECEIVED' => Icons.home_repair_service_outlined,
      _ => Icons.notifications_outlined,
    };
    final detail = [
      if (n['requestId'] != null) "Request #${n['requestId']}",
      if (n['orderId'] != null) "Order #${n['orderId']}",
      if (n['status'] != null)
        (n['status'] as String).toLowerCase().replaceAll('_', ' '),
      TimeOfDay.fromDateTime(at).format(context),
    ].join(' · ');
    final target = destination(n);
    final enabled = !loading && !writing;
    final title = notificationTitle(type);
    final openLabel = switch (target) {
      _MessageContext() => 'View message',
      FoodTrackingPage() => 'View order',
      _VisitPage() => 'View request',
      _ => null,
    };
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
        leading: CircleAvatar(
          foregroundColor: unread ? colors.primary : colors.onSurfaceVariant,
          backgroundColor: unread
              ? colors.primaryContainer
              : colors.surfaceContainerLow,
          child: Badge(
            isLabelVisible: unread,
            backgroundColor: colors.primary,
            child: Icon(icon, size: 21),
          ),
        ),
        title: Semantics(
          label: unread ? 'Unread, $title' : null,
          excludeSemantics: unread,
          child: Text(
            title,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: unread ? FontWeight.w800 : FontWeight.w500,
            ),
          ),
        ),
        subtitle: Text(
          detail,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: colors.onSurfaceVariant,
          ),
        ),
        trailing: unread || target != null
            ? Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (wide && openLabel != null)
                    TextButton(
                      onPressed: enabled
                          ? () => select(n, target: target)
                          : null,
                      child: Text(openLabel),
                    ),
                  if (unread)
                    IconButton(
                      tooltip: 'Mark as read',
                      icon: const Icon(Icons.mark_email_read_outlined),
                      onPressed: enabled ? () => select(n) : null,
                    )
                  else if (!wide)
                    const Icon(Icons.chevron_right),
                ],
              )
            : null,
        onTap: enabled && (unread || target != null)
            ? () => select(n, target: target)
            : null,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final wide =
        isDesktop(context) && MediaQuery.textScalerOf(context).scale(16) <= 24;
    return PopScope(
      canPop: !writing,
      child: Scaffold(
        appBar: connectPageBar(
          context,
          title: const Text('Notifications'),
          waterfront: wide,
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
              constraints: BoxConstraints(maxWidth: wide ? 920 : 640),
              child: Column(
                children: [
                  Padding(
                    padding: EdgeInsets.fromLTRB(16, wide ? 24 : 12, 16, 8),
                    child: SizedBox(
                      width: double.infinity,
                      child: Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 8,
                        runSpacing: 4,
                        children: [
                          SegmentedButton<bool>(
                            segments: [
                              const ButtonSegment(
                                value: false,
                                label: Text('All'),
                              ),
                              ButtonSegment(
                                value: true,
                                label: Text(
                                  unreadCount == null
                                      ? 'Unread'
                                      : 'Unread ($unreadCount)',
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
                          if ((unreadCount ?? 0) > 0 && readThroughId != null)
                            TextButton.icon(
                              onPressed: loading || writing || error != null
                                  ? null
                                  : markAllRead,
                              icon: const Icon(Icons.done_all),
                              label: const Text('Mark all as read'),
                            ),
                        ],
                      ),
                    ),
                  ),
                  if (loading || writing) const LinearProgressIndicator(),
                  Expanded(
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
                      children: [
                        ...notificationRows(context, wide: wide),
                        if (error != null) ...[
                          Text(error!),
                          TextButton(
                            onPressed: writing
                                ? null
                                : () => load(more: retryMore),
                            child: const Text('Try again'),
                          ),
                        ] else if (!loading && cursor != null)
                          TextButton(
                            onPressed: writing ? null : () => load(more: true),
                            child: const Text('Older notifications'),
                          )
                        else if (!loading && items.isEmpty)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 32),
                            child: Text(
                              unreadOnly
                                  ? 'No unread notifications.'
                                  : 'No notifications yet.',
                              textAlign: TextAlign.center,
                            ),
                          ),
                      ],
                    ),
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
