import 'package:flutter/material.dart';
import 'assets_api.dart';
import 'listing_editor.dart';
import 'listing_cover.dart';
import 'service_requests_page.dart'
    show ConversationInboxPage, ListingInquiryPage;

const _icons = {
  'HOME': Icons.house_outlined,
  'ROOM': Icons.bed_outlined,
  'CAR': Icons.directions_car_outlined,
  'LAND': Icons.landscape_outlined,
};

class AssetsPage extends StatefulWidget {
  const AssetsPage.browse({
    super.key,
    required Market this.market,
    this.token,
    this.memberId,
  });
  const AssetsPage.mine({super.key, required String this.token})
    : market = null,
      memberId = null;
  final Market? market;
  final String? token;
  final String? memberId;

  @override
  State<AssetsPage> createState() => _AssetsPageState();
}

class _AssetsPageState extends State<AssetsPage> {
  final search = TextEditingController();
  final area = TextEditingController();
  String? category, term, error;
  String query = '', selectedArea = '';
  List<Listing> rows = [];
  int? next;
  int revision = 0;
  bool busy = true;
  bool get mine => widget.market == null;

  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  void dispose() {
    search.dispose();
    area.dispose();
    super.dispose();
  }

  Future<void> load({bool more = false}) async {
    final request = ++revision;
    final cursor = more ? next : null;
    setState(() {
      busy = true;
      error = null;
      if (!more) {
        rows = [];
        next = null;
      }
    });
    try {
      final page = await fetchListings(
        token: mine ? widget.token : null,
        before: cursor,
        filters: {
          if (!mine) 'market': widget.market!.code,
          if (category != null) 'category': category!,
          if (term != null) 'terms': term!,
          if (query.isNotEmpty) 'q': query,
          if (selectedArea.isNotEmpty) 'area': selectedArea,
        },
      );
      if (!mounted || request != revision) return;
      setState(() {
        rows = [...rows, ...page.items];
        next = page.next;
        busy = false;
      });
    } catch (e) {
      if (!mounted || request != revision) return;
      setState(() {
        busy = false;
        error = assetMessage(e);
      });
    }
  }

  void applyFilters() {
    query = search.text.trim();
    selectedArea = area.text.trim();
    load();
  }

  Future<void> openEditor([Listing? listing]) async {
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => ListingEditor(token: widget.token!, listing: listing),
      ),
    );
    if (mounted && changed == true) await load();
  }

  @override
  Widget build(BuildContext context) {
    final market = widget.market;
    return Scaffold(
      appBar: AppBar(title: Text(mine ? 'My listings' : 'Assets')),
      floatingActionButton: mine
          ? FloatingActionButton.extended(
              onPressed: () => openEditor(),
              icon: const Icon(Icons.add),
              label: const Text('New listing'),
            )
          : null,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: RefreshIndicator(
              onRefresh: load,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(18, 12, 18, 92),
                children: [
                  if (market != null) ...[
                    Row(
                      children: [
                        const Icon(Icons.place_outlined, size: 18),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            market.name,
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: search,
                      maxLength: 120,
                      textInputAction: TextInputAction.search,
                      onSubmitted: (_) => applyFilters(),
                      decoration: InputDecoration(
                        hintText: 'Search homes, cars or land',
                        counterText: '',
                        filled: true,
                        border: const OutlineInputBorder(
                          borderRadius: BorderRadius.all(Radius.circular(20)),
                        ),
                        suffixIcon: IconButton(
                          tooltip: 'Search',
                          icon: const Icon(Icons.search),
                          onPressed: applyFilters,
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 6,
                      children: [
                        for (final code in [null, ...categories.keys])
                          ChoiceChip(
                            label: Text(categories[code] ?? 'All'),
                            selected: category == code,
                            onSelected: (_) {
                              category = code;
                              applyFilters();
                            },
                          ),
                      ],
                    ),
                    ExpansionTile(
                      title: const Text('More filters'),
                      tilePadding: EdgeInsets.zero,
                      children: [
                        TextField(
                          controller: area,
                          maxLength: 120,
                          onSubmitted: (_) => applyFilters(),
                          decoration: const InputDecoration(
                            labelText: 'Area',
                            counterText: '',
                          ),
                        ),
                        Wrap(
                          spacing: 6,
                          children: [
                            for (final code in terms.keys)
                              FilterChip(
                                label: Text(terms[code]!),
                                selected: term == code,
                                onSelected: (on) {
                                  term = on ? code : null;
                                  applyFilters();
                                },
                              ),
                          ],
                        ),
                        TextButton(
                          onPressed: applyFilters,
                          child: const Text('Apply filters'),
                        ),
                      ],
                    ),
                  ],
                  for (final item in rows)
                    Card(
                      color: Theme.of(context).colorScheme.surfaceContainerLow,
                      elevation: 0,
                      margin: const EdgeInsets.only(top: 10),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 8,
                        ),
                        leading: item.coverId != null
                            ? SizedBox.square(
                                dimension: 54,
                                child: ListingCover(
                                  listing: item,
                                  token: mine ? widget.token : null,
                                ),
                              )
                            : CircleAvatar(
                                child: Icon(
                                  _icons[item.category] ??
                                      Icons.category_outlined,
                                ),
                              ),
                        title: Text(
                          item.title,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              [
                                '${item.formattedPrice} · ${terms[item.term] ?? item.term}',
                                [
                                  item.area,
                                  if (mine)
                                    item.status == 'DRAFT'
                                        ? 'Draft'
                                        : 'Published',
                                ].join(' · '),
                              ].join('\n'),
                            ),
                            if (mine)
                              TextButton.icon(
                                onPressed: () => Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (_) =>
                                        ConversationInboxPage.listing(
                                          token: widget.token!,
                                          listingId: item.id,
                                          listingTitle: item.title,
                                        ),
                                  ),
                                ),
                                icon: const Icon(Icons.forum_outlined),
                                label: const Text('Buyer inquiries'),
                              ),
                          ],
                        ),
                        trailing: Icon(
                          mine ? Icons.edit_outlined : Icons.chevron_right,
                        ),
                        onTap: () => mine
                            ? openEditor(item)
                            : Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => _Detail(
                                    id: item.id,
                                    token: widget.token,
                                    memberId: widget.memberId,
                                  ),
                                ),
                              ),
                      ),
                    ),
                  if (busy)
                    const Padding(
                      padding: EdgeInsets.all(24),
                      child: Center(child: CircularProgressIndicator()),
                    ),
                  if (error != null) ...[
                    Text(error!),
                    TextButton(
                      onPressed: () => load(more: next != null),
                      child: const Text('Try again'),
                    ),
                  ] else if (!busy && rows.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 36),
                      child: Text(
                        mine
                            ? 'Your drafts and published listings will appear here.'
                            : 'No listings match this search.',
                        textAlign: TextAlign.center,
                      ),
                    ),
                  if (!busy && next != null && error == null)
                    TextButton(
                      onPressed: () => load(more: true),
                      child: const Text('Load more'),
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

class _Detail extends StatefulWidget {
  const _Detail({required this.id, this.token, this.memberId});
  final int id;
  final String? token, memberId;
  @override
  State<_Detail> createState() => _DetailState();
}

class _DetailState extends State<_Detail> {
  late Future<Listing> result = fetchListing(widget.id);
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Listing details')),
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: FutureBuilder<Listing>(
            future: result,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const Center(child: CircularProgressIndicator());
              }
              if (snapshot.hasError) {
                return Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(assetMessage(snapshot.error)),
                    TextButton(
                      onPressed: () =>
                          setState(() => result = fetchListing(widget.id)),
                      child: const Text('Try again'),
                    ),
                  ],
                );
              }
              final item = snapshot.requireData;
              final theme = Theme.of(context);
              return ListView(
                padding: const EdgeInsets.all(24),
                children: [
                  if (item.coverId != null) ...[
                    AspectRatio(
                      aspectRatio: 1.6,
                      child: ListingCover(listing: item),
                    ),
                    const SizedBox(height: 16),
                  ],
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Chip(
                      avatar: Icon(_icons[item.category]),
                      label: Text(terms[item.term] ?? item.term),
                    ),
                  ),
                  Text(item.title, style: theme.textTheme.headlineMedium),
                  const SizedBox(height: 8),
                  Text(
                    item.formattedPrice,
                    style: theme.textTheme.titleLarge?.copyWith(
                      color: theme.colorScheme.primary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text('${item.area} · ${item.market}'),
                  const Divider(height: 32),
                  Text(item.description, style: theme.textTheme.bodyLarge),
                  const SizedBox(height: 24),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const CircleAvatar(
                      child: Icon(Icons.person_outline),
                    ),
                    title: Text(item.owner),
                    subtitle: const Text('Listed by'),
                  ),
                  if (widget.token != null &&
                      widget.memberId != null &&
                      item.ownerId != null &&
                      widget.memberId != item.ownerId)
                    FilledButton.icon(
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => ListingInquiryPage(
                            token: widget.token!,
                            listingId: item.id,
                            title: item.title,
                            ownerId: item.ownerId!,
                          ),
                        ),
                      ),
                      icon: const Icon(Icons.chat_bubble_outline),
                      label: const Text('Message owner'),
                    ),
                ],
              );
            },
          ),
        ),
      ),
    ),
  );
}
