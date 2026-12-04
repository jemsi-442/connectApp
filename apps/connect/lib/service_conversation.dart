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
    required this.token,
    required this.path,
    required this.title,
    this.matchingText,
    this.linkedRequestId,
    this.linkedOrderId,
  });
  final String token, path, title;
  final String? matchingText;
  final int? linkedRequestId, linkedOrderId;

  @override
  State<_ConversationPage> createState() => _ConversationPageState();
}

class _ConversationPageState extends State<_ConversationPage> {
  late final _ReplyDraft composer;
  final scroll = ScrollController();
  final messages = <Json>[];
  late String role;
  String? peerName, listingTitle;
  int? olderCursor;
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
        peerName = listingTitle == null ? null : data['member']['displayName'];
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

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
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
          constraints: const BoxConstraints(maxWidth: 640),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.all(12),
                child: Text(
                  listingTitle ?? widget.title,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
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
                child: messages.isEmpty
                    ? Center(
                        child: Text(
                          !ready
                              ? ''
                              : matchingText == null
                              ? 'No messages yet.'
                              : 'No matching messages.',
                        ),
                      )
                    : ListView.builder(
                        reverse: true,
                        controller: scroll,
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        itemCount:
                            messages.length + (olderCursor == null ? 0 : 1),
                        itemBuilder: (_, i) => i < messages.length
                            ? _messageBubble(
                                context,
                                messages[i],
                                role,
                                peerName: peerName,
                                onViewContext: matchingText == null
                                    ? null
                                    : () => openContext(messages[i]['id']),
                              )
                            : TextButton(
                                onPressed: busy
                                    ? null
                                    : () => load(older: true),
                                child: const Text('Older messages'),
                              ),
                      ),
              ),
              if (sendError != null)
                Text(
                  sendError!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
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
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Expanded(
                        child: TextField(
                          controller: composer,
                          enabled: ready,
                          readOnly: busy,
                          minLines: 1,
                          maxLines: 3,
                          decoration: const InputDecoration(
                            labelText: 'Message',
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                      ValueListenableBuilder(
                        valueListenable: composer,
                        builder: (_, value, _) => IconButton.filled(
                          tooltip: 'Send message',
                          onPressed: !ready || busy || value.text.trim().isEmpty
                              ? null
                              : send,
                          icon: const Icon(Icons.send),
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
  );
}

Widget _messageBubble(
  BuildContext context,
  Json m,
  String role, {
  String? peerName,
  String? marker,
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
  return Align(
    alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
    child: Card(
      color: mine
          ? theme.colorScheme.primaryContainer
          : theme.colorScheme.surfaceContainerHigh,
      elevation: 0,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 14),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '$speaker · ${locale.formatMediumDate(at)} · $time',
              style: theme.textTheme.labelSmall,
            ),
            if (marker != null)
              Text(marker, style: theme.textTheme.labelMedium),
            Text(m['text']),
            if (onMarkRead != null)
              TextButton(
                onPressed: onMarkRead,
                child: const Text('Mark read through here'),
              ),
            if (onViewContext != null)
              TextButton(
                onPressed: onViewContext,
                child: const Text('View in conversation'),
              ),
          ],
        ),
      ),
    ),
  );
}
