import 'package:flutter/material.dart';
import 'assets_api.dart';
import 'account_page.dart';
import 'desktop_layout.dart';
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

typedef _AssetExample = ({
  String title,
  String area,
  String price,
  String details,
  IconData specIcon,
  IconData? extraIcon,
  String? extraDetails,
  String category,
  String image,
});

const _assetExamples = <_AssetExample>[
  (
    title: 'Modern House in Kigamboni',
    area: 'Kigamboni, Dar es Salaam',
    price: 'TZS 120,000,000',
    details: '250 m²',
    specIcon: Icons.home_work_outlined,
    extraIcon: Icons.bed_outlined,
    extraDetails: '4 Beds',
    category: 'HOME',
    image: 'assets/marketplace/sample-house.webp',
  ),
  (
    title: 'Toyota Prado 150',
    area: 'Dar es Salaam',
    price: 'TZS 25,000,000',
    details: 'Automatic',
    specIcon: Icons.directions_car_outlined,
    extraIcon: Icons.groups_2_outlined,
    extraDetails: '7 Seats',
    category: 'CAR',
    image: 'assets/marketplace/sample-prado.webp',
  ),
  (
    title: 'HP EliteBook Laptop',
    area: 'Dar es Salaam',
    price: 'TZS 1,200,000',
    details: 'i5, 16GB, 512GB SSD',
    specIcon: Icons.laptop_outlined,
    extraIcon: null,
    extraDetails: null,
    category: 'ELECTRONICS',
    image: 'assets/marketplace/sample-laptop.webp',
  ),
  (
    title: 'Yamaha YBR 125',
    area: 'Dar es Salaam',
    price: 'TZS 1,500,000',
    details: '125cc, Excellent',
    specIcon: Icons.two_wheeler_rounded,
    extraIcon: null,
    extraDetails: null,
    category: 'CAR',
    image: 'assets/marketplace/sample-motorcycle.webp',
  ),
];

const _assetOwnerExamples = <(String name, int assets, String image)>[
  ('David Mrema', 42, 'assets/marketplace/owner-david.webp'),
  ('Amina Msuya', 38, 'assets/marketplace/owner-amina.webp'),
  ('James Kileo', 35, 'assets/marketplace/owner-james.webp'),
  ('Neema George', 33, 'assets/marketplace/owner-neema.webp'),
];

class AssetsPage extends StatefulWidget {
  const AssetsPage.browse({
    super.key,
    required Market this.market,
    this.token,
    this.memberId,
    this.onSignedIn,
    this.initialCategory,
    this.initialQuery = '',
  });
  const AssetsPage.mine({super.key, required String this.token})
    : market = null,
      memberId = null,
      onSignedIn = null,
      initialCategory = null,
      initialQuery = '';
  final Market? market;
  final String? token;
  final String? memberId;
  final ValueChanged<MemberSession>? onSignedIn;
  final String? initialCategory;
  final String initialQuery;

  @override
  State<AssetsPage> createState() => _AssetsPageState();
}

class _AssetsPageState extends State<AssetsPage> {
  late final search = TextEditingController(text: widget.initialQuery);
  final searchFocus = FocusNode();
  final area = TextEditingController();
  MemberSession? signedIn;
  late String? category = widget.initialCategory;
  String? term, error;
  late String query = widget.initialQuery;
  String selectedArea = '';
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
    searchFocus.dispose();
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
          if (category != null && categories.containsKey(category))
            'category': category!,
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

  Future<String?> ensureSignedIn() async {
    final existing = signedIn?.token ?? widget.token;
    if (existing != null) return existing;
    final session = await AccountPage.open(context);
    if (!mounted || session == null) return null;
    setState(() => signedIn = session);
    widget.onSignedIn?.call(session);
    return session.token;
  }

  Future<void> openEditor([Listing? listing]) async {
    final token = await ensureSignedIn();
    if (!mounted || token == null) return;
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        settings: const RouteSettings(arguments: HomeArea.listings),
        builder: (_) => ListingEditor(token: token, listing: listing),
      ),
    );
    if (mounted && changed == true) await load();
  }

  Future<void> openMyListings() async {
    final token = await ensureSignedIn();
    if (!mounted || token == null) return;
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        settings: const RouteSettings(arguments: HomeArea.listings),
        builder: (_) => AssetsPage.mine(token: token),
      ),
    );
  }

  Widget desktopMarketplace() {
    final market = widget.market!;

    Widget categoryTile(String label, IconData icon, String? code) => Expanded(
      child: Material(
        color: const Color(0xfff1f6ff),
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () {
            category = code;
            applyFilters();
          },
          child: Container(
            height: 116,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xffe4edfb)),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, color: const Color(0xff0965ff), size: 42),
                const SizedBox(height: 10),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Color(0xff08194e),
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    Widget categoriesPanel() => Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 13, 14, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.grid_view_rounded,
                  color: Color(0xff0965ff),
                  size: 28,
                ),
                const SizedBox(width: 9),
                const Expanded(
                  child: Text(
                    'Assets Categories',
                    style: TextStyle(
                      color: Color(0xff08194e),
                      fontSize: 21,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                TextButton.icon(
                  onPressed: () {
                    category = null;
                    applyFilters();
                  },
                  label: const Text('View All'),
                  iconAlignment: IconAlignment.end,
                  icon: const Icon(Icons.arrow_forward_rounded, size: 19),
                ),
              ],
            ),
            const SizedBox(height: 5),
            Row(
              children: [
                categoryTile('Real Estate', Icons.home_rounded, 'HOME'),
                const SizedBox(width: 10),
                categoryTile(
                  'Vehicles',
                  Icons.directions_car_filled_rounded,
                  'CAR',
                ),
                const SizedBox(width: 10),
                categoryTile(
                  'Electronics',
                  Icons.laptop_chromebook_rounded,
                  'ELECTRONICS',
                ),
                const SizedBox(width: 10),
                categoryTile('Furniture', Icons.weekend_rounded, 'FURNITURE'),
                const SizedBox(width: 10),
                categoryTile('Equipment', Icons.build_rounded, 'EQUIPMENT'),
                const SizedBox(width: 10),
                categoryTile('Others', Icons.more_horiz_rounded, 'OTHERS'),
              ],
            ),
          ],
        ),
      ),
    );

    Widget quickAction(
      IconData icon,
      String title,
      String subtitle,
      VoidCallback onTap,
    ) => Material(
      color: const Color(0xfff0f5fd),
      borderRadius: BorderRadius.circular(13),
      child: InkWell(
        borderRadius: BorderRadius.circular(13),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
          child: Row(
            children: [
              CircleAvatar(
                radius: 23,
                backgroundColor: Colors.white,
                child: Icon(icon, color: const Color(0xff0965ff), size: 27),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        color: Color(0xff075ce5),
                        fontWeight: FontWeight.w800,
                        fontSize: 13,
                      ),
                    ),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        color: Color(0xff17427f),
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded, color: Color(0xff0965ff)),
            ],
          ),
        ),
      ),
    );

    Widget quickActions() => Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Row(
              children: [
                Icon(Icons.bolt_rounded, color: Color(0xff0965ff), size: 27),
                SizedBox(width: 8),
                Text(
                  'Quick Actions',
                  style: TextStyle(
                    color: Color(0xff08194e),
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            quickAction(
              Icons.add_rounded,
              'Post an Asset',
              'List your asset',
              () => openEditor(),
            ),
            const SizedBox(height: 8),
            quickAction(
              Icons.search_rounded,
              'Find an Asset',
              'Search & explore',
              () => searchFocus.requestFocus(),
            ),
            const SizedBox(height: 8),
            quickAction(
              Icons.location_on_rounded,
              'Track Your Listing',
              'View status',
              openMyListings,
            ),
          ],
        ),
      ),
    );

    Widget sampleAsset(_AssetExample sample) => Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AspectRatio(
            aspectRatio: 1.86,
            child: Stack(
              fit: StackFit.expand,
              children: [
                Image.asset(sample.image, fit: BoxFit.cover),
                Positioned(
                  top: 9,
                  right: 9,
                  child: CircleAvatar(
                    radius: 17,
                    backgroundColor: Colors.white,
                    child: IconButton(
                      padding: EdgeInsets.zero,
                      iconSize: 21,
                      onPressed: () {},
                      color: const Color(0xff0965ff),
                      icon: const Icon(Icons.favorite_border_rounded),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(11, 9, 9, 9),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    sample.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Color(0xff08194e),
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      const Icon(
                        Icons.location_on_rounded,
                        size: 17,
                        color: Color(0xff2264c6),
                      ),
                      const SizedBox(width: 3),
                      Expanded(
                        child: Text(
                          sample.area,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Color(0xff244c87),
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 7),
                  Text(
                    sample.price,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Color(0xff0965ff),
                      fontSize: 19,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Row(
                    children: [
                      Icon(
                        sample.specIcon,
                        size: 17,
                        color: const Color(0xff596171),
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          sample.details,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Color(0xff08194e),
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      if (sample.extraDetails != null) ...[
                        const SizedBox(width: 9),
                        Icon(
                          sample.extraIcon,
                          size: 17,
                          color: const Color(0xff596171),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          sample.extraDetails!,
                          style: const TextStyle(
                            color: Color(0xff08194e),
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ],
                  ),
                  const Spacer(),
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: () => _SampleAssetCard(
                            sample: sample,
                          ).showDetails(context),
                          icon: const Icon(Icons.visibility_rounded, size: 18),
                          label: const Text('View Details'),
                          style: FilledButton.styleFrom(
                            minimumSize: const Size(0, 40),
                            backgroundColor: const Color(0xff0965ff),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                            padding: const EdgeInsets.symmetric(horizontal: 5),
                          ),
                        ),
                      ),
                      const SizedBox(width: 7),
                      IconButton(
                        tooltip: 'Contact owner',
                        onPressed: () {},
                        icon: const Icon(Icons.call_rounded),
                        style: IconButton.styleFrom(
                          fixedSize: const Size(44, 40),
                          foregroundColor: const Color(0xff0965ff),
                          side: const BorderSide(color: Color(0xffd5e4ff)),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );

    Widget liveAsset(Listing listing) => _DesktopAssetCard(
      listing: listing,
      marketName: market.name,
      onOpen: () => Navigator.of(context).push(
        MaterialPageRoute(
          settings: const RouteSettings(arguments: HomeArea.assets),
          builder: (_) => _Detail(
            id: listing.id,
            market: market,
            token: signedIn?.token ?? widget.token,
            memberId: signedIn?.memberId ?? widget.memberId,
            onSignedIn: (session) {
              setState(() => signedIn = session);
              widget.onSignedIn?.call(session);
            },
          ),
        ),
      ),
    );

    Widget featuredCards(double width) {
      final liveRows = category != null && !categories.containsKey(category)
          ? rows.where((item) => item.category == category).toList()
          : rows;
      if (liveRows.isNotEmpty) {
        return GridView.count(
          crossAxisCount: 4,
          crossAxisSpacing: 12,
          mainAxisSpacing: 12,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          childAspectRatio: (width / 4) / 350,
          children: [for (final item in liveRows.take(4)) liveAsset(item)],
        );
      }
      if (market.code == 'TZ') {
        final examples = _assetExamples.where((sample) {
          if (category != null && sample.category != category) return false;
          if (term != null && term != 'SALE') return false;
          final queryMatches =
              query.isEmpty ||
              '${sample.title} ${sample.area} ${sample.details}'
                  .toLowerCase()
                  .contains(query.toLowerCase());
          final areaMatches =
              selectedArea.isEmpty ||
              sample.area.toLowerCase().contains(selectedArea.toLowerCase());
          return queryMatches && areaMatches;
        }).toList();
        if (examples.isEmpty) return const Text('No featured assets.');
        return GridView.count(
          crossAxisCount: 4,
          crossAxisSpacing: 12,
          mainAxisSpacing: 12,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          childAspectRatio: (width / 4) / 350,
          children: [for (final sample in examples) sampleAsset(sample)],
        );
      }
      if (busy) return const LinearProgressIndicator();
      if (error != null) return Text(error!);
      return const Text('No featured assets.');
    }

    Widget ownerCard(String name, int count, String image) => Card(
      margin: EdgeInsets.zero,
      color: const Color(0xfff8faff),
      child: SizedBox(
        height: 136,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Row(
            children: [
              CircleAvatar(radius: 38, backgroundImage: AssetImage(image)),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Color(0xff08194e),
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        const SizedBox(width: 5),
                        const Icon(
                          Icons.verified_rounded,
                          size: 17,
                          color: Color(0xff0965ff),
                        ),
                      ],
                    ),
                    Text(
                      '($count Assets)',
                      style: const TextStyle(
                        color: Color(0xff244c87),
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 6),
                    SizedBox(
                      width: double.infinity,
                      height: 35,
                      child: FilledButton(
                        onPressed: () {},
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xffedf4ff),
                          foregroundColor: const Color(0xff0965ff),
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(20),
                          ),
                        ),
                        child: const Text(
                          'View Profile',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );

    return ColoredBox(
      color: const Color(0xfff5f8fd),
      child: SafeArea(
        child: LayoutBuilder(
          builder: (context, box) {
            final padding = box.maxWidth >= 1100 ? 22.0 : 12.0;
            final fullWidth = box.maxWidth - padding * 2;
            final hasQuickActions = fullWidth >= 1180;
            final rightWidth = hasQuickActions ? 220.0 : 0.0;
            final gap = hasQuickActions ? 16.0 : 0.0;
            final listingWidth = fullWidth - rightWidth - gap;
            final body = ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.all(padding),
              children: [
                categoriesPanel(),
                const SizedBox(height: 24),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              const Icon(
                                Icons.star_rounded,
                                color: Color(0xff0965ff),
                                size: 31,
                              ),
                              const SizedBox(width: 8),
                              const Expanded(
                                child: Text(
                                  'Featured Assets',
                                  style: TextStyle(
                                    color: Color(0xff08194e),
                                    fontSize: 21,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                              TextButton.icon(
                                onPressed: () {
                                  if (next != null) {
                                    load(more: true);
                                  } else {
                                    load();
                                  }
                                },
                                label: const Text('View All'),
                                iconAlignment: IconAlignment.end,
                                icon: const Icon(
                                  Icons.arrow_forward_rounded,
                                  size: 19,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          SizedBox(
                            height: 350,
                            child: featuredCards(listingWidth),
                          ),
                        ],
                      ),
                    ),
                    if (hasQuickActions) ...[
                      SizedBox(width: gap),
                      SizedBox(width: rightWidth, child: quickActions()),
                    ],
                  ],
                ),
                if (market.code == 'TZ') ...[
                  const SizedBox(height: 18),
                  Card(
                    margin: EdgeInsets.zero,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
                      child: Column(
                        children: [
                          Row(
                            children: [
                              const Icon(
                                Icons.people_rounded,
                                color: Color(0xff0965ff),
                                size: 29,
                              ),
                              const SizedBox(width: 9),
                              const Expanded(
                                child: Text(
                                  'Top Asset Owners',
                                  style: TextStyle(
                                    color: Color(0xff08194e),
                                    fontSize: 21,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                              TextButton.icon(
                                onPressed: () {},
                                label: const Text('View All'),
                                iconAlignment: IconAlignment.end,
                                icon: const Icon(
                                  Icons.arrow_forward_rounded,
                                  size: 19,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              for (final (index, owner)
                                  in _assetOwnerExamples.indexed) ...[
                                if (index > 0) const SizedBox(width: 10),
                                Expanded(
                                  child: ownerCard(
                                    owner.$1,
                                    owner.$2,
                                    owner.$3,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            );
            return RefreshIndicator(onRefresh: load, child: body);
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final market = widget.market;
    final desktop = market != null && isDesktop(context);
    final AppBar appBar;
    if (desktop) {
      appBar = connectPageBar(
        context,
        showBrand: false,
        showBack: false,
        menuLeadingWidth: 104,
        title: SizedBox(
          width: (MediaQuery.sizeOf(context).width * .32).clamp(220.0, 520.0),
          child: TextField(
            controller: search,
            focusNode: searchFocus,
            maxLength: 120,
            textInputAction: TextInputAction.search,
            onSubmitted: (_) => applyFilters(),
            decoration: InputDecoration(
              hintText: 'Search assets...',
              counterText: '',
              prefixIcon: const Icon(
                Icons.search_rounded,
                color: Color(0xff0965ff),
              ),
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
            icon: const Icon(
              Icons.location_on_rounded,
              size: 24,
              color: Color(0xff0965ff),
            ),
            label: Row(
              children: [
                Text(market.code == 'TZ' ? 'Dar es Salaam' : market.name),
                const Icon(Icons.keyboard_arrow_down_rounded),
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
        title: Text(mine ? 'My listings' : 'Marketplace'),
        waterfront: true,
      );
    }
    final filters = <Widget>[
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
    ];
    final results = <Widget>[
      if (!mine)
        MarketplaceCards(
          children: [
            for (final item in rows)
              _BrowseListingCard(
                listing: item,
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => _Detail(
                      id: item.id,
                      market: widget.market!,
                      token: signedIn?.token ?? widget.token,
                      memberId: signedIn?.memberId ?? widget.memberId,
                      onSignedIn: (session) {
                        signedIn = session;
                        widget.onSignedIn?.call(session);
                      },
                    ),
                  ),
                ),
              ),
          ],
        )
      else
        for (final item in rows)
          Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: _OwnerListingCard(
              listing: item,
              token: widget.token!,
              onEdit: () => openEditor(item),
              onInquiries: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => ConversationInboxPage.listing(
                    token: widget.token!,
                    listingId: item.id,
                    listingTitle: item.title,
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
      ] else if (!busy && rows.isEmpty && mine)
        Card(
          margin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 40),
            child: Column(
              children: [
                Icon(
                  Icons.inventory_2_outlined,
                  size: 40,
                  color: Theme.of(context).colorScheme.primary,
                ),
                const SizedBox(height: 16),
                Text(
                  'No listings yet',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 8),
                const Text(
                  'Create a listing to save a draft or publish it to the marketplace.',
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        )
      else if (!busy && rows.isEmpty)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 36),
          child: Column(
            children: [
              Text(
                'No listings match this search.',
                textAlign: TextAlign.center,
              ),
              if (category != null ||
                  term != null ||
                  query.isNotEmpty ||
                  selectedArea.isNotEmpty)
                TextButton(
                  onPressed: () {
                    search.clear();
                    area.clear();
                    category = null;
                    term = null;
                    applyFilters();
                  },
                  child: const Text('Clear filters'),
                ),
            ],
          ),
        ),
      if (!busy && next != null && error == null)
        TextButton(
          onPressed: () => load(more: true),
          child: const Text('Load more'),
        ),
    ];
    return Scaffold(
      appBar: appBar,
      backgroundColor: mine ? const Color(0xfff5f8fd) : null,
      body: SafeArea(
        child: isDesktop(context) && market != null
            ? desktopMarketplace()
            : Center(
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: mine ? 1080 : 640),
                  child: RefreshIndicator(
                    onRefresh: load,
                    child: ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(18, 12, 18, 92),
                      children: [
                        if (mine)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            child: Wrap(
                              alignment: WrapAlignment.spaceBetween,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              spacing: 16,
                              runSpacing: 8,
                              children: [
                                Text(
                                  rows.isEmpty
                                      ? 'Your listings'
                                      : '${rows.length}${next == null ? '' : '+'} ${rows.length == 1 && next == null ? 'listing' : 'listings'}',
                                  style: Theme.of(context).textTheme.titleLarge,
                                ),
                                FilledButton.icon(
                                  onPressed: () => openEditor(),
                                  icon: const Icon(Icons.add),
                                  label: const Text('New listing'),
                                ),
                              ],
                            ),
                          ),
                        ...filters,
                        ...results,
                      ],
                    ),
                  ),
                ),
              ),
      ),
    );
  }
}

class _OwnerListingCard extends StatelessWidget {
  const _OwnerListingCard({
    required this.listing,
    required this.token,
    required this.onEdit,
    required this.onInquiries,
  });

  final Listing listing;
  final String token;
  final VoidCallback onEdit, onInquiries;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final published = listing.status == 'PUBLISHED';
    final photo = listing.coverId != null
        ? ListingCover(listing: listing, token: token)
        : DecoratedBox(
            decoration: BoxDecoration(
              color: colors.primaryContainer,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Center(
              child: Icon(
                _icons[listing.category] ?? Icons.category_outlined,
                color: colors.primary,
                size: 44,
              ),
            ),
          );
    final details = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            color: published
                ? const Color(0xffe2f5ec)
                : const Color(0xfff1f3f7),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
            child: Text(
              published ? 'Published' : 'Draft · Only you',
              style: theme.textTheme.labelMedium?.copyWith(
                color: published
                    ? const Color(0xff176144)
                    : const Color(0xff45556c),
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
        const SizedBox(height: 10),
        Text(listing.title, style: theme.textTheme.headlineSmall),
        const SizedBox(height: 4),
        Row(
          children: [
            Icon(
              Icons.place_outlined,
              size: 17,
              color: colors.onSurfaceVariant,
            ),
            const SizedBox(width: 4),
            Flexible(
              child: Text(listing.area, style: theme.textTheme.bodyMedium),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Wrap(
          spacing: 10,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              listing.formattedPrice,
              style: theme.textTheme.titleLarge?.copyWith(
                color: colors.primary,
              ),
            ),
            Text(
              terms[listing.term] ?? listing.term,
              style: theme.textTheme.bodyMedium,
            ),
          ],
        ),
        const Divider(height: 26),
        Wrap(
          spacing: 12,
          runSpacing: 4,
          children: [
            FilledButton.tonalIcon(
              onPressed: onEdit,
              icon: const Icon(Icons.edit_outlined, size: 18),
              label: const Text('Edit listing'),
            ),
            TextButton.icon(
              onPressed: onInquiries,
              icon: const Icon(Icons.forum_outlined, size: 18),
              label: const Text('Buyer inquiries'),
            ),
          ],
        ),
      ],
    );
    return Card(
      margin: EdgeInsets.zero,
      color: colors.surface,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onEdit,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: LayoutBuilder(
            builder: (context, box) {
              if (box.maxWidth < 620) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    AspectRatio(aspectRatio: 2.2, child: photo),
                    const SizedBox(height: 18),
                    details,
                  ],
                );
              }
              final photoWidth = (box.maxWidth * .38).clamp(220.0, 380.0);
              return Stack(
                children: [
                  Positioned(
                    top: 0,
                    bottom: 0,
                    left: 0,
                    width: photoWidth,
                    child: photo,
                  ),
                  Padding(
                    padding: EdgeInsets.fromLTRB(photoWidth + 24, 8, 8, 8),
                    child: details,
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _BrowseListingCard extends StatelessWidget {
  const _BrowseListingCard({required this.listing, required this.onTap});
  final Listing listing;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              SizedBox.square(
                dimension: 76,
                child: listing.coverId == null
                    ? DecoratedBox(
                        decoration: BoxDecoration(
                          color: colors.primaryContainer,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Icon(
                          _icons[listing.category] ?? Icons.category_outlined,
                          color: colors.primary,
                          size: 32,
                        ),
                      )
                    : ListingCover(listing: listing),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      listing.title,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      listing.area,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          listing.formattedPrice,
                          style: theme.textTheme.titleMedium?.copyWith(
                            color: colors.primary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          terms[listing.term] ?? listing.term,
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DesktopAssetCard extends StatelessWidget {
  const _DesktopAssetCard({
    required this.listing,
    required this.marketName,
    required this.onOpen,
  });

  final Listing listing;
  final String marketName;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AspectRatio(
            aspectRatio: 1.62,
            child: listing.coverId != null
                ? ListingCover(listing: listing)
                : DecoratedBox(
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        colors: [Color(0xffeaf2ff), Color(0xfff4f7fd)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                    ),
                    child: Icon(
                      _icons[listing.category] ?? Icons.category_outlined,
                      color: const Color(0xff075ce5),
                      size: 54,
                    ),
                  ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(15, 14, 15, 15),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  listing.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: const Color(0xff102859),
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    const Icon(
                      Icons.place_outlined,
                      size: 17,
                      color: Color(0xff075ce5),
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        '${listing.area} · $marketName',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: const Color(0xff526580),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  listing.formattedPrice,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleLarge?.copyWith(
                    color: const Color(0xff075ce5),
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    Chip(
                      visualDensity: VisualDensity.compact,
                      label: Text(categories[listing.category] ?? 'Asset'),
                      backgroundColor: const Color(0xffedf4ff),
                      side: BorderSide.none,
                    ),
                    Chip(
                      visualDensity: VisualDensity.compact,
                      label: Text(terms[listing.term] ?? listing.term),
                      backgroundColor: const Color(0xfff1f4f8),
                      side: BorderSide.none,
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                FilledButton.icon(
                  onPressed: onOpen,
                  icon: const Icon(Icons.visibility_outlined, size: 18),
                  label: const Text('View details'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SampleAssetCard extends StatelessWidget {
  const _SampleAssetCard({required this.sample});
  final _AssetExample sample;

  Future<void> showDetails(BuildContext context) => showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(sample.title),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Image.asset(
              sample.image,
              width: double.infinity,
              height: 170,
              fit: BoxFit.cover,
            ),
          ),
          const SizedBox(height: 14),
          Text(sample.area),
          const SizedBox(height: 4),
          Text(
            sample.price,
            style: const TextStyle(
              color: Color(0xff075ce5),
              fontWeight: FontWeight.w800,
              fontSize: 18,
            ),
          ),
          const SizedBox(height: 4),
          Text(sample.details),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Close'),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) => Card(
    margin: EdgeInsets.zero,
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: () => showDetails(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AspectRatio(
            aspectRatio: 1.62,
            child: Stack(
              fit: StackFit.expand,
              children: [
                Image.asset(sample.image, fit: BoxFit.cover),
                Positioned(
                  left: 10,
                  top: 10,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(30),
                    ),
                    child: const Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      child: Text(
                        'Sample',
                        style: TextStyle(
                          color: Color(0xff075ce5),
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 13, 14, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  sample.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Color(0xff102859),
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    const Icon(
                      Icons.place_outlined,
                      color: Color(0xff075ce5),
                      size: 17,
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        sample.area,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Color(0xff526580),
                          fontSize: 13,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  sample.price,
                  style: const TextStyle(
                    color: Color(0xff075ce5),
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  sample.details,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Color(0xff526580),
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: () => showDetails(context),
                  icon: const Icon(Icons.visibility_outlined, size: 17),
                  label: const Text('Preview example'),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

Future<void> openConversationListing(BuildContext context, int listingId) =>
    Navigator.of(context).push<void>(
      MaterialPageRoute(builder: (_) => _Detail.fromConversation(listingId)),
    );

class _Detail extends StatefulWidget {
  const _Detail({
    required this.id,
    required Market this.market,
    required ValueChanged<MemberSession> this.onSignedIn,
    this.token,
    this.memberId,
  });
  const _Detail.fromConversation(this.id)
    : market = null,
      token = null,
      memberId = null,
      onSignedIn = null;

  final Market? market;
  final int id;
  final String? token, memberId;
  final ValueChanged<MemberSession>? onSignedIn;
  @override
  State<_Detail> createState() => _DetailState();
}

class _DetailState extends State<_Detail> {
  late Future<Listing> result = fetchListing(widget.id);
  MemberSession? signedIn;

  Future<void> contactOwner(Listing item) async {
    var token = signedIn?.token ?? widget.token;
    if (token == null) {
      final session = await AccountPage.open(context, listingTitle: item.title);
      if (!mounted || session == null) return;
      setState(() => signedIn = session);
      widget.onSignedIn!(session);
      if (session.memberId == item.ownerId) return;
      token = session.token;
    }
    final inquiry = ListingInquiryPage(
      token: token,
      listingId: item.id,
      title: item.title,
      ownerId: item.ownerId!,
      ownerName: item.owner,
    );
    await Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => inquiry));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: connectPageBar(context, title: const Text('Listing details')),
    body: SafeArea(
      child: FutureBuilder<Listing>(
        future: result,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(assetMessage(snapshot.error)),
                  TextButton(
                    onPressed: () => setState(() {
                      result = fetchListing(widget.id);
                    }),
                    child: const Text('Try again'),
                  ),
                ],
              ),
            );
          }
          return details(snapshot.requireData);
        },
      ),
    ),
  );

  Widget details(Listing item) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final wide =
        isDesktop(context) && MediaQuery.textScalerOf(context).scale(16) <= 24;
    final market = widget.market;
    final country = market != null && market.code == item.market
        ? market.name
        : item.market;
    final heading = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(
              _icons[item.category] ?? Icons.category_outlined,
              color: colors.primary,
              size: 20,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                categories[item.category] ?? item.category,
                style: theme.textTheme.labelLarge,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Semantics(
          header: true,
          child: Text(item.title, style: theme.textTheme.headlineMedium),
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            Icon(
              Icons.place_outlined,
              size: 18,
              color: colors.onSurfaceVariant,
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                '${item.area} · $country',
                style: theme.textTheme.bodyLarge,
              ),
            ),
          ],
        ),
      ],
    );
    final price = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          item.formattedPrice,
          style: theme.textTheme.headlineSmall?.copyWith(color: colors.primary),
        ),
        Text(terms[item.term] ?? item.term, style: theme.textTheme.bodyMedium),
      ],
    );
    final memberId = signedIn?.memberId ?? widget.memberId;
    final guest = signedIn == null && widget.token == null;
    final seller = <Widget>[
      ListTile(
        contentPadding: EdgeInsets.zero,
        leading: const CircleAvatar(child: Icon(Icons.person_outline)),
        title: const Text('Listed by'),
        subtitle: Text(item.owner, style: theme.textTheme.titleMedium),
      ),
      if (item.ownerId != null && memberId == item.ownerId)
        const Text('This is your listing.')
      else if (widget.onSignedIn != null &&
          item.ownerId != null &&
          (guest || memberId != null))
        FilledButton.icon(
          onPressed: () => contactOwner(item),
          icon: const Icon(Icons.chat_bubble_outline),
          label: Text(guest ? 'Sign in to message owner' : 'Message owner'),
        ),
    ];
    final description = <Widget>[
      if (item.description.trim().isNotEmpty) ...[
        Text('Description', style: theme.textTheme.titleLarge),
        const SizedBox(height: 8),
        Text(
          item.description,
          style: theme.textTheme.bodyLarge?.copyWith(height: 1.5),
        ),
      ],
    ];
    final photo = item.coverId == null ? null : _ListingPhoto(item);
    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: wide ? 1200 : 680),
        child: ListView(
          padding: EdgeInsets.all(wide ? 32 : 20),
          children: [
            if (wide)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    flex: 3,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        photo ?? heading,
                        const SizedBox(height: 24),
                        ...description,
                      ],
                    ),
                  ),
                  const SizedBox(width: 28),
                  Expanded(
                    flex: 2,
                    child: Card(
                      margin: EdgeInsets.zero,
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (photo != null) ...[
                              heading,
                              const SizedBox(height: 24),
                            ],
                            price,
                            const Divider(height: 32),
                            ...seller,
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              )
            else ...[
              heading,
              const SizedBox(height: 16),
              price,
              if (photo != null) ...[const SizedBox(height: 20), photo],
              const SizedBox(height: 24),
              ...description,
              const Divider(height: 32),
              ...seller,
            ],
          ],
        ),
      ),
    );
  }
}

class _ListingPhoto extends StatelessWidget {
  const _ListingPhoto(this.item);
  final Listing item;

  @override
  Widget build(BuildContext context) => AspectRatio(
    aspectRatio: 1.65,
    child: Stack(
      fit: StackFit.expand,
      children: [
        ListingCover(listing: item),
        Positioned(
          bottom: 12,
          right: 12,
          child: IconButton.filled(
            tooltip: 'Expand photo',
            icon: const Icon(Icons.fullscreen),
            style: IconButton.styleFrom(
              backgroundColor: Colors.white,
              foregroundColor: Theme.of(context).colorScheme.primary,
            ),
            onPressed: () => showDialog<void>(
              context: context,
              builder: (context) => Dialog.fullscreen(
                child: Scaffold(
                  appBar: AppBar(
                    leading: const CloseButton(),
                    title: Text(
                      item.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  body: SafeArea(
                    child: SizedBox.expand(
                      child: InteractiveViewer(
                        child: ListingCover(listing: item, fit: BoxFit.contain),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    ),
  );
}
