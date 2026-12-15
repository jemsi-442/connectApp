part of 'service_requests_page.dart';

enum _ContextPage { initial, earlier, later }

class _MessageContext extends StatefulWidget {
  const _MessageContext({
    required this.token,
    required this.path,
    required this.title,
    required this.anchor,
    this.resumeUnread = false,
    this.linkedRequestId,
    this.foodOrderId,
  });

  final String token, path, title;
  final int anchor;
  final int? linkedRequestId, foodOrderId;
  final bool resumeUnread;

  @override
  State<_MessageContext> createState() => _MessageContextState();
}

class _MessageContextState extends State<_MessageContext> {
  final center = GlobalKey();
  // Both lists grow away from the selected message, so loading a page keeps it in place.
  final earlier = <Json>[], following = <Json>[];
  int? before, after, readThrough, listingId;
  bool savingProgress = false;
  String role = '';
  String? listingTitle, peerName;
  bool busy = false;
  String? error;
  _ContextPage lastPage = _ContextPage.initial;

  @override
  void initState() {
    super.initState();
    load(_ContextPage.initial);
  }

  Future<Json> page(String parameter, int id) => _memberRequest(
    widget.token,
    widget.path,
    query: {parameter: id.toString()},
  );

  Future<void> load(_ContextPage direction) async {
    if (busy || savingProgress) return;
    setState(() {
      lastPage = direction;
      busy = true;
      error = null;
    });
    try {
      if (direction == _ContextPage.initial) {
        final pages = await Future.wait([
          page('before', widget.anchor),
          page('from', widget.anchor),
        ]);
        if (!mounted) return;
        final selectedPage = (pages.last['items'] as List).cast<Json>();
        if (selectedPage.isEmpty || selectedPage.first['id'] != widget.anchor) {
          throw const _ServiceError(
            404,
            'This message is no longer available.',
          );
        }
        role = pages.last['viewerRole'] as String? ?? '';
        listingTitle = pages.last['listingTitle'];
        listingId = pages.last['listingId'];
        peerName = listingTitle == null
            ? null
            : pages.last['member']['displayName'];
        earlier.addAll((pages.first['items'] as List).cast<Json>());
        following.addAll(selectedPage);
        before = pages.first['nextCursor'];
        after = pages.last['nextCursor'];
      } else {
        final older = direction == _ContextPage.earlier;
        final data = older
            ? await page('before', before!)
            : await page('after', after!);
        if (!mounted) return;
        (older ? earlier : following).addAll(
          (data['items'] as List).cast<Json>(),
        );
        if (older) {
          before = data['nextCursor'];
        } else {
          after = data['nextCursor'];
        }
      }
    } catch (e) {
      if (mounted) error = _message(e);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> markRead(int id) async {
    if (busy || savingProgress) return;
    setState(() => savingProgress = true);
    try {
      await _memberRequest(widget.token, '${widget.path}/read/$id', body: {});
      if (mounted) setState(() => readThrough = id);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(_message(e))));
      }
    } finally {
      if (mounted) setState(() => savingProgress = false);
    }
  }

  Widget history(List<Json> rows, {required bool older}) {
    final cursor = older ? before : after;
    return SliverList.builder(
      key: older ? null : center,
      itemCount: rows.length + (cursor == null ? 0 : 1),
      itemBuilder: (context, index) {
        if (index < rows.length) {
          final message = rows[index];
          final id = message['id'] as int;
          final canMark =
              widget.resumeUnread &&
              !older &&
              !_sentByViewer(message, role) &&
              (readThrough == null || id > readThrough!);
          String? marker;
          if (id == readThrough) {
            marker = 'Read through here';
          } else if (id == widget.anchor && readThrough == null) {
            marker = widget.resumeUnread
                ? 'First unread message'
                : 'Selected message';
          }
          return _messageBubble(
            context,
            message,
            role,
            peerName: peerName,
            marker: marker,
            onMarkRead: canMark ? () => markRead(id) : null,
          );
        }
        return TextButton(
          onPressed: busy
              ? null
              : () => load(older ? _ContextPage.earlier : _ContextPage.later),
          child: Text(older ? 'Earlier messages' : 'Later messages'),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !savingProgress,
    child: Scaffold(
      appBar: connectPageBar(
        context,
        title: Text(
          widget.resumeUnread ? 'Unread messages' : 'Message context',
        ),
        actions: [
          if (following.isNotEmpty && widget.foodOrderId != null)
            _ViewOrderButton(
              token: widget.token,
              orderId: widget.foodOrderId!,
              role: role,
            ),
          if (following.isNotEmpty &&
              (widget.foodOrderId != null || listingTitle != null))
            TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => _ConversationPage(
                    token: widget.token,
                    path: widget.path,
                    title: listingTitle ?? widget.title,
                    linkedOrderId: widget.foodOrderId,
                  ),
                ),
              ),
              child: const Text('Reply'),
            ),
          if (!savingProgress &&
              following.isNotEmpty &&
              widget.linkedRequestId != null)
            _ViewRequestButton(
              token: widget.token,
              requestId: widget.linkedRequestId!,
            ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: listingTitle == null ? 640 : 760,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _ConversationHeading(
                  path: widget.path,
                  title: listingTitle ?? widget.title,
                  peerName: peerName,
                  listingId: listingId,
                ),
                if (busy || savingProgress) const LinearProgressIndicator(),
                if (error != null) ...[
                  Text(error!),
                  TextButton(
                    onPressed: () => load(lastPage),
                    child: const Text('Try again'),
                  ),
                ],
                if (following.isNotEmpty)
                  Expanded(
                    child: IgnorePointer(
                      ignoring: savingProgress,
                      child: CustomScrollView(
                        center: center,
                        anchor: earlier.isEmpty ? 0 : 0.2,
                        slivers: [
                          history(earlier, older: true),
                          history(following, older: false),
                        ],
                      ),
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
