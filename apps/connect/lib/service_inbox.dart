part of 'service_requests_page.dart';

class ServiceInboxPage extends StatefulWidget {
  const ServiceInboxPage({super.key, required this.token});
  final String token;

  @override
  State<ServiceInboxPage> createState() => _ServiceInboxPageState();
}

class _ServiceInboxPageState extends State<ServiceInboxPage> {
  final threads = <Json>[];
  String? cursor, error;
  bool unread = false, loading = false, retryMore = false;
  int revision = 0;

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
      final data = await _memberRequest(
        widget.token,
        'messages',
        query: {
          'kind': 'SERVICE',
          'folder': unread ? 'unread' : 'all',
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

  Future<void> open(Json thread) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => _ServiceConversation(
          token: widget.token,
          path: "conversations/${thread['requestId']}",
          title: "${thread['serviceName']} · Request #${thread['requestId']}",
        ),
      ),
    );
    if (mounted) await load();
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
            Text("${thread['serviceName']} · Request #${thread['requestId']}"),
            Text(
              "${latest['sentByMe'] ? 'You: ' : ''}${latest['text']}",
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            if (count > 0)
              Text(
                '$count unread',
                style: theme.textTheme.labelMedium?.copyWith(
                  color: theme.colorScheme.primary,
                ),
              ),
          ],
        ),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => open(thread),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Service inbox'),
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
              SegmentedButton<bool>(
                segments: const [
                  ButtonSegment(value: false, label: Text('All conversations')),
                  ButtonSegment(value: true, label: Text('Unread')),
                ],
                selected: {unread},
                onSelectionChanged: (selected) {
                  if (unread == selected.single) return;
                  setState(() {
                    unread = selected.single;
                    threads.clear();
                    cursor = null;
                  });
                  load();
                },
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
                          unread
                              ? 'No unread service messages.'
                              : 'No service conversations yet. Open a service request to send a message.',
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
