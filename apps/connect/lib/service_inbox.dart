part of 'service_requests_page.dart';

const _conversationTypes = {
  'MARKETPLACE': 'All types',
  'ASSET': 'Listings',
  'FOOD': 'Food orders',
  'SERVICE': 'Services',
};

typedef _ArchiveChange = ({
  Json thread,
  bool archived,
  int index,
  bool firstPage,
});

class ConversationInboxPage extends StatefulWidget {
  const ConversationInboxPage.marketplace({super.key, required this.token})
    : kind = 'MARKETPLACE',
      listingId = null,
      listingTitle = null;
  const ConversationInboxPage.services({super.key, required this.token})
    : kind = 'SERVICE',
      listingId = null,
      listingTitle = null;
  const ConversationInboxPage.listing({
    super.key,
    required this.token,
    required int this.listingId,
    required String this.listingTitle,
  }) : kind = 'ASSET';
  final String kind;
  final int? listingId;
  final String? listingTitle;
  final String token;

  @override
  State<ConversationInboxPage> createState() => _ConversationInboxPageState();
}

class _ConversationInboxPageState extends State<ConversationInboxPage> {
  bool get listing => widget.listingId != null;
  bool get marketplace => widget.kind == 'MARKETPLACE';

  final threads = <Json>[];
  final search = TextEditingController();
  final scroll = ScrollController();
  late final Timer updates;
  Timer? debounce;
  String query = '';
  String? cursor, error;
  int firstPageLength = 0;
  String? firstPageCursor;
  final threadRefreshes = <Json, Object>{};
  Json? pendingPage;
  String folder = 'all';
  late String selectedKind = widget.kind;
  (String, int)? updatingMessage;
  _ArchiveChange? undoable;
  int viewRevision = 0;
  bool loading = false, retryMore = false;
  bool checking = false, hasOlderPages = false, updateFailed = false;
  int revision = 0;

  @override
  void initState() {
    super.initState();
    load();
    updates = Timer.periodic(
      const Duration(seconds: 10),
      (_) => checkForUpdates(),
    );
  }

  @override
  void dispose() {
    debounce?.cancel();
    updates.cancel();
    scroll.dispose();
    search.dispose();
    super.dispose();
  }

  void updateSearch(String value) {
    final next = value.trim();
    if (next == query) return;
    debounce?.cancel();
    setState(() {
      revision++;
      viewRevision++;
      undoable = null;
      query = next;
      cursor = null;
      threads.clear();
      pendingPage = null;
      error = null;
      loading = true;
    });
    if (next.isEmpty) {
      load();
    } else {
      debounce = Timer(const Duration(milliseconds: 350), load);
    }
  }

  void changeFilters({String? kind, String? newFolder}) {
    final nextKind = kind ?? selectedKind;
    final nextFolder = newFolder ?? folder;
    if (nextKind == selectedKind && nextFolder == folder) return;
    setState(() {
      selectedKind = nextKind;
      viewRevision++;
      undoable = null;
      folder = nextFolder;
      threads.clear();
      pendingPage = null;
      cursor = null;
    });
    load();
  }

  Future<Json> fetchPage({String? before, Json? thread}) {
    final kind = thread?['kind'] ?? selectedKind;
    return _memberRequest(
      widget.token,
      'messages',
      query: {
        'kind': kind,
        if (thread != null && kind == 'ASSET') ...{
          'listingId': thread['listingId'].toString(),
          'memberId': thread['member']['memberId'],
        } else if (listing)
          'listingId': widget.listingId.toString(),
        if (thread != null && kind == 'FOOD')
          'orderId': thread['orderId'].toString(),
        if (thread != null && kind == 'SERVICE')
          'requestId': thread['requestId'].toString(),
        'folder': folder,
        if (query.isNotEmpty) 'q': query,
        if (before != null) 'before': before,
      },
    );
  }

  void applyPage(Json data, {bool more = false, bool keepUndo = false}) {
    final rows = (data['items'] as List).cast<Json>();
    setState(() {
      if (!more) {
        viewRevision++;
        if (!keepUndo) undoable = null;
        threads.clear();
        firstPageLength = rows.length;
        firstPageCursor = data['nextCursor'] as String?;
        pendingPage = null;
      }
      threads.addAll(rows);
      cursor = data['nextCursor'] as String?;
      hasOlderPages = more;
      updateFailed = false;
    });
  }

  bool get canUpdate {
    final state = WidgetsBinding.instance.lifecycleState;
    return !loading &&
        threadRefreshes.isEmpty &&
        error == null &&
        updatingMessage == null &&
        (state == null || state == AppLifecycleState.resumed) &&
        ModalRoute.of(context)?.isCurrent == true;
  }

  bool get atLatest =>
      !hasOlderPages &&
      (!scroll.hasClients ||
          (!scroll.position.isScrollingNotifier.value &&
              scroll.offset <= scroll.position.minScrollExtent + 1));

  void showUpdates() {
    final page = pendingPage;
    if (page == null) return;
    revision++;
    applyPage(page);
    if (scroll.hasClients) scroll.jumpTo(scroll.position.minScrollExtent);
  }

  Future<void> checkForUpdates() async {
    if (checking || !canUpdate) return;
    final request = revision;
    checking = true;
    try {
      final data = await fetchPage();
      if (!mounted || request != revision || !canUpdate) return;
      final changed =
          data['nextCursor'] != firstPageCursor ||
          jsonEncode(data['items']) !=
              jsonEncode(threads.take(firstPageLength).toList());
      if (changed && atLatest) {
        applyPage(data, keepUndo: true);
      } else if (changed || pendingPage != null || updateFailed) {
        setState(() {
          pendingPage = changed ? data : null;
          updateFailed = false;
        });
      }
    } catch (_) {
      if (mounted &&
          request == revision &&
          canUpdate &&
          atLatest &&
          !updateFailed) {
        setState(() => updateFailed = true);
      }
    } finally {
      checking = false;
    }
  }

  Future<void> load({bool more = false}) async {
    debounce?.cancel();
    final request = ++revision;
    setState(() {
      loading = true;
      retryMore = more;
      error = null;
      updateFailed = false;
    });
    try {
      final data = await fetchPage(before: more ? cursor : null);
      if (!mounted || request != revision) return;
      applyPage(data, more: more);
    } catch (e) {
      if (mounted && request == revision) setState(() => error = _message(e));
    } finally {
      if (mounted && request == revision) setState(() => loading = false);
    }
  }

  String threadTitle(Json thread) => switch (thread['kind'] ?? widget.kind) {
    'ASSET' => thread['listingTitle'] as String,
    'FOOD' => "${thread['restaurantName']} · Order #${thread['orderId']}",
    _ => "${thread['serviceName']} · Request #${thread['requestId']}",
  };

  String conversationPath(Json thread) =>
      switch (thread['kind'] ?? widget.kind) {
        'ASSET' => "assets/conversations/${thread['conversationId']}",
        'FOOD' => "food/conversations/${thread['orderId']}",
        _ => "services/conversations/${thread['requestId']}",
      };

  Future<void> open(Json thread, {int? firstUnread}) async {
    final path = conversationPath(thread);
    final title = threadTitle(thread);
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => firstUnread != null
            ? _MessageContext(
                token: widget.token,
                path: path,
                linkedRequestId: thread['requestId'],
                foodOrderId: thread['orderId'],
                title: title,
                anchor: firstUnread,
                resumeUnread: true,
              )
            : _ConversationPage(
                token: widget.token,
                matchingText: thread['matchedMessageId'] == null ? null : query,
                path: path,
                linkedRequestId: thread['requestId'],
                linkedOrderId: thread['orderId'],
                title: title,
              ),
      ),
    );
    await refreshAfterAction(thread);
  }

  Future<void> refreshAfterAction(
    Json thread, {
    _ArchiveChange? reinsert,
  }) async {
    if (!mounted) return;
    if (atLatest && !(loading && retryMore)) {
      await load();
    } else {
      final path = conversationPath(thread);
      final current = threads
          .where((row) => conversationPath(row) == path)
          .firstOrNull;
      if (current != null || reinsert != null) {
        await refreshThread(current ?? thread, reinsert: reinsert);
      }
    }
  }

  Future<void> refreshThread(Json thread, {_ArchiveChange? reinsert}) async {
    if (!mounted || (!threads.contains(thread) && reinsert == null)) return;
    final view = viewRevision;
    // An active page load already invalidated earlier polls and may still append rows.
    if (!loading) revision++;
    final request = Object();
    threadRefreshes[thread] = request;
    if (pendingPage != null) setState(() => pendingPage = null);
    try {
      final data = await fetchPage(thread: thread);
      if (!mounted ||
          threadRefreshes[thread] != request ||
          view != viewRevision) {
        return;
      }
      final index = threads.indexOf(thread);
      final updated = (data['items'] as List).cast<Json>().firstOrNull;
      if (index < 0) {
        if (reinsert != null &&
            updated != null &&
            !threads.any(
              (row) => conversationPath(row) == conversationPath(thread),
            )) {
          setState(() {
            threads.insert(reinsert.index.clamp(0, threads.length), updated);
            if (reinsert.firstPage) firstPageLength++;
          });
        }
        return;
      }
      setState(() {
        if (updated == null) {
          threads.removeAt(index);
          if (index < firstPageLength) firstPageLength--;
        } else {
          threads[index] = updated;
        }
      });
    } catch (_) {
      if (!mounted ||
          threadRefreshes[thread] != request ||
          view != viewRevision ||
          (reinsert == null && !threads.contains(thread))) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Could not refresh this conversation.'),
          action: SnackBarAction(
            label: 'Retry',
            onPressed: () {
              if (view == viewRevision) {
                refreshThread(thread, reinsert: reinsert);
              }
            },
          ),
        ),
      );
    } finally {
      if (threadRefreshes[thread] == request) threadRefreshes.remove(thread);
    }
  }

  Future<void> setArchived(Json thread, {_ArchiveChange? undo}) async {
    if (updatingMessage != null) return;
    final String kind = thread['kind'] ?? widget.kind;
    final int messageId = thread['latestMessage']['id'];
    final archived = undo == null ? folder != 'archive' : !undo.archived;
    final scope = (selectedKind, folder, query);
    final index = threads.indexOf(thread);
    final change = (
      thread: thread,
      archived: archived,
      index: index,
      firstPage: index >= 0 && index < firstPageLength,
    );
    setState(() => updatingMessage = (kind, messageId));
    try {
      await _memberRequest(
        widget.token,
        'messages/${kind.toLowerCase()}/$messageId/archive',
        body: {'archived': archived},
      );
      // A newer message can put this conversation back in the active inbox.
      if (!mounted) return;
      await refreshAfterAction(
        thread,
        reinsert: undoable == undo ? undo : null,
      );
      if (mounted && scope == (selectedKind, folder, query)) {
        setState(() => undoable = undo == null ? change : null);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(_message(e))));
      }
    } finally {
      if (mounted) setState(() => updatingMessage = null);
    }
  }

  Widget tile(Json thread) {
    final latest = thread['latestMessage'] as Json;
    final String kind = thread['kind'] ?? widget.kind;
    final count = thread['unreadCount'] as int;
    final theme = Theme.of(context);
    return Card(
      child: ListTile(
        leading: marketplace
            ? Icon(switch (kind) {
                'ASSET' => Icons.sell_outlined,
                'FOOD' => Icons.restaurant_outlined,
                _ => Icons.home_repair_service_outlined,
              })
            : null,
        title: Text(thread['member']['displayName']),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (!listing) Text(threadTitle(thread)),
            Text(
              "${latest['sentByMe'] ? 'You: ' : ''}${latest['text']}",
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            if (thread['matchedMessageId'] != null &&
                thread['matchedMessageId'] != latest['id'])
              Text(
                'Match in earlier messages',
                style: theme.textTheme.labelMedium,
              ),
            if (count > 0 && thread['firstUnreadMessageId'] is int)
              TextButton.icon(
                icon: const Icon(Icons.mark_chat_unread_outlined),
                label: Text('$count unread'),
                onPressed: () =>
                    open(thread, firstUnread: thread['firstUnreadMessageId']),
              )
            else if (count > 0)
              Text(
                '$count unread',
                style: theme.textTheme.labelMedium?.copyWith(
                  color: theme.colorScheme.primary,
                ),
              ),
          ],
        ),
        trailing: updatingMessage == (kind, latest['id'])
            ? const SizedBox.square(
                dimension: 24,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : IconButton(
                tooltip: folder == 'archive'
                    ? 'Restore conversation'
                    : 'Archive conversation',
                icon: Icon(
                  folder == 'archive'
                      ? Icons.unarchive_outlined
                      : Icons.archive_outlined,
                ),
                onPressed: loading || updatingMessage != null
                    ? null
                    : () => setArchived(thread),
              ),
        onTap: () => open(thread),
      ),
    );
  }

  String get emptyMessage {
    if (query.isNotEmpty) return 'No matching conversations in this folder.';
    return switch ((widget.kind, folder)) {
      ('ASSET', 'unread') => 'No unread inquiries.',
      ('ASSET', 'archive') => 'No archived inquiries.',
      ('ASSET', _) => 'No inquiries for this listing yet.',
      ('SERVICE', 'unread') => 'No unread service messages.',
      ('SERVICE', 'archive') => 'No archived service conversations.',
      ('SERVICE', _) =>
        'No service conversations yet. Open a service request to send a message.',
      (_, 'unread') => 'No unread conversations.',
      (_, 'archive') => 'No archived conversations.',
      _ => 'No conversations yet.',
    };
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(
        marketplace
            ? 'Messages'
            : listing
            ? 'Buyer inquiries'
            : 'Service inbox',
      ),
      actions: [
        if (marketplace)
          PopupMenuButton<String>(
            tooltip: 'Conversation type',
            initialValue: selectedKind,
            onSelected: (kind) => changeFilters(kind: kind),
            itemBuilder: (_) => [
              for (final option in _conversationTypes.entries)
                CheckedPopupMenuItem(
                  value: option.key,
                  checked: selectedKind == option.key,
                  child: Text(option.value),
                ),
            ],
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Row(
                children: [
                  Text(_conversationTypes[selectedKind]!),
                  const Icon(Icons.arrow_drop_down),
                ],
              ),
            ),
          ),
        IconButton(
          tooltip: 'Refresh inbox',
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
              if (listing)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                  child: Text(
                    widget.listingTitle!,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                child: TextField(
                  controller: search,
                  textInputAction: TextInputAction.search,
                  onChanged: updateSearch,
                  onSubmitted: (_) {
                    if (debounce?.isActive == true) load();
                  },
                  maxLength: 120,
                  decoration: InputDecoration(
                    labelText: 'Search conversations',
                    prefixIcon: const Icon(Icons.search),
                    counterText: '',
                    suffixIcon: query.isEmpty
                        ? null
                        : IconButton(
                            tooltip: 'Clear search',
                            icon: const Icon(Icons.close),
                            onPressed: () {
                              search.clear();
                              updateSearch('');
                            },
                          ),
                  ),
                ),
              ),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 6,
                children: [
                  for (final option in const {
                    'all': 'All conversations',
                    'unread': 'Unread',
                    'archive': 'Archived',
                  }.entries)
                    ChoiceChip(
                      label: Text(option.value),
                      selected: folder == option.key,
                      onSelected: (_) => changeFilters(newFolder: option.key),
                    ),
                ],
              ),
              Expanded(
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    ListView(
                      controller: scroll,
                      padding: const EdgeInsets.all(16),
                      children: [
                        if (updateFailed)
                          const Text(
                            'Could not refresh conversations. Retrying…',
                          ),
                        for (final thread in threads) tile(thread),
                        if (loading)
                          const LinearProgressIndicator()
                        else if (error != null) ...[
                          Text(error!),
                          TextButton(
                            onPressed: () => load(more: retryMore),
                            child: const Text('Try again'),
                          ),
                        ] else if (threads.isEmpty && cursor == null)
                          Padding(
                            padding: const EdgeInsets.all(16),
                            child: Text(emptyMessage),
                          )
                        else if (cursor != null)
                          TextButton(
                            onPressed: () => load(more: true),
                            child: const Text('More conversations'),
                          ),
                      ],
                    ),
                    if (pendingPage != null &&
                        !loading &&
                        updatingMessage == null &&
                        error == null)
                      Align(
                        alignment: Alignment.topCenter,
                        child: Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: FilledButton.icon(
                            onPressed: showUpdates,
                            icon: const Icon(Icons.arrow_upward),
                            label: const Text('Show updates'),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              if (undoable case final change?)
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    TextButton.icon(
                      onPressed: updatingMessage != null || loading
                          ? null
                          : () => setArchived(change.thread, undo: change),
                      icon: const Icon(Icons.undo),
                      label: Text(
                        change.archived ? 'Undo archive' : 'Undo restore',
                      ),
                    ),
                    IconButton(
                      tooltip: 'Dismiss undo',
                      icon: const Icon(Icons.close),
                      onPressed: updatingMessage != null
                          ? null
                          : () => setState(() => undoable = null),
                    ),
                  ],
                ),
            ],
          ),
        ),
      ),
    ),
  );
}
