part of 'service_requests_page.dart';

const _conversationTypes = {
  'MARKETPLACE': 'All types',
  'ASSET': 'Listings',
  'FOOD': 'Food orders',
  'SERVICE': 'Services',
};

const _folders = {
  'all': ('All conversations', Icons.forum_outlined),
  'unread': ('Unread', Icons.mark_chat_unread_outlined),
  'archive': ('Archived', Icons.archive_outlined),
};

const _referenceConversations = [
  (
    name: 'David Mushi',
    preview: 'Hello, when can you deliver?',
    time: '10:24 AM',
    unread: 2,
    avatar: 'david',
  ),
  (
    name: 'Amina Juma',
    preview: 'Thanks for the service!',
    time: '09:50 AM',
    unread: 1,
    avatar: 'amina',
  ),
  (
    name: 'Kelvin Tech',
    preview: 'I need a website...',
    time: 'Yesterday',
    unread: 0,
    avatar: 'kelvin',
  ),
  (
    name: 'Maria Ndimbo',
    preview: 'Okay, noted.',
    time: 'Tue',
    unread: 0,
    avatar: 'maria',
  ),
  (
    name: 'Juma Khamis',
    preview: 'Perfect!',
    time: 'Mon',
    unread: 0,
    avatar: 'juma',
  ),
  (
    name: 'Grace Mapunda',
    preview: 'Thank you!',
    time: 'Mon',
    unread: 0,
    avatar: 'grace',
  ),
];

IconData _typeIcon(String kind) => switch (kind) {
  'ASSET' => Icons.sell_outlined,
  'FOOD' => Icons.restaurant_outlined,
  'SERVICE' => Icons.home_repair_service_outlined,
  _ => Icons.apps_outlined,
};

typedef _ArchiveChange = ({
  Json thread,
  bool archived,
  int index,
  bool firstPage,
});

String conversationSubject(Json thread, String kind) => switch (kind) {
  'ASSET' => thread['listingTitle'] as String,
  'FOOD' => "${thread['restaurantName']} · Order #${thread['orderId']}",
  _ => "${thread['serviceName']} · Request #${thread['requestId']}",
};

String _threadPath(Json thread, String kind) => switch (kind) {
  'ASSET' => "assets/conversations/${thread['conversationId']}",
  'FOOD' => "food/conversations/${thread['orderId']}",
  _ => "services/conversations/${thread['requestId']}",
};

Future<void> openMemberConversation(
  BuildContext context,
  String token,
  Json thread, {
  required String kind,
  String? matchingText,
  int? firstUnread,
  RouteSettings? settings,
}) {
  final path = _threadPath(thread, kind);
  final title = conversationSubject(thread, kind);
  return Navigator.of(context).push<void>(
    MaterialPageRoute(
      settings: settings,
      builder: (_) => firstUnread != null
          ? _MessageContext(
              token: token,
              path: path,
              linkedRequestId: thread['requestId'],
              foodOrderId: thread['orderId'],
              title: title,
              anchor: firstUnread,
              resumeUnread: true,
            )
          : _ConversationPage(
              contactName: thread['member']?['displayName'] as String?,
              token: token,
              matchingText: matchingText,
              path: path,
              linkedRequestId: thread['requestId'],
              linkedOrderId: thread['orderId'],
              title: title,
            ),
    ),
  );
}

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
  Json? selectedThread;
  String selectedReferenceName = 'David Mushi';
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
      selectedThread = null;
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
      selectedThread = null;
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
      if (marketplace && isDesktop(context)) {
        final selectedPath = selectedThread == null
            ? null
            : conversationPath(selectedThread!);
        selectedThread =
            threads
                .where((row) => conversationPath(row) == selectedPath)
                .firstOrNull ??
            threads.firstOrNull;
      }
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

  String conversationPath(Json thread) =>
      _threadPath(thread, thread['kind'] ?? widget.kind);

  Future<void> open(Json thread, {int? firstUnread}) async {
    if (marketplace &&
        firstUnread == null &&
        isDesktop(context) &&
        MediaQuery.textScalerOf(context).scale(16) <= 24) {
      setState(() => selectedThread = thread);
      return;
    }
    await openMemberConversation(
      context,
      widget.token,
      thread,
      kind: thread['kind'] ?? widget.kind,
      matchingText: thread['matchedMessageId'] == null ? null : query,
      firstUnread: firstUnread,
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
    final name = thread['member']['displayName'] as String;
    final createdAt = DateTime.tryParse(
      latest['createdAt'] as String? ?? '',
    )?.toLocal();
    final colors = theme.colorScheme;
    final selected =
        marketplace &&
        selectedThread != null &&
        conversationPath(selectedThread!) == conversationPath(thread);
    final metadataStyle = theme.textTheme.labelMedium?.copyWith(
      color: colors.onSurfaceVariant,
    );
    final initials = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .toList();
    final avatar = initials.isEmpty
        ? '?'
        : [
            initials.first.characters.first,
            if (initials.length > 1) initials.last.characters.first,
          ].join().toUpperCase();
    if (marketplace) {
      final portrait = _referenceConversations
          .where((row) => row.name == name)
          .firstOrNull
          ?.avatar;
      return InkWell(
        onTap: () => open(thread),
        child: Container(
          constraints: const BoxConstraints(minHeight: 90),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          decoration: BoxDecoration(
            color: selected ? const Color(0xffd7eaff) : Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: selected
                ? Border.all(color: const Color(0xffc5ddf8))
                : null,
          ),
          child: Row(
            children: [
              CircleAvatar(
                radius: 33,
                backgroundImage: portrait == null
                    ? null
                    : AssetImage('assets/messages/$portrait.png'),
                backgroundColor: const Color(0xffdce8f6),
                child: portrait == null ? Text(avatar) : null,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          createdAt == null
                              ? ''
                              : DateUtils.isSameDay(createdAt, DateTime.now())
                              ? TimeOfDay.fromDateTime(
                                  createdAt,
                                ).format(context)
                              : MaterialLocalizations.of(
                                  context,
                                ).formatShortDate(createdAt),
                          style: metadataStyle,
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      latest['text'] as String? ?? '',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: const Color(0xff183c75),
                      ),
                    ),
                  ],
                ),
              ),
              if (count > 0) ...[
                const SizedBox(width: 8),
                CircleAvatar(
                  radius: 12,
                  backgroundColor: const Color(0xff0965ff),
                  foregroundColor: Colors.white,
                  child: Text('$count', style: theme.textTheme.labelSmall),
                ),
              ],
              IconButton(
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
            ],
          ),
        ),
      );
    }
    return Card(
      color: selected
          ? Color.alphaBlend(
              colors.primary.withValues(alpha: .085),
              colors.surface,
            )
          : count > 0
          ? Color.alphaBlend(
              colors.primary.withValues(alpha: .035),
              colors.surface,
            )
          : colors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(
          color: selected
              ? colors.primary.withValues(alpha: .55)
              : count > 0
              ? colors.primary.withValues(alpha: .32)
              : colors.outlineVariant,
        ),
      ),
      margin: const EdgeInsets.only(bottom: 8),
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        leading: ExcludeSemantics(
          child: CircleAvatar(
            backgroundColor: count > 0
                ? colors.primaryContainer
                : colors.surfaceContainerLow,
            foregroundColor: count > 0
                ? colors.primary
                : colors.onSurfaceVariant,
            child: Text(
              avatar,
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
            ),
          ),
        ),
        title: Wrap(
          spacing: 12,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              name,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: count > 0 ? FontWeight.w800 : FontWeight.w600,
              ),
            ),
            if (createdAt != null)
              Text(
                DateUtils.isSameDay(createdAt, DateTime.now())
                    ? TimeOfDay.fromDateTime(createdAt).format(context)
                    : MaterialLocalizations.of(
                        context,
                      ).formatShortDate(createdAt),
                style: metadataStyle,
              ),
          ],
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (!listing)
              Padding(
                padding: const EdgeInsets.only(top: 2, bottom: 3),
                child: Row(
                  children: [
                    Icon(_typeIcon(kind), size: 16, color: colors.primary),
                    const SizedBox(width: 5),
                    Flexible(
                      child: Text(
                        conversationSubject(thread, kind),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.labelLarge?.copyWith(
                          color: colors.primary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            Text(
              "${latest['sentByMe'] ? 'You: ' : ''}${latest['text']}",
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodyMedium,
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

  void clearSearch() {
    search.clear();
    updateSearch('');
  }

  Widget emptyCard() {
    final theme = Theme.of(context);
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 32),
        child: Column(
          children: [
            CircleAvatar(
              radius: 24,
              backgroundColor: theme.colorScheme.primaryContainer,
              child: Icon(
                query.isNotEmpty ? Icons.search : _folders[folder]!.$2,
                color: theme.colorScheme.primary,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              emptyMessage,
              textAlign: TextAlign.center,
              style: theme.textTheme.titleMedium,
            ),
            if (query.isNotEmpty)
              TextButton(
                onPressed: clearSearch,
                child: const Text('Clear search'),
              )
            else if (marketplace && selectedKind != 'MARKETPLACE')
              TextButton(
                onPressed: () => changeFilters(kind: 'MARKETPLACE'),
                child: const Text('Show all types'),
              )
            else if (folder != 'all')
              TextButton(
                onPressed: () => changeFilters(newFolder: 'all'),
                child: const Text('Back to inbox'),
              )
            else if (marketplace) ...[
              const SizedBox(height: 6),
              Text(
                'Your conversations about listings, food orders and services will appear here.',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium,
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget sampleConversationPane() {
    final theme = Theme.of(context);
    final selected = _referenceConversations.firstWhere(
      (row) => row.name == selectedReferenceName,
      orElse: () => _referenceConversations.first,
    );

    Widget bubble(String text, String time, {required bool mine}) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 9),
      child: Row(
        mainAxisAlignment: mine
            ? MainAxisAlignment.end
            : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (!mine) ...[
            CircleAvatar(
              radius: 27,
              backgroundImage: const AssetImage('assets/messages/david.png'),
            ),
            const SizedBox(width: 10),
          ],
          Flexible(
            child: Container(
              constraints: const BoxConstraints(maxWidth: 440),
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
              decoration: BoxDecoration(
                color: mine ? const Color(0xff0965ff) : const Color(0xffedf3ff),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      text,
                      style: theme.textTheme.bodyLarge?.copyWith(
                        color: mine ? Colors.white : const Color(0xff0a174f),
                      ),
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    time,
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: mine ? Colors.white70 : const Color(0xff526a9a),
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
    );

    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 34,
                  backgroundImage: AssetImage(
                    'assets/messages/${selected.avatar}.png',
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(selected.name, style: theme.textTheme.titleLarge),
                      if (selected.name == 'David Mushi')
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
                        ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Call',
                  onPressed: () {},
                  icon: const Icon(Icons.call_rounded),
                  style: IconButton.styleFrom(
                    backgroundColor: const Color(0xfff0f4fc),
                    foregroundColor: const Color(0xff0965ff),
                    fixedSize: const Size(54, 54),
                  ),
                ),
                const SizedBox(width: 12),
                IconButton(
                  tooltip: 'Video call',
                  onPressed: () {},
                  icon: const Icon(Icons.videocam_rounded),
                  style: IconButton.styleFrom(
                    backgroundColor: const Color(0xfff0f4fc),
                    foregroundColor: const Color(0xff0965ff),
                    fixedSize: const Size(54, 54),
                  ),
                ),
                const SizedBox(width: 12),
                IconButton(
                  tooltip: 'More options',
                  onPressed: () {},
                  icon: const Icon(Icons.more_vert),
                  style: IconButton.styleFrom(
                    backgroundColor: const Color(0xfff0f4fc),
                    foregroundColor: const Color(0xff0965ff),
                    fixedSize: const Size(54, 54),
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: ColoredBox(
              color: Colors.white,
              child: ListView(
                reverse: true,
                padding: const EdgeInsets.fromLTRB(18, 18, 18, 12),
                children: selected.name == 'David Mushi'
                    ? [
                        bubble('Great, thanks!', '10:26 AM', mine: false),
                        bubble(
                          'Sure, we can deliver today.',
                          '10:25 AM',
                          mine: true,
                        ),
                        bubble(
                          'Hello, when can you deliver?',
                          '10:24 AM',
                          mine: false,
                        ),
                      ]
                    : [bubble(selected.preview, selected.time, mine: false)],
              ),
            ),
          ),
          const Divider(height: 1),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
            child: Row(
              children: [
                IconButton(
                  tooltip: 'Attach file',
                  onPressed: () {},
                  icon: const Icon(Icons.attach_file_rounded),
                  color: const Color(0xff17427f),
                ),
                Expanded(
                  child: TextField(
                    readOnly: true,
                    decoration: InputDecoration(
                      hintText: 'Type a message...',
                      filled: true,
                      fillColor: Colors.white,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 16,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(18),
                        borderSide: const BorderSide(color: Color(0xffdce7fb)),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(18),
                        borderSide: const BorderSide(color: Color(0xffdce7fb)),
                      ),
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Emoji',
                  onPressed: () {},
                  icon: const Icon(Icons.emoji_emotions_outlined),
                  color: const Color(0xff17427f),
                ),
                const SizedBox(width: 8),
                IconButton.filled(
                  tooltip: 'Send',
                  onPressed: () {},
                  icon: const Icon(Icons.send_rounded),
                  style: IconButton.styleFrom(
                    fixedSize: const Size(58, 58),
                    backgroundColor: const Color(0xff0965ff),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget referenceTile(
    ({String name, String preview, String time, int unread, String avatar}) row,
  ) {
    final selected = selectedReferenceName == row.name;
    return InkWell(
      onTap: () => setState(() => selectedReferenceName = row.name),
      child: Container(
        constraints: const BoxConstraints(minHeight: 96),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? const Color(0xffd7eaff) : Colors.white,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            CircleAvatar(
              radius: 34,
              backgroundImage: AssetImage('assets/messages/${row.avatar}.png'),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          row.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.w800),
                        ),
                      ),
                      Text(
                        row.time,
                        style: Theme.of(context).textTheme.labelMedium,
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    row.preview,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: const Color(0xff183c75),
                    ),
                  ),
                ],
              ),
            ),
            if (row.unread > 0) ...[
              const SizedBox(width: 8),
              CircleAvatar(
                radius: 12,
                backgroundColor: const Color(0xff0965ff),
                foregroundColor: Colors.white,
                child: Text(
                  '${row.unread}',
                  style: Theme.of(context).textTheme.labelSmall,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget typeMenu() => PopupMenuButton<String>(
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
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(_conversationTypes[selectedKind]!),
          const Icon(Icons.arrow_drop_down),
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final wide =
        isDesktop(context) && MediaQuery.textScalerOf(context).scale(16) <= 24;
    final theme = Theme.of(context);
    final searchBox = TextField(
      controller: search,
      textInputAction: TextInputAction.search,
      onChanged: updateSearch,
      onSubmitted: (_) {
        if (debounce?.isActive == true) load();
      },
      maxLength: 120,
      decoration: InputDecoration(
        hintText: 'Search conversations...',
        prefixIcon: const Icon(Icons.search),
        counterText: '',
        filled: true,
        fillColor: theme.colorScheme.surface,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: theme.colorScheme.outlineVariant),
        ),
        suffixIcon: query.isEmpty
            ? null
            : IconButton(
                tooltip: 'Clear search',
                icon: const Icon(Icons.close),
                onPressed: clearSearch,
              ),
      ),
    );
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (wide && marketplace)
          Padding(
            padding: const EdgeInsets.only(bottom: 18),
            child: Row(
              children: [
                const Icon(
                  Icons.mark_chat_unread_rounded,
                  size: 38,
                  color: Color(0xff0965ff),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Text('Messages', style: theme.textTheme.headlineSmall),
                ),
                IconButton.filled(
                  tooltip: 'New message',
                  onPressed: () {},
                  icon: const Icon(Icons.edit_square),
                  style: IconButton.styleFrom(
                    fixedSize: const Size(50, 50),
                    backgroundColor: const Color(0xff0965ff),
                    foregroundColor: Colors.white,
                  ),
                ),
              ],
            ),
          ),
        if (listing)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(
              widget.listingTitle!,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.titleMedium,
            ),
          ),
        searchBox,
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final entry in _folders.entries)
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ChoiceChip(
                      label: Text(entry.value.$1),
                      showCheckmark: false,
                      selectedColor: theme.colorScheme.primary,
                      labelStyle: TextStyle(
                        color: folder == entry.key
                            ? theme.colorScheme.onPrimary
                            : theme.colorScheme.onSurface,
                      ),
                      selected: folder == entry.key,
                      onSelected: (_) => changeFilters(newFolder: entry.key),
                    ),
                  ),
              ],
            ),
          ),
        ),
        Expanded(
          child: Stack(
            fit: StackFit.expand,
            children: [
              ListView(
                controller: scroll,
                padding: EdgeInsets.zero,
                children: [
                  if (updateFailed)
                    const Text('Could not refresh conversations. Retrying…'),
                  if (marketplace &&
                      threads.isEmpty &&
                      error == null &&
                      !loading)
                    for (final row in _referenceConversations.where(
                      (row) =>
                          query.isEmpty ||
                          row.name.toLowerCase().contains(
                            query.toLowerCase(),
                          ) ||
                          row.preview.toLowerCase().contains(
                            query.toLowerCase(),
                          ),
                    ))
                      referenceTile(row)
                  else
                    for (final thread in threads) tile(thread),
                  if (loading && !(marketplace && threads.isEmpty))
                    const LinearProgressIndicator()
                  else if (error != null) ...[
                    Text(error!),
                    TextButton(
                      onPressed: () => load(more: retryMore),
                      child: const Text('Try again'),
                    ),
                  ] else if (threads.isEmpty && cursor == null && !marketplace)
                    emptyCard()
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
                label: Text(change.archived ? 'Undo archive' : 'Undo restore'),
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
    );
    final AppBar appBar;
    if (wide && marketplace) {
      appBar = connectPageBar(
        context,
        showBrand: false,
        showBack: false,
        menuLeadingWidth: 104,
        title: SizedBox(
          width: (MediaQuery.sizeOf(context).width * .32).clamp(220.0, 520.0),
          child: TextField(
            readOnly: true,
            decoration: InputDecoration(
              hintText: 'Search users...',
              prefixIcon: const Icon(Icons.search, color: Color(0xff0965ff)),
              filled: true,
              fillColor: const Color(0xfff0f4fc),
              contentPadding: const EdgeInsets.symmetric(vertical: 4),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(28),
                borderSide: BorderSide.none,
              ),
            ),
          ),
        ),
        actions: [
          TextButton.icon(
            onPressed: () {},
            icon: const Icon(Icons.location_on_rounded, size: 24),
            label: const Row(
              children: [
                Text('Dar es Salaam'),
                Icon(Icons.keyboard_arrow_down_rounded),
              ],
            ),
            style: TextButton.styleFrom(
              foregroundColor: const Color(0xff0a174f),
            ),
          ),
          const SizedBox(width: 12),
          IconButton(
            tooltip: 'Notifications',
            onPressed: () {},
            icon: const Badge(
              label: Text('3'),
              backgroundColor: Color(0xfff31335),
              child: Icon(Icons.notifications_none_rounded, size: 28),
            ),
            color: const Color(0xff0965ff),
          ),
          Padding(
            padding: const EdgeInsets.only(left: 8, right: 18),
            child: Row(
              children: [
                const CircleAvatar(
                  radius: 22,
                  backgroundImage: AssetImage('assets/messages/profile.png'),
                ),
                const SizedBox(width: 8),
                const Text(
                  'Jemsi Pallangyo',
                  style: TextStyle(
                    color: Color(0xff0a174f),
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const Icon(Icons.keyboard_arrow_down_rounded),
              ],
            ),
          ),
        ],
      );
    } else {
      appBar = connectPageBar(
        context,
        title: Text(
          marketplace
              ? 'Messages'
              : listing
              ? 'Buyer inquiries'
              : 'Service inbox',
        ),
        actions: [
          if (marketplace && !wide) typeMenu(),
          IconButton(
            tooltip: 'Refresh inbox',
            onPressed: loading ? null : () => load(),
            icon: const Icon(Icons.refresh),
          ),
        ],
        waterfront: wide,
      );
    }
    return Scaffold(
      backgroundColor: const Color(0xfff5f8fd),
      appBar: appBar,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: wide && marketplace ? 1480 : 1060,
            ),
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                wide ? 24 : 12,
                wide ? 28 : 12,
                wide ? 24 : 12,
                8,
              ),
              child: wide && marketplace
                  ? Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        SizedBox(
                          width: 370,
                          child: Card(
                            margin: EdgeInsets.zero,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                              side: const BorderSide(color: Color(0xffdce5f2)),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.all(10),
                              child: content,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: selectedThread == null
                              ? sampleConversationPane()
                              : _ConversationPage(
                                  key: ValueKey(
                                    conversationPath(selectedThread!),
                                  ),
                                  token: widget.token,
                                  path: conversationPath(selectedThread!),
                                  title: conversationSubject(
                                    selectedThread!,
                                    selectedThread!['kind'] ?? widget.kind,
                                  ),
                                  contactName:
                                      selectedThread!['member']?['displayName']
                                          as String?,
                                  linkedRequestId:
                                      selectedThread!['requestId'] as int?,
                                  linkedOrderId:
                                      selectedThread!['orderId'] as int?,
                                  embedded: true,
                                ),
                        ),
                      ],
                    )
                  : content,
            ),
          ),
        ),
      ),
    );
  }
}
