part of 'service_requests_page.dart';

class ListingInquiryPage extends StatefulWidget {
  const ListingInquiryPage({
    super.key,
    required this.token,
    required this.listingId,
    required this.title,
    required this.ownerId,
    this.ownerName,
  });

  final String token, title, ownerId;
  final int listingId;
  final String? ownerName;

  @override
  State<ListingInquiryPage> createState() => _ListingInquiryPageState();
}

class _ListingInquiryPageState extends State<ListingInquiryPage> {
  final composer = TextEditingController();
  int? conversationId;
  String? error;
  ({String key, String text})? pending;
  bool loaded = false, busy = false;

  @override
  void initState() {
    super.initState();
    findConversation();
  }

  @override
  void dispose() {
    composer.dispose();
    super.dispose();
  }

  Future<void> findConversation() async {
    if (busy) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      for (final folder in ['all', 'archive']) {
        final page = await _memberRequest(
          widget.token,
          'messages',
          query: {
            'kind': 'ASSET',
            'listingId': widget.listingId.toString(),
            'memberId': widget.ownerId,
            'folder': folder,
            'limit': '1',
          },
        );
        if (!mounted) return;
        final thread = (page['items'] as List).firstOrNull;
        if (thread != null) {
          conversationId = thread['conversationId'] as int;
          break;
        }
      }
      loaded = true;
    } catch (e) {
      if (mounted) error = _message(e);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> send() async {
    final text = composer.text.trim();
    if (busy || text.isEmpty) return;
    if (text.length > 2000) {
      setState(() => error = 'Use up to 2,000 characters.');
      return;
    }
    if (pending?.text != text) pending = (key: newClientKey(), text: text);
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final saved = await _memberRequest(
        widget.token,
        'assets/listings/${widget.listingId}/messages/${pending!.key}',
        body: {'text': text},
      );
      if (mounted) conversationId = saved['conversationId'] as int;
    } catch (e) {
      if (mounted) error = _message(e);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (conversationId != null) {
      return _ConversationPage(
        token: widget.token,
        path: 'assets/conversations/$conversationId',
        title: widget.title,
      );
    }
    return Scaffold(
      appBar: connectPageBar(context, title: const Text('Message owner')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                Card(
                  margin: EdgeInsets.zero,
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (widget.ownerName != null) ...[
                          Row(
                            children: [
                              const CircleAvatar(
                                child: Icon(Icons.person_outline),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  'To ${widget.ownerName}',
                                  style: Theme.of(
                                    context,
                                  ).textTheme.titleMedium,
                                ),
                              ),
                            ],
                          ),
                          const Divider(height: 32),
                        ],
                        Semantics(
                          header: true,
                          child: Text(
                            widget.title,
                            style: Theme.of(context).textTheme.headlineSmall,
                          ),
                        ),
                        const SizedBox(height: 24),
                        if (busy) const LinearProgressIndicator(),
                        if (loaded)
                          TextField(
                            controller: composer,
                            readOnly: busy,
                            minLines: 3,
                            maxLines: 5,
                            maxLength: 2000,
                            decoration: const InputDecoration(
                              labelText: 'Message',
                              border: OutlineInputBorder(),
                            ),
                          ),
                        if (error != null)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            child: Semantics(
                              liveRegion: true,
                              child: Text(
                                error!,
                                style: TextStyle(
                                  color: Theme.of(context).colorScheme.error,
                                ),
                              ),
                            ),
                          ),
                        if (loaded)
                          ValueListenableBuilder(
                            valueListenable: composer,
                            builder: (_, value, _) => FilledButton.icon(
                              onPressed: busy || value.text.trim().isEmpty
                                  ? null
                                  : send,
                              icon: const Icon(Icons.send),
                              label: const Text('Send message'),
                            ),
                          )
                        else if (!busy)
                          TextButton(
                            onPressed: findConversation,
                            child: const Text('Try again'),
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
