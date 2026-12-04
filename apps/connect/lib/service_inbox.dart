part of 'service_requests_page.dart';

class ConversationInboxPage extends StatefulWidget {
  const ConversationInboxPage.services({super.key, required this.token})
    : listingId = null,
      listingTitle = null;
  const ConversationInboxPage.listing({
    super.key,
    required this.token,
    required int this.listingId,
    required String this.listingTitle,
  });
  final int? listingId;
  final String? listingTitle;
  final String token;

  @override
  State<ConversationInboxPage> createState() => _ConversationInboxPageState();
}

class _ConversationInboxPageState extends State<ConversationInboxPage> {
  bool get listing => widget.listingId != null;
  String get kind => listing ? 'ASSET' : 'SERVICE';

  final threads = <Json>[];
  final search = TextEditingController();
  Timer? debounce;
  String query = '';
  String? cursor, error;
  String folder = 'all';
  int? updatingMessage;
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
          'kind': kind,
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

  Future<void> open(Json thread, {int? firstUnread}) async {
    final path = listing
        ? "assets/conversations/${thread['conversationId']}"
        : "services/conversations/${thread['requestId']}";
    final String title = listing
        ? thread['listingTitle']
        : "${thread['serviceName']} · Request #${thread['requestId']}";
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => firstUnread != null
            ? _MessageContext(
                token: widget.token,
                path: path,
                linkedRequestId: thread['requestId'],
                title: title,
                anchor: firstUnread,
                resumeUnread: true,
              )
            : _ConversationPage(
                token: widget.token,
                matchingText: thread['matchedMessageId'] == null ? null : query,
                path: path,
                linkedRequestId: thread['requestId'],
                title: title,
              ),
      ),
    );
    if (mounted) await load();
  }

  Future<void> setArchived(int messageId, bool archived) async {
    if (updatingMessage != null) return;
    setState(() => updatingMessage = messageId);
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
    final count = thread['unreadCount'] as int;
    final theme = Theme.of(context);
    return Card(
      child: ListTile(
        title: Text(thread['member']['displayName']),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (!listing)
              Text(
                "${thread['serviceName']} · Request #${thread['requestId']}",
              ),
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
        trailing: updatingMessage != null && updatingMessage == latest['id']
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
                    : () => setArchived(latest['id'], folder != 'archive'),
              ),
        onTap: () => open(thread),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(listing ? 'Buyer inquiries' : 'Service inbox'),
      actions: [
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
                      onSelected: (_) {
                        if (folder == option.key) return;
                        setState(() {
                          folder = option.key;
                          threads.clear();
                          cursor = null;
                        });
                        load();
                      },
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
                        child: Text(
                          query.isNotEmpty
                              ? 'No matching conversations in this folder.'
                              : switch (folder) {
                                  'unread' =>
                                    listing
                                        ? 'No unread inquiries.'
                                        : 'No unread service messages.',
                                  'archive' =>
                                    listing
                                        ? 'No archived inquiries.'
                                        : 'No archived service conversations.',
                                  _ =>
                                    listing
                                        ? 'No inquiries for this listing yet.'
                                        : 'No service conversations yet. Open a service request to send a message.',
                                },
                        ),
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
