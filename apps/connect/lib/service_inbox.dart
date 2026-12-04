part of 'service_requests_page.dart';

const _conversationTypes = {
  'MARKETPLACE': 'All types',
  'ASSET': 'Listings',
  'FOOD': 'Food orders',
  'SERVICE': 'Services',
};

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
  Timer? debounce;
  String query = '';
  String? cursor, error;
  String folder = 'all';
  late String selectedKind = widget.kind;
  (String, int)? updatingMessage;
  bool loading = false, retryMore = false;
  int revision = 0;

  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  void dispose() {
    debounce?.cancel();
    search.dispose();
    super.dispose();
  }

  void updateSearch(String value) {
    final next = value.trim();
    if (next == query) return;
    debounce?.cancel();
    setState(() {
      revision++;
      query = next;
      cursor = null;
      threads.clear();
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
      folder = nextFolder;
      threads.clear();
      cursor = null;
    });
    load();
  }

  Future<void> load({bool more = false}) async {
    debounce?.cancel();
    final request = ++revision;
    setState(() {
      loading = true;
      retryMore = more;
      error = null;
    });
    try {
      final data = await _memberRequest(
        widget.token,
        'messages',
        query: {
          'kind': selectedKind,
          if (listing) 'listingId': widget.listingId.toString(),
          'folder': folder,
          if (query.isNotEmpty) 'q': query,
          if (more) 'before': cursor!,
        },
      );
      if (!mounted || request != revision) return;
      setState(() {
        if (!more) threads.clear();
        threads.addAll((data['items'] as List).cast<Json>());
        cursor = data['nextCursor'] as String?;
      });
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

  Future<void> open(Json thread, {int? firstUnread}) async {
    final path = switch (thread['kind'] ?? widget.kind) {
      'ASSET' => "assets/conversations/${thread['conversationId']}",
      'FOOD' => "food/conversations/${thread['orderId']}",
      _ => "services/conversations/${thread['requestId']}",
    };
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
    if (mounted) await load();
  }

  Future<void> setArchived(String kind, int messageId, bool archived) async {
    if (updatingMessage != null) return;
    setState(() => updatingMessage = (kind, messageId));
    try {
      await _memberRequest(
        widget.token,
        'messages/${kind.toLowerCase()}/$messageId/archive',
        body: {'archived': archived},
      );
      // A newer message can put this conversation back in the active inbox.
      if (mounted) await load();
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
                    : () =>
                          setArchived(kind, latest['id'], folder != 'archive'),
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
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    for (final thread in threads) tile(thread),
                    if (loading)
                      const LinearProgressIndicator()
                    else if (error != null) ...[
                      Text(error!),
                      TextButton(
                        onPressed: () => load(more: retryMore),
                        child: const Text('Try again'),
                      ),
                    ] else if (threads.isEmpty)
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
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
