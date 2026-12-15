part of 'service_requests_page.dart';

void openFoodOrderMessages(
  BuildContext context, {
  required String token,
  required int orderId,
}) {
  Navigator.of(context).push(
    MaterialPageRoute(
      builder: (_) => _ConversationPage(
        token: token,
        path: 'food/conversations/$orderId',
        title: 'Order #$orderId',
      ),
    ),
  );
}

class _ViewOrderButton extends StatelessWidget {
  const _ViewOrderButton({
    required this.token,
    required this.orderId,
    required this.role,
  });

  final String token, role;
  final int orderId;

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: 'View order',
    icon: const Icon(Icons.receipt_long_outlined),
    onPressed: () => Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => FoodTrackingPage(
          token: token,
          orderId: orderId,
          incoming: role == 'MERCHANT',
          fromMessages: true,
        ),
      ),
    ),
  );
}

bool _sentByViewer(Json message, String viewerRole) =>
    message['sentByMe'] as bool? ?? (message['senderRole'] == viewerRole);

typedef _DraftKey = ({String token, String path});
typedef _SendAttempt = ({String key, String text});

final _conversationDrafts = Expando<Map<_DraftKey, _ReplyDraft>>();

void clearConversationDrafts(NavigatorState navigator, String token) {
  _conversationDrafts[navigator]?.removeWhere((key, _) => key.token == token);
}

class _ReplyDraft extends TextEditingController {
  _ReplyDraft(this.drafts, this.id);

  final Map<_DraftKey, _ReplyDraft> drafts;
  final _DraftKey id;
  int editors = 0;
  _SendAttempt? pending;

  static _ReplyDraft open(NavigatorState navigator, String token, String path) {
    final drafts = _conversationDrafts[navigator] ??= {};
    final id = (token: token, path: path);
    final draft = drafts.putIfAbsent(id, () => _ReplyDraft(drafts, id));
    draft.editors++;
    return draft;
  }

  _SendAttempt prepare(String message) {
    if (pending?.text != message) {
      pending = (key: newClientKey(), text: message);
    }
    return pending!;
  }

  void sent(_SendAttempt attempt) {
    if (pending != attempt) return;
    pending = null;
    if (text.trim() == attempt.text) clear();
    releaseIfEmpty();
  }

  void closeEditor() {
    editors--;
    releaseIfEmpty();
  }

  void releaseIfEmpty() {
    if (editors == 0 && text.isEmpty && drafts[id] == this) {
      drafts.remove(id);
      dispose();
    }
  }
}

class _ConversationPage extends StatefulWidget {
  const _ConversationPage({
    super.key,
    required this.token,
    required this.path,
    required this.title,
    this.matchingText,
    this.contactName,
    this.linkedRequestId,
    this.linkedOrderId,
    this.embedded = false,
  });
  final String token, path, title;
  final String? matchingText, contactName;
  final int? linkedRequestId, linkedOrderId;
  final bool embedded;

  @override
  State<_ConversationPage> createState() => _ConversationPageState();
}

class _ConversationPageState extends State<_ConversationPage> {
  late final _ReplyDraft composer;
  final scroll = ScrollController();
  final messages = <Json>[];
  late String role;
  String? peerName, listingTitle;
  int? olderCursor, listingId;
  late String? matchingText = widget.matchingText;
  int markedThrough = 0;
  bool ready = false, busy = false, retryOlder = false;
  String? loadError, sendError, readError;
  Timer? updates;
  late final AppLifecycleListener lifecycle;
  bool currentRoute = false, checking = false, updateFailed = false;
  int revision = 0;

  @override
  void initState() {
    super.initState();
    composer = _ReplyDraft.open(
      Navigator.of(context),
      widget.token,
      widget.path,
    );
    lifecycle = AppLifecycleListener(onStateChange: (_) => scheduleUpdates());
    load();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    currentRoute = ModalRoute.isCurrentOf(context) ?? false;
    scheduleUpdates();
  }

  bool get foreground {
    final state = WidgetsBinding.instance.lifecycleState;
    return state == null || state == AppLifecycleState.resumed;
  }

  void scheduleUpdates() {
    if (!currentRoute || matchingText != null || !foreground) {
      if (updates != null) revision++;
      updates?.cancel();
      updates = null;
      return;
    }
    updates ??= Timer.periodic(
      const Duration(seconds: 5),
      (_) => checkForReplies(),
    );
  }

  bool get atLatest =>
      !scroll.hasClients ||
      (!scroll.position.isScrollingNotifier.value &&
          scroll.offset <= scroll.position.minScrollExtent + 1);

  Future<void> checkForReplies() async {
    if (!ready || busy || checking || !atLatest) return;
    final request = revision;
    checking = true;
    try {
      final newest = messages.firstOrNull?['id'] ?? 0;
      final data = await _memberRequest(
        widget.token,
        widget.path,
        query: {'after': newest.toString()},
      );
      if (!mounted || request != revision || !atLatest) return;
      final page = (data['items'] as List).cast<Json>();
      if (page.isNotEmpty || updateFailed) {
        setState(() {
          messages.insertAll(0, page.reversed);
          updateFailed = false;
        });
      }
      await acknowledge();
    } catch (_) {
      if (mounted && request == revision && !updateFailed) {
        setState(() => updateFailed = true);
      }
    } finally {
      checking = false;
    }
  }

  @override
  void dispose() {
    updates?.cancel();
    lifecycle.dispose();
    composer.closeEditor();
    scroll.dispose();
    super.dispose();
  }

  Future<void> acknowledge() async {
    final lastIncoming = messages
        .where((m) => !_sentByViewer(m, role))
        .firstOrNull;
    final id = lastIncoming?['id'] as int?;
    if (id == null ||
        id <= markedThrough ||
        !foreground ||
        ModalRoute.of(context)?.isCurrent != true) {
      return;
    }
    try {
      await _memberRequest(widget.token, '${widget.path}/read/$id', body: {});
      if (mounted && id > markedThrough) {
        markedThrough = id;
        const InboxReadNotification().dispatch(context);
        if (readError != null) setState(() => readError = null);
      }
    } catch (_) {
      if (mounted) {
        setState(
          () =>
              readError = 'Could not mark messages as read. Refresh to retry.',
        );
      }
    }
  }

  Future<void> load({bool older = false}) async {
    if (busy) return;
    revision++;
    setState(() {
      busy = true;
      loadError = null;
      updateFailed = false;
      readError = null;
      retryOlder = older;
    });
    try {
      final data = await _memberRequest(
        widget.token,
        widget.path,
        query: {
          if (older) 'before': olderCursor.toString(),
          if (matchingText != null) 'q': matchingText!,
        },
      );
      if (!mounted) return;
      final page = (data['items'] as List).cast<Json>();
      setState(() {
        role = data['viewerRole'] as String? ?? '';
        listingTitle = data['listingTitle'];
        listingId = data['listingId'];
        peerName =
            data['member']?['displayName'] as String? ?? widget.contactName;
        if (older) {
          messages.addAll(page);
          olderCursor = data['nextCursor'];
        } else {
          // Keep previously loaded history only when the newest page joins it.
          final overlap = page.isEmpty
              ? -1
              : messages.indexWhere((m) => m['id'] == page.last['id']);
          if (overlap < 0) {
            messages.clear();
            olderCursor = data['nextCursor'];
          } else {
            messages.removeRange(0, overlap + 1);
          }
          messages.insertAll(0, page);
        }
        ready = true;
      });
      if (matchingText == null) await acknowledge();
    } catch (error) {
      if (mounted) setState(() => loadError = _message(error));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> send() async {
    final text = composer.text.trim();
    if (busy || text.isEmpty) return;
    if (text.length > 2000) {
      setState(() => sendError = 'Use up to 2,000 characters.');
      return;
    }
    final attempt = composer.prepare(text);
    revision++;
    setState(() {
      busy = true;
      sendError = null;
    });
    try {
      await _memberRequest(
        widget.token,
        '${widget.path}/messages/${attempt.key}',
        body: {'text': text},
      );
      composer.sent(attempt);
      if (!mounted) return;
      setState(() {
        busy = false;
      });
      if (scroll.hasClients) scroll.jumpTo(0);
      await load();
      if (mounted && loadError != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Message sent. Refresh to update the conversation.'),
          ),
        );
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          sendError = _message(error);
          busy = false;
        });
      }
    }
  }

  void openContext(int id) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => _MessageContext(
          token: widget.token,
          path: widget.path,
          title: widget.title,
          anchor: id,
          linkedRequestId: widget.linkedRequestId,
          foodOrderId: widget.linkedOrderId,
        ),
      ),
    );
  }

  Widget historyItem(BuildContext context, int index) {
    if (index == messages.length) {
      return TextButton(
        onPressed: busy ? null : () => load(older: true),
        child: const Text('Older messages'),
      );
    }
    final message = messages[index];
    final day = DateTime.parse(message['createdAt']).toLocal();
    // The reversed list keeps the next older message at index + 1.
    final startsDay =
        index + 1 == messages.length ||
        !DateUtils.isSameDay(
          day,
          DateTime.parse(messages[index + 1]['createdAt']).toLocal(),
        );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (startsDay)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Text(
              MaterialLocalizations.of(context).formatFullDate(day),
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.labelMedium,
            ),
          ),
        _messageBubble(
          context,
          message,
          role,
          peerName: peerName,
          showDate: false,
          referenceStyle: widget.embedded,
          onViewContext: matchingText == null
              ? null
              : () => openContext(message['id']),
        ),
      ],
    );
  }

  Widget conversationCard(BuildContext context) => Material(
    color: Theme.of(context).colorScheme.surface,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(widget.embedded ? 18 : 20),
      side: BorderSide(color: Theme.of(context).colorScheme.outlineVariant),
    ),
    clipBehavior: Clip.antiAlias,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: _ConversationHeading(
                title: listingTitle ?? widget.title,
                peerName: peerName ?? widget.contactName,
                listingId: listingId,
                path: widget.path,
                messagingStyle: widget.embedded,
              ),
            ),
            if (widget.embedded)
              for (final (tooltip, icon) in const [
                ('Call', Icons.call_rounded),
                ('Video call', Icons.videocam_rounded),
                ('More options', Icons.more_vert),
              ])
                Padding(
                  padding: const EdgeInsets.only(right: 10),
                  child: IconButton(
                    tooltip: tooltip,
                    onPressed: () {},
                    icon: Icon(icon),
                    style: IconButton.styleFrom(
                      backgroundColor: const Color(0xfff0f4fc),
                      foregroundColor: const Color(0xff0965ff),
                      fixedSize: const Size(52, 52),
                    ),
                  ),
                ),
            if (!widget.embedded && ready && widget.linkedOrderId != null)
              _ViewOrderButton(
                token: widget.token,
                orderId: widget.linkedOrderId!,
                role: role,
              ),
            if (!widget.embedded && ready && widget.linkedRequestId != null)
              _ViewRequestButton(
                token: widget.token,
                requestId: widget.linkedRequestId!,
              ),
          ],
        ),
        const Divider(height: 1),
        if (busy) const LinearProgressIndicator(),
        if (loadError != null)
          Column(
            children: [
              Text(loadError!),
              TextButton(
                onPressed: busy ? null : () => load(older: retryOlder),
                child: const Text('Try again'),
              ),
            ],
          ),
        if (readError != null) Text(readError!),
        if (updateFailed)
          const Text('Could not check for new messages. Retrying…'),
        Expanded(
          child: ColoredBox(
            color: const Color(0xfff6f8fc),
            child: messages.isEmpty
                ? Center(
                    child: ready
                        ? Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                matchingText == null
                                    ? Icons.chat_bubble_outline
                                    : Icons.search,
                                color: Theme.of(
                                  context,
                                ).colorScheme.onSurfaceVariant,
                              ),
                              const SizedBox(height: 8),
                              Text(
                                matchingText == null
                                    ? 'No messages yet.'
                                    : 'No matching messages.',
                              ),
                            ],
                          )
                        : const SizedBox.shrink(),
                  )
                : ListView.builder(
                    reverse: true,
                    controller: scroll,
                    padding: EdgeInsets.symmetric(
                      horizontal: widget.embedded ? 20 : 24,
                      vertical: 12,
                    ),
                    itemCount: messages.length + (olderCursor == null ? 0 : 1),
                    itemBuilder: historyItem,
                  ),
          ),
        ),
        const Divider(height: 1),
        if (sendError != null)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Text(
              sendError!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ),
        if (matchingText != null)
          Padding(
            padding: const EdgeInsets.all(12),
            child: FilledButton(
              onPressed: busy
                  ? null
                  : () {
                      setState(() {
                        matchingText = null;
                        messages.clear();
                        olderCursor = null;
                        ready = false;
                      });
                      scheduleUpdates();
                      load();
                    },
              child: const Text('Open full conversation'),
            ),
          )
        else
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                if (widget.embedded)
                  IconButton(
                    tooltip: 'Attach file',
                    onPressed: () {},
                    icon: const Icon(Icons.attach_file_rounded),
                    color: const Color(0xff17427f),
                  ),
                Expanded(
                  child: TextField(
                    controller: composer,
                    enabled: ready,
                    readOnly: busy,
                    minLines: 1,
                    maxLines: 3,
                    keyboardType: TextInputType.multiline,
                    decoration: InputDecoration(
                      hintText: 'Type a message...',
                      filled: true,
                      fillColor: widget.embedded
                          ? Colors.white
                          : const Color(0xfff6f8fc),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: const BorderSide(color: Color(0xffdce7fb)),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: BorderSide(
                          color: Theme.of(context).colorScheme.primary,
                        ),
                      ),
                    ),
                  ),
                ),
                if (widget.embedded)
                  IconButton(
                    tooltip: 'Emoji',
                    onPressed: () {},
                    icon: const Icon(Icons.emoji_emotions_outlined),
                    color: const Color(0xff17427f),
                  ),
                const SizedBox(width: 8),
                ValueListenableBuilder(
                  valueListenable: composer,
                  builder: (_, value, _) => IconButton.filled(
                    tooltip: 'Send message',
                    onPressed: !ready || busy || value.text.trim().isEmpty
                        ? null
                        : send,
                    constraints: const BoxConstraints.tightFor(
                      width: 48,
                      height: 48,
                    ),
                    icon: const Icon(Icons.send_rounded),
                  ),
                ),
              ],
            ),
          ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    if (widget.embedded) return conversationCard(context);
    return Scaffold(
      backgroundColor: const Color(0xfff5f8fd),
      appBar: connectPageBar(
        context,
        title: Text(matchingText == null ? 'Messages' : 'Matching messages'),
        actions: [
          if (ready && widget.linkedOrderId != null)
            _ViewOrderButton(
              token: widget.token,
              orderId: widget.linkedOrderId!,
              role: role,
            ),
          if (ready && widget.linkedRequestId != null)
            _ViewRequestButton(
              token: widget.token,
              requestId: widget.linkedRequestId!,
            ),
          IconButton(
            tooltip: 'Refresh messages',
            onPressed: busy ? null : () => load(),
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1020),
            child: Padding(
              padding: EdgeInsets.all(isDesktop(context) ? 20 : 0),
              child: conversationCard(context),
            ),
          ),
        ),
      ),
    );
  }
}

class _ConversationHeading extends StatelessWidget {
  const _ConversationHeading({
    required this.title,
    required this.path,
    this.peerName,
    this.listingId,
    this.messagingStyle = false,
  });

  final String title;
  final String path;
  final String? peerName;
  final int? listingId;
  final bool messagingStyle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final compact =
              constraints.maxWidth < 440 ||
              MediaQuery.textScalerOf(context).scale(16) > 24;
          return Row(
            children: [
              Builder(
                builder: (context) {
                  final name = messagingStyle ? peerName ?? title : null;
                  final avatar = _referenceConversations
                      .where((row) => row.name == name)
                      .firstOrNull
                      ?.avatar;
                  return CircleAvatar(
                    radius: 34,
                    backgroundColor: theme.colorScheme.primaryContainer,
                    backgroundImage: avatar == null
                        ? null
                        : AssetImage('assets/messages/$avatar.png'),
                    child: avatar != null
                        ? null
                        : messagingStyle
                        ? Text(
                            (name ?? '?')
                                .split(RegExp(r'\s+'))
                                .take(2)
                                .map((part) => part.isEmpty ? '' : part[0])
                                .join()
                                .toUpperCase(),
                          )
                        : Icon(switch (path.split('/').first) {
                            'assets' => Icons.sell_outlined,
                            'food' => Icons.restaurant_outlined,
                            _ => Icons.home_repair_service_outlined,
                          }, color: theme.colorScheme.primary),
                  );
                },
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Semantics(
                      header: true,
                      child: Text(
                        messagingStyle ? peerName ?? title : title,
                        style: theme.textTheme.titleMedium,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (messagingStyle && peerName == 'David Mushi')
                      const Row(
                        children: [
                          Icon(
                            Icons.circle,
                            size: 10,
                            color: Color(0xff12b33b),
                          ),
                          SizedBox(width: 7),
                          Text(
                            'Online',
                            style: TextStyle(color: Color(0xff42608f)),
                          ),
                        ],
                      )
                    else if (peerName != null && !messagingStyle)
                      Text(
                        'With $peerName',
                        style: theme.textTheme.bodyMedium,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                  ],
                ),
              ),
              if (!messagingStyle && listingId != null) ...[
                const SizedBox(width: 8),
                if (compact)
                  IconButton(
                    tooltip: 'View listing',
                    onPressed: () =>
                        openConversationListing(context, listingId!),
                    icon: const Icon(Icons.arrow_forward),
                  )
                else
                  TextButton.icon(
                    onPressed: () =>
                        openConversationListing(context, listingId!),
                    icon: const Icon(Icons.arrow_forward, size: 18),
                    iconAlignment: IconAlignment.end,
                    label: const Text('View listing'),
                  ),
              ],
            ],
          );
        },
      ),
    );
  }
}

Widget _messageBubble(
  BuildContext context,
  Json m,
  String role, {
  String? peerName,
  String? marker,
  bool showDate = true,
  bool referenceStyle = false,
  VoidCallback? onMarkRead,
  VoidCallback? onViewContext,
}) {
  final mine = _sentByViewer(m, role);
  final theme = Theme.of(context);
  final at = DateTime.parse(m['createdAt']).toLocal();
  final locale = MaterialLocalizations.of(context);
  final time = locale.formatTimeOfDay(
    TimeOfDay.fromDateTime(at),
    alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context),
  );
  final speaker = mine
      ? 'You'
      : peerName ??
            switch (role) {
              'BUYER' => 'Restaurant',
              'CUSTOMER' => 'Provider',
              _ => 'Customer',
            };
  final colors = theme.colorScheme;
  final foreground = mine ? colors.onPrimary : colors.onSurface;
  final detailColor = mine ? colors.onPrimary : colors.onSurfaceVariant;
  if (referenceStyle) {
    final contactAvatar = _referenceConversations
        .where((row) => row.name == peerName)
        .firstOrNull
        ?.avatar;
    return LayoutBuilder(
      builder: (context, box) => Align(
        alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: (box.maxWidth * .84).clamp(0.0, 640.0),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              if (!mine) ...[
                CircleAvatar(
                  radius: 27,
                  backgroundImage: contactAvatar == null
                      ? null
                      : AssetImage('assets/messages/$contactAvatar.png'),
                  child: contactAvatar == null
                      ? Text((peerName ?? '?').characters.first.toUpperCase())
                      : null,
                ),
                const SizedBox(width: 10),
              ],
              Flexible(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 13,
                  ),
                  decoration: BoxDecoration(
                    color: mine
                        ? const Color(0xff0965ff)
                        : const Color(0xffedf3ff),
                    borderRadius: BorderRadius.circular(20).copyWith(
                      bottomRight: mine ? const Radius.circular(5) : null,
                      bottomLeft: mine ? null : const Radius.circular(5),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          m['text'],
                          style: theme.textTheme.bodyLarge?.copyWith(
                            color: mine
                                ? Colors.white
                                : const Color(0xff0a174f),
                          ),
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        time,
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: mine
                              ? Colors.white70
                              : const Color(0xff526a9a),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (mine) ...[
                const SizedBox(width: 10),
                const CircleAvatar(
                  radius: 24,
                  backgroundImage: AssetImage('assets/messages/profile.png'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
  final date = showDate ? '${locale.formatMediumDate(at)} · ' : '';
  return LayoutBuilder(
    builder: (context, box) {
      return Align(
        alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: (box.maxWidth * .84).clamp(0.0, 560.0),
          ),
          child: Card(
            elevation: 0,
            margin: const EdgeInsets.symmetric(vertical: 4),
            color: mine ? colors.primary : colors.surface,
            shape: RoundedRectangleBorder(
              side: mine
                  ? BorderSide.none
                  : BorderSide(color: colors.outlineVariant),
              borderRadius: BorderRadius.only(
                topLeft: const Radius.circular(18),
                topRight: const Radius.circular(18),
                bottomLeft: Radius.circular(mine ? 18 : 5),
                bottomRight: Radius.circular(mine ? 5 : 18),
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (marker != null)
                    Text(
                      marker,
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: foreground,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  Text(
                    m['text'],
                    style: theme.textTheme.bodyLarge?.copyWith(
                      color: foreground,
                      height: 1.35,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '$speaker · $date$time',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: detailColor,
                    ),
                  ),
                  if (onMarkRead != null)
                    TextButton(
                      onPressed: onMarkRead,
                      style: TextButton.styleFrom(
                        foregroundColor: mine ? foreground : colors.primary,
                      ),
                      child: const Text('Mark read through here'),
                    ),
                  if (onViewContext != null)
                    TextButton(
                      onPressed: onViewContext,
                      style: TextButton.styleFrom(
                        foregroundColor: mine ? foreground : colors.primary,
                      ),
                      child: const Text('View in conversation'),
                    ),
                ],
              ),
            ),
          ),
        ),
      );
    },
  );
}
