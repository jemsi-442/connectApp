import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/material.dart';
import 'assets_api.dart';
import 'account_page.dart';
import 'desktop_layout.dart';
import 'listing_editor.dart';
import 'listing_cover.dart';
import 'service_requests_page.dart'
    show ConversationInboxPage, ListingInquiryPage, HomeInboxEntry;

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
  String description,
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
    description:
        'A modern family home with generous living space, four bedrooms and a 250 m² area.',
    details: '250 m²',
    specIcon: Icons.home_work_outlined,
    extraIcon: Icons.bed_outlined,
    extraDetails: '4 Beds',
    category: 'HOME',
    image: 'assets/marketplace/sample-house-hq.webp',
  ),
  (
    title: 'Toyota Prado 150',
    area: 'Dar es Salaam',
    price: 'TZS 25,000,000',
    description: 'A seven-seat Toyota Prado with automatic transmission.',
    details: 'Automatic',
    specIcon: Icons.directions_car_outlined,
    extraIcon: Icons.groups_2_outlined,
    extraDetails: '7 Seats',
    category: 'CAR',
    image: 'assets/marketplace/sample-prado-hq.webp',
  ),
  (
    title: 'HP EliteBook Laptop',
    area: 'Dar es Salaam',
    price: 'TZS 1,200,000',
    description:
        'HP EliteBook laptop with an Intel Core i5 processor, 16 GB memory and 512 GB SSD storage.',
    details: 'i5, 16GB, 512GB SSD',
    specIcon: Icons.laptop_outlined,
    extraIcon: null,
    extraDetails: null,
    category: 'ELECTRONICS',
    image: 'assets/marketplace/sample-laptop-hq.webp',
  ),
  (
    title: 'Yamaha YBR 125',
    area: 'Dar es Salaam',
    price: 'TZS 1,500,000',
    description:
        'Yamaha YBR motorcycle with a 125cc engine, in excellent condition.',
    details: '125cc, Excellent',
    specIcon: Icons.two_wheeler_rounded,
    extraIcon: null,
    extraDetails: null,
    category: 'CAR',
    image: 'assets/marketplace/sample-motorcycle-hq.webp',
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
    this.displayName,
    this.onSignedIn,
    this.initialCategory,
    this.initialQuery = '',
    this.previewMode = false,
  });
  const AssetsPage.mine({super.key, required String this.token})
    : market = null,
      memberId = null,
      displayName = null,
      onSignedIn = null,
      initialCategory = null,
      initialQuery = '',
      previewMode = false;
  final Market? market;
  final String? token;
  final String? memberId;
  final String? displayName;
  final ValueChanged<MemberSession>? onSignedIn;
  final String? initialCategory;
  final String initialQuery;
  final bool previewMode;

  @override
  State<AssetsPage> createState() => _AssetsPageState();
}

/// Loads the currently available default market and opens Assets directly.
/// Market choice belongs in the location control on the Assets page, not in
/// a separate interstitial screen.
class AssetsMarketEntry extends StatefulWidget {
  const AssetsMarketEntry({
    super.key,
    this.token,
    this.memberId,
    this.displayName,
    this.onSignedIn,
    this.initialCategory,
    this.initialQuery = '',
    this.previewMode = false,
  });

  final String? token, memberId, displayName;
  final ValueChanged<MemberSession>? onSignedIn;
  final String? initialCategory;
  final String initialQuery;
  final bool previewMode;

  @override
  State<AssetsMarketEntry> createState() => _AssetsMarketEntryState();
}

class _AssetsMarketEntryState extends State<AssetsMarketEntry> {
  late Future<List<Market>> markets = fetchMarkets();

  @override
  Widget build(BuildContext context) {
    if (widget.previewMode) {
      return AssetsPage.browse(
        market: (code: 'TZ', name: 'Tanzania', currency: 'TZS'),
        token: widget.token,
        memberId: widget.memberId,
        displayName: widget.displayName,
        onSignedIn: widget.onSignedIn,
        initialCategory: widget.initialCategory,
        initialQuery: widget.initialQuery,
        previewMode: true,
      );
    }
    return FutureBuilder<List<Market>>(
      future: markets,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        if (kDebugMode && (snapshot.hasError || snapshot.data!.isEmpty)) {
          return AssetsPage.browse(
            market: (code: 'TZ', name: 'Tanzania', currency: 'TZS'),
            token: widget.token,
            memberId: widget.memberId,
            displayName: widget.displayName,
            onSignedIn: widget.onSignedIn,
            initialCategory: widget.initialCategory,
            initialQuery: widget.initialQuery,
            previewMode: true,
          );
        }
        if (snapshot.hasError || snapshot.data!.isEmpty) {
          return Scaffold(
            appBar: connectPageBar(context, title: const Text('Assets')),
            body: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    snapshot.hasError
                        ? 'Could not load assets right now.'
                        : 'Assets are not available in this market yet.',
                  ),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    onPressed: () => setState(() => markets = fetchMarkets()),
                    icon: const Icon(Icons.refresh_rounded),
                    label: const Text('Try again'),
                  ),
                ],
              ),
            ),
          );
        }
        final available = snapshot.requireData;
        final market = available.firstWhere(
          (candidate) => candidate.code == 'TZ',
          orElse: () => available.first,
        );
        return AssetsPage.browse(
          market: market,
          token: widget.token,
          memberId: widget.memberId,
          displayName: widget.displayName,
          onSignedIn: widget.onSignedIn,
          initialCategory: widget.initialCategory,
          initialQuery: widget.initialQuery,
          previewMode: widget.previewMode,
        );
      },
    );
  }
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
  final savedListingIds = <int>{};
  final savingListingIds = <int>{};
  final sampleFavorites = <String>{};
  bool showAllListings = false, loadingAllListings = false;
  int? next;
  int revision = 0;
  bool busy = true;
  bool get mine => widget.market == null;

  @override
  void initState() {
    super.initState();
    if (widget.market?.code == 'TZ') {
      selectedArea = 'Dar es Salaam';
      area.text = selectedArea;
    }
    if (widget.previewMode) {
      busy = false;
    } else {
      load();
    }
  }

  @override
  void dispose() {
    search.dispose();
    searchFocus.dispose();
    area.dispose();
    super.dispose();
  }

  Future<void> load({bool more = false}) async {
    if (widget.previewMode) {
      setState(() {
        busy = false;
        error = null;
        if (!more) {
          rows = [];
          next = null;
          showAllListings = false;
        }
      });
      return;
    }
    final request = ++revision;
    final cursor = more ? next : null;
    setState(() {
      busy = true;
      error = null;
      if (!more) {
        rows = [];
        savedListingIds.clear();
        next = null;
        showAllListings = false;
      }
    });
    try {
      final page = await fetchListings(
        token: mine ? widget.token : null,
        before: cursor,
        filters: {
          if (!mine) 'market': widget.market!.code,
          if (category != null &&
              (categories.containsKey(category) || category == 'REAL_ESTATE'))
            'category': category!,
          if (term != null) 'terms': term!,
          if (query.isNotEmpty) 'q': query,
          if (selectedArea.isNotEmpty) 'area': selectedArea,
        },
      );
      if (!mounted || request != revision) return;
      final token = signedIn?.token ?? widget.token;
      var savedIds = <int>{};
      if (token != null && page.items.isNotEmpty) {
        try {
          savedIds = await fetchSavedAssetIds(
            token,
            page.items.map((listing) => listing.id).toList(),
          );
        } catch (_) {
          // Browsing remains available if saved-list status cannot be loaded.
        }
      }
      if (!mounted || request != revision) return;
      setState(() {
        rows = [...rows, ...page.items];
        savedListingIds.addAll(savedIds);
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

  Future<void> chooseAssetLocation() async {
    final controller = TextEditingController(text: selectedArea);
    final picked = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Choose a location'),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLength: 120,
          textInputAction: TextInputAction.done,
          onSubmitted: (value) => Navigator.pop(dialogContext, value.trim()),
          decoration: const InputDecoration(
            labelText: 'City or area',
            hintText: 'Enter a city or neighbourhood',
            prefixIcon: Icon(Icons.location_on_outlined),
            counterText: '',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, ''),
            child: const Text('Clear location'),
          ),
          FilledButton(
            onPressed: () =>
                Navigator.pop(dialogContext, controller.text.trim()),
            child: const Text('Apply'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (!mounted || picked == null) return;
    area.text = picked;
    selectedArea = picked;
    await load();
  }

  Future<void> toggleSavedListing(Listing listing) async {
    if (savingListingIds.contains(listing.id)) return;
    final token = await ensureSignedIn();
    if (!mounted || token == null) return;
    final save = !savedListingIds.contains(listing.id);
    setState(() => savingListingIds.add(listing.id));
    try {
      await setSavedAsset(token, listing.id, saved: save);
      if (!mounted) return;
      setState(() {
        if (save) {
          savedListingIds.add(listing.id);
        } else {
          savedListingIds.remove(listing.id);
        }
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            save ? 'Asset saved.' : 'Asset removed from saved assets.',
          ),
        ),
      );
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(assetMessage(error))));
      }
    } finally {
      if (mounted) setState(() => savingListingIds.remove(listing.id));
    }
  }

  Future<void> contactListingOwner(Listing listing) async {
    var token = signedIn?.token ?? widget.token;
    if (token == null) {
      final session = await AccountPage.open(
        context,
        listingTitle: listing.title,
      );
      if (!mounted || session == null) return;
      setState(() => signedIn = session);
      widget.onSignedIn?.call(session);
      token = session.token;
    }

    final ownerId = listing.ownerId;
    if (ownerId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Owner contact is unavailable.')),
      );
      return;
    }
    if ((signedIn?.memberId ?? widget.memberId) == ownerId) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('This is your listing.')));
      return;
    }
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        settings: const RouteSettings(arguments: HomeArea.messages),
        builder: (_) => ListingInquiryPage(
          token: token!,
          listingId: listing.id,
          title: listing.title,
          ownerId: ownerId,
          ownerName: listing.owner,
        ),
      ),
    );
  }

  void toggleSampleFavorite(_AssetExample sample) {
    setState(() {
      if (!sampleFavorites.add(sample.title)) {
        sampleFavorites.remove(sample.title);
      }
    });
  }

  void showSampleContact(_AssetExample sample) {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Contact owner'),
        content: Text(
          'This ${sample.title} card is preview content. Contact details will appear here when a real owner publishes the listing.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  void showSampleOwner(String name, int count, String image) {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Asset owner preview'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircleAvatar(radius: 42, backgroundImage: AssetImage(image)),
            const SizedBox(height: 12),
            Text(
              name,
              style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 4),
            Text('$count sample assets'),
            const SizedBox(height: 8),
            const Text('Profile preview based on the supplied design example.'),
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
  }

  void showAllSampleOwners() {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Top Asset Owners'),
        content: SizedBox(
          width: 420,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final owner in _assetOwnerExamples)
                ListTile(
                  leading: CircleAvatar(backgroundImage: AssetImage(owner.$3)),
                  title: Text(owner.$1),
                  subtitle: Text('${owner.$2} sample assets'),
                  onTap: () {
                    Navigator.pop(context);
                    showSampleOwner(owner.$1, owner.$2, owner.$3);
                  },
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  Future<void> viewAllListings() async {
    if (loadingAllListings) return;
    setState(() {
      showAllListings = true;
      loadingAllListings = true;
    });
    try {
      while (mounted && next != null) {
        await load(more: true);
        if (error != null) break;
      }
    } finally {
      if (mounted) setState(() => loadingAllListings = false);
    }
  }

  Future<String?> ensureSignedIn() async {
    final existing = signedIn?.token ?? widget.token;
    if (existing != null) return existing;
    final session = await AccountPage.open(context);
    if (!mounted || session == null) return null;
    setState(() => signedIn = session);
    widget.onSignedIn?.call(session);
    await load();
    if (!mounted) return null;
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
    const assetCardHeight = 380.0;
    final showPreviewContent = widget.previewMode || kDebugMode;
    bool categorySelected(String code) => code == 'REAL_ESTATE'
        ? const {'HOME', 'ROOM', 'LAND'}.contains(category)
        : category == code;

    Widget categoryTile(String label, IconData icon, String code) => Material(
      color: categorySelected(code)
          ? const Color(0xff075cf0)
          : const Color(0xffe7efff),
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
            border: Border.all(color: const Color(0xffc7d9fb)),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                color: categorySelected(code)
                    ? Colors.white
                    : const Color(0xff0965ff),
                size: 46,
              ),
              const SizedBox(height: 10),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style:
                    const TextStyle(
                      color: Color(0xff08194e),
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ).copyWith(
                      color: categorySelected(code)
                          ? Colors.white
                          : const Color(0xff08194e),
                    ),
              ),
            ],
          ),
        ),
      ),
    );

    Widget categoriesPanel() => Card(
      margin: EdgeInsets.zero,
      elevation: 2,
      shadowColor: const Color(0x1c174b91),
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
                      fontSize: 23,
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
            LayoutBuilder(
              builder: (context, constraints) {
                final tileWidth = ((constraints.maxWidth - 50) / 6).clamp(
                  132.0,
                  220.0,
                );
                return SizedBox(
                  height: 116,
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        for (final (index, item) in [
                          ('Real Estate', Icons.home_rounded, 'REAL_ESTATE'),
                          (
                            'Vehicles',
                            Icons.directions_car_filled_rounded,
                            'CAR',
                          ),
                          (
                            'Electronics',
                            Icons.laptop_chromebook_rounded,
                            'ELECTRONICS',
                          ),
                          ('Furniture', Icons.weekend_rounded, 'FURNITURE'),
                          ('Equipment', Icons.build_rounded, 'EQUIPMENT'),
                          ('Others', Icons.more_horiz_rounded, 'OTHER'),
                        ].indexed) ...[
                          if (index > 0) const SizedBox(width: 10),
                          SizedBox(
                            width: tileWidth,
                            child: categoryTile(item.$1, item.$2, item.$3),
                          ),
                        ],
                      ],
                    ),
                  ),
                );
              },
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
      color: const Color(0xffe8f0ff),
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
                        fontSize: 14,
                      ),
                    ),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        color: Color(0xff2d4b75),
                        fontSize: 13,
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
      elevation: 2,
      shadowColor: const Color(0x1c174b91),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Row(
              children: [
                Icon(Icons.bolt_rounded, color: Color(0xff0965ff), size: 27),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Quick Actions',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: Color(0xff08194e),
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                    ),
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

    Widget sampleAsset(_AssetExample sample) => _SampleAssetCard(
      sample: sample,
      favorite: sampleFavorites.contains(sample.title),
      onFavorite: () => toggleSampleFavorite(sample),
      onContact: () => showSampleContact(sample),
    );

    Widget liveAsset(Listing listing) => _DesktopAssetCard(
      listing: listing,
      favorite: savedListingIds.contains(listing.id),
      saving: savingListingIds.contains(listing.id),
      onSave: () => toggleSavedListing(listing),
      onContact: () => contactListingOwner(listing),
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

    Widget emptyAssets() => Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 30),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xffe6edf8)),
      ),
      child: Column(
        children: [
          const Icon(
            Icons.search_off_rounded,
            size: 38,
            color: Color(0xff7c91b1),
          ),
          const SizedBox(height: 9),
          const Text(
            'No assets match these filters',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Color(0xff102859),
              fontSize: 16,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'Try another category, keyword or location.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Color(0xff3c567b), fontSize: 13),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: () {
              category = null;
              term = null;
              search.clear();
              area.clear();
              applyFilters();
            },
            icon: const Icon(Icons.filter_alt_off_rounded, size: 18),
            label: const Text('Clear filters'),
          ),
        ],
      ),
    );

    Widget featuredCards(double width) {
      final liveRows = rows;
      if (liveRows.isNotEmpty) {
        return GridView.count(
          crossAxisCount: 4,
          crossAxisSpacing: 12,
          mainAxisSpacing: 12,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          childAspectRatio: ((width - 36) / 4) / assetCardHeight,
          children: [
            for (final item in liveRows.take(
              showAllListings ? liveRows.length : 4,
            ))
              liveAsset(item),
          ],
        );
      }
      if (showPreviewContent && market.code == 'TZ') {
        final examples = _assetExamples.where((sample) {
          final isRealEstate = const {
            'HOME',
            'ROOM',
            'LAND',
          }.contains(sample.category);
          if (category == 'REAL_ESTATE' && !isRealEstate) return false;
          if (category != null &&
              category != 'REAL_ESTATE' &&
              sample.category != category) {
            return false;
          }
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
        if (examples.isEmpty) return emptyAssets();
        return GridView.count(
          crossAxisCount: 4,
          crossAxisSpacing: 12,
          mainAxisSpacing: 12,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          childAspectRatio: ((width - 36) / 4) / assetCardHeight,
          children: [for (final sample in examples) sampleAsset(sample)],
        );
      }
      if (busy) return const LinearProgressIndicator();
      if (error != null) return Text(error!);
      return emptyAssets();
    }

    Widget ownerCard(String name, int count, String image) => Card(
      margin: EdgeInsets.zero,
      color: const Color(0xfff0f5ff),
      elevation: 1,
      shadowColor: const Color(0x17174b91),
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
                              fontSize: 17,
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
                        fontSize: 15,
                      ),
                    ),
                    const SizedBox(height: 6),
                    SizedBox(
                      width: double.infinity,
                      height: 35,
                      child: FilledButton(
                        onPressed: () => showSampleOwner(name, count, image),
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
      color: const Color(0xfff0f4fb),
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
                                    fontSize: 23,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                              if (!showAllListings ||
                                  next != null ||
                                  error != null)
                                TextButton.icon(
                                  onPressed: () {
                                    if (error != null && next == null) {
                                      load();
                                    } else {
                                      viewAllListings();
                                    }
                                  },
                                  label: Text(
                                    loadingAllListings
                                        ? 'Loading…'
                                        : error != null
                                        ? 'Try Again'
                                        : showAllListings
                                        ? 'Load More'
                                        : 'View All',
                                  ),
                                  iconAlignment: IconAlignment.end,
                                  icon: const Icon(
                                    Icons.arrow_forward_rounded,
                                    size: 19,
                                  ),
                                ),
                            ],
                          ),
                          if (error != null)
                            Padding(
                              padding: const EdgeInsets.only(top: 4, bottom: 6),
                              child: Row(
                                children: [
                                  const Icon(
                                    Icons.cloud_off_outlined,
                                    size: 17,
                                    color: Color(0xff64748b),
                                  ),
                                  const SizedBox(width: 6),
                                  const Expanded(
                                    child: Text(
                                      'Live listings could not be refreshed.',
                                      style: TextStyle(
                                        color: Color(0xff3c567b),
                                        fontSize: 13,
                                      ),
                                    ),
                                  ),
                                  TextButton(
                                    onPressed: load,
                                    child: const Text('Retry'),
                                  ),
                                ],
                              ),
                            ),
                          const SizedBox(height: 4),
                          SizedBox(
                            height: showAllListings ? null : assetCardHeight,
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
                if (showPreviewContent && market.code == 'TZ') ...[
                  const SizedBox(height: 18),
                  Card(
                    margin: EdgeInsets.zero,
                    elevation: 2,
                    shadowColor: const Color(0x1c174b91),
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
                                    fontSize: 23,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                              TextButton.icon(
                                onPressed: showAllSampleOwners,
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
                          LayoutBuilder(
                            builder: (context, constraints) {
                              final columns = constraints.maxWidth >= 1080
                                  ? 4
                                  : constraints.maxWidth >= 640
                                  ? 2
                                  : 1;
                              final cardWidth =
                                  (constraints.maxWidth - (columns - 1) * 10) /
                                  columns;
                              return Wrap(
                                spacing: 10,
                                runSpacing: 10,
                                children: [
                                  for (final owner in _assetOwnerExamples)
                                    SizedBox(
                                      width: cardWidth,
                                      child: ownerCard(
                                        owner.$1,
                                        owner.$2,
                                        owner.$3,
                                      ),
                                    ),
                                ],
                              );
                            },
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
      final token = signedIn?.token ?? widget.token;
      final displayName = signedIn?.name ?? widget.displayName;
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
            onPressed: chooseAssetLocation,
            icon: const Icon(
              Icons.location_on_rounded,
              size: 24,
              color: Color(0xff0965ff),
            ),
            label: Row(
              children: [
                Text(
                  selectedArea.isNotEmpty
                      ? selectedArea
                      : market.code == 'TZ'
                      ? 'Tanzania'
                      : market.name,
                ),
                const Icon(Icons.keyboard_arrow_down_rounded),
              ],
            ),
            style: TextButton.styleFrom(
              foregroundColor: const Color(0xff0a174f),
            ),
          ),
          const SizedBox(width: 12),
          if (token == null)
            IconButton(
              tooltip: 'Sign in to view notifications',
              onPressed: ensureSignedIn,
              color: const Color(0xff0965ff),
              icon: const Icon(Icons.notifications_none_rounded, size: 28),
            )
          else
            IconTheme(
              data: IconThemeData(color: Color(0xff0965ff), size: 28),
              child: HomeInboxEntry.notifications(token: token),
            ),
          if (displayName == null)
            Padding(
              padding: const EdgeInsets.only(left: 8, right: 18),
              child: TextButton.icon(
                onPressed: ensureSignedIn,
                icon: const Icon(Icons.account_circle_outlined),
                label: const Text('Sign in'),
              ),
            )
          else
            Padding(
              padding: const EdgeInsets.only(left: 8, right: 18),
              child: PopupMenuButton<String>(
                tooltip: 'Account options',
                onSelected: (value) {
                  if (value == 'listings') openMyListings();
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'listings', child: Text('My listings')),
                ],
                child: Row(
                  children: [
                    const CircleAvatar(
                      radius: 22,
                      backgroundImage: AssetImage(
                        'assets/messages/profile.png',
                      ),
                    ),
                    const SizedBox(width: 8),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 160),
                      child: Text(
                        displayName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Color(0xff0a174f),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const Icon(Icons.keyboard_arrow_down_rounded),
                  ],
                ),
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
    required this.favorite,
    required this.saving,
    required this.onSave,
    required this.onContact,
    required this.onOpen,
  });

  final Listing listing;
  final bool favorite, saving;
  final VoidCallback onSave, onContact;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final categoryLabel =
        listing.category == 'HOME' ||
            listing.category == 'ROOM' ||
            listing.category == 'LAND'
        ? browseCategories['REAL_ESTATE']!
        : categories[listing.category] ?? 'Asset';
    final termLabel = terms[listing.term] ?? listing.term;
    return Card(
      margin: EdgeInsets.zero,
      elevation: 5,
      shadowColor: const Color(0x301047a3),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: Color(0xffdce8fa)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AspectRatio(
            aspectRatio: 1.95,
            child: Stack(
              fit: StackFit.expand,
              children: [
                listing.coverId != null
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
                Positioned(
                  top: 8,
                  right: 8,
                  child: CircleAvatar(
                    radius: 18,
                    backgroundColor: Colors.white,
                    child: IconButton(
                      tooltip: favorite
                          ? 'Remove from saved assets'
                          : 'Save asset',
                      padding: EdgeInsets.zero,
                      onPressed: saving ? null : onSave,
                      icon: saving
                          ? const SizedBox.square(
                              dimension: 17,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : Icon(
                              favorite
                                  ? Icons.favorite
                                  : Icons.favorite_border_rounded,
                              color: const Color(0xff0965ff),
                              size: 21,
                            ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(15, 14, 15, 15),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  listing.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: const Color(0xff102859),
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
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
                        listing.area,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: const Color(0xff3c567b),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 7),
                Text(
                  listing.formattedPrice,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleLarge?.copyWith(
                    color: const Color(0xff075ce5),
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 4),
                if (listing.description.isNotEmpty)
                  Text(
                    listing.description,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: const Color(0xff3c567b),
                    ),
                  ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    Icon(
                      _icons[listing.category] ?? Icons.sell_outlined,
                      size: 16,
                      color: const Color(0xff3c567b),
                    ),
                    const SizedBox(width: 5),
                    Expanded(
                      child: Text(
                        '$categoryLabel · $termLabel',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: const Color(0xff3c567b),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: onOpen,
                        icon: const Icon(Icons.visibility_outlined, size: 18),
                        label: const Text('View details'),
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(0, 40),
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton(
                      tooltip: 'Contact owner',
                      onPressed: onContact,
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
        ],
      ),
    );
  }
}

class _SampleAssetCard extends StatelessWidget {
  const _SampleAssetCard({
    required this.sample,
    required this.favorite,
    required this.onFavorite,
    required this.onContact,
  });
  final _AssetExample sample;
  final bool favorite;
  final VoidCallback onFavorite, onContact;

  Future<void> showDetails(BuildContext context) => showDialog<void>(
    context: context,
    builder: (dialogContext) => _SampleAssetDetailsDialog(
      sample: sample,
      onContact: () {
        Navigator.of(dialogContext).pop();
        onContact();
      },
    ),
  );

  @override
  Widget build(BuildContext context) => Card(
    margin: EdgeInsets.zero,
    elevation: 5,
    shadowColor: const Color(0x301047a3),
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(18),
      side: const BorderSide(color: Color(0xffdce8fa)),
    ),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: () => showDetails(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AspectRatio(
            aspectRatio: 1.95,
            child: Stack(
              fit: StackFit.expand,
              children: [
                Image.asset(
                  sample.image,
                  fit: BoxFit.cover,
                  filterQuality: FilterQuality.high,
                ),
                Positioned(
                  top: 8,
                  right: 8,
                  child: CircleAvatar(
                    radius: 18,
                    backgroundColor: Colors.white,
                    child: IconButton(
                      tooltip: favorite
                          ? 'Remove from favorites'
                          : 'Save asset example',
                      padding: EdgeInsets.zero,
                      onPressed: onFavorite,
                      icon: Icon(
                        favorite
                            ? Icons.favorite
                            : Icons.favorite_border_rounded,
                        color: const Color(0xff0965ff),
                        size: 21,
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
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Color(0xff102859),
                    fontSize: 17,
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
                          color: Color(0xff3c567b),
                          fontSize: 14,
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
                    fontSize: 20,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  sample.details,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Color(0xff3c567b),
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: () => showDetails(context),
                        icon: const Icon(Icons.visibility_outlined, size: 17),
                        label: const Text('View Details'),
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(0, 40),
                          backgroundColor: const Color(0xff0965ff),
                          textStyle: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                          ),
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton(
                      tooltip: 'Contact owner',
                      onPressed: onContact,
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
        ],
      ),
    ),
  );
}

class _SampleAssetDetailsDialog extends StatelessWidget {
  const _SampleAssetDetailsDialog({
    required this.sample,
    required this.onContact,
  });

  final _AssetExample sample;
  final VoidCallback onContact;

  void openPhoto(BuildContext context) => showDialog<void>(
    context: context,
    builder: (context) => Dialog.fullscreen(
      child: Scaffold(
        backgroundColor: const Color(0xff07152f),
        appBar: AppBar(
          backgroundColor: const Color(0xff07152f),
          foregroundColor: Colors.white,
          leading: const CloseButton(),
          title: Text(
            sample.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        body: SafeArea(
          child: SizedBox.expand(
            child: InteractiveViewer(
              minScale: 0.8,
              maxScale: 4,
              child: Image.asset(
                sample.image,
                fit: BoxFit.contain,
                filterQuality: FilterQuality.high,
                semanticLabel: sample.title,
              ),
            ),
          ),
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => Dialog(
    insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
    clipBehavior: Clip.antiAlias,
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 1020, maxHeight: 820),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final wide = constraints.maxWidth >= 720;
          final photo = _DepthPhotoFrame(
            child: AspectRatio(
              aspectRatio: wide ? 1.48 : 1.72,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Image.asset(
                    sample.image,
                    fit: BoxFit.cover,
                    filterQuality: FilterQuality.high,
                    semanticLabel: sample.title,
                  ),
                  Positioned.fill(
                    child: IgnorePointer(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [
                              Colors.white.withValues(alpha: 0.18),
                              Colors.transparent,
                              const Color(0xff061a44).withValues(alpha: 0.12),
                            ],
                            stops: const [0, 0.36, 1],
                          ),
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    right: 12,
                    bottom: 12,
                    child: IconButton.filled(
                      tooltip: 'Expand photo',
                      onPressed: () => openPhoto(context),
                      style: IconButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: const Color(0xff075ce5),
                      ),
                      icon: const Icon(Icons.fullscreen_rounded),
                    ),
                  ),
                ],
              ),
            ),
          );
          final info = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              DecoratedBox(
                decoration: BoxDecoration(
                  color: const Color(0xffeaf2ff),
                  borderRadius: BorderRadius.circular(30),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 7,
                  ),
                  child: Text(
                    categories[sample.category] ?? 'Asset',
                    style: const TextStyle(
                      color: Color(0xff075ce5),
                      fontWeight: FontWeight.w800,
                      fontSize: 13,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                sample.title,
                style: const TextStyle(
                  color: Color(0xff0a174f),
                  fontSize: 26,
                  height: 1.15,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 10),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.location_on_rounded,
                    color: Color(0xff0965ff),
                    size: 20,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      sample.area,
                      style: const TextStyle(
                        color: Color(0xff385477),
                        fontSize: 15,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color(0xffeef4ff),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xffd8e6ff)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'PRICE',
                      style: TextStyle(
                        color: Color(0xff526b8d),
                        fontSize: 11,
                        letterSpacing: 1.1,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      sample.price,
                      style: const TextStyle(
                        color: Color(0xff075ce5),
                        fontWeight: FontWeight.w900,
                        fontSize: 25,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              const Text(
                'Key details',
                style: TextStyle(
                  color: Color(0xff0a174f),
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 9,
                runSpacing: 9,
                children: [
                  _SampleDetailChip(
                    icon: sample.specIcon,
                    label: sample.details,
                  ),
                  if (sample.extraIcon != null && sample.extraDetails != null)
                    _SampleDetailChip(
                      icon: sample.extraIcon!,
                      label: sample.extraDetails!,
                    ),
                ],
              ),
              const SizedBox(height: 18),
              const Text(
                'About this asset',
                style: TextStyle(
                  color: Color(0xff0a174f),
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 7),
              Text(
                sample.description,
                style: const TextStyle(
                  color: Color(0xff385477),
                  fontSize: 14,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 18),
              const Divider(height: 26),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.of(context).pop(),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 48),
                        foregroundColor: const Color(0xff174276),
                        side: const BorderSide(color: Color(0xffcfddf2)),
                      ),
                      child: const Text('Close'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 2,
                    child: FilledButton.icon(
                      onPressed: onContact,
                      icon: const Icon(Icons.chat_bubble_outline_rounded),
                      label: const Text('Contact owner'),
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(0, 48),
                        backgroundColor: const Color(0xff0965ff),
                        textStyle: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          );
          return SingleChildScrollView(
            padding: const EdgeInsets.all(22),
            child: wide
                ? Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(flex: 5, child: photo),
                      const SizedBox(width: 24),
                      Expanded(
                        flex: 6,
                        child: SizedBox(height: 570, child: info),
                      ),
                    ],
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [photo, const SizedBox(height: 22), info],
                  ),
          );
        },
      ),
    ),
  );
}

class _DepthPhotoFrame extends StatefulWidget {
  const _DepthPhotoFrame({required this.child});

  final Widget child;

  @override
  State<_DepthPhotoFrame> createState() => _DepthPhotoFrameState();
}

class _DepthPhotoFrameState extends State<_DepthPhotoFrame> {
  bool hovered = false;

  @override
  Widget build(BuildContext context) {
    final transform = Matrix4.identity()
      ..setEntry(3, 2, 0.0015)
      ..rotateX(hovered ? 0.018 : 0)
      ..rotateY(hovered ? -0.035 : 0);
    return MouseRegion(
      onEnter: (_) => setState(() => hovered = true),
      onExit: (_) => setState(() => hovered = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOutCubic,
        transform: transform,
        transformAlignment: Alignment.center,
        padding: const EdgeInsets.all(5),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(23),
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Colors.white, Color(0xffb8d3ff), Color(0xfff8fbff)],
          ),
          boxShadow: [
            BoxShadow(
              color: const Color(
                0xff075ce5,
              ).withValues(alpha: hovered ? 0.24 : 0.15),
              blurRadius: hovered ? 34 : 24,
              spreadRadius: hovered ? 3 : 1,
              offset: Offset(0, hovered ? 18 : 12),
            ),
            const BoxShadow(
              color: Color(0x26071a44),
              blurRadius: 12,
              offset: Offset(0, 5),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(18),
          child: widget.child,
        ),
      ),
    );
  }
}

class _SampleDetailChip extends StatelessWidget {
  const _SampleDetailChip({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
    decoration: BoxDecoration(
      color: const Color(0xfff5f8fd),
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: const Color(0xffdce6f4)),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, color: const Color(0xff075ce5), size: 19),
        const SizedBox(width: 7),
        Text(
          label,
          style: const TextStyle(
            color: Color(0xff17365f),
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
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
    final price = Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: const Color(0xffeef4ff),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xffd8e6ff)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'PRICE',
            style: theme.textTheme.labelSmall?.copyWith(
              color: const Color(0xff526b8d),
              letterSpacing: 1.1,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            item.formattedPrice,
            style: theme.textTheme.headlineSmall?.copyWith(
              color: const Color(0xff075ce5),
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            terms[item.term] ?? item.term,
            style: theme.textTheme.bodyMedium,
          ),
        ],
      ),
    );
    final memberId = signedIn?.memberId ?? widget.memberId;
    final guest = signedIn == null && widget.token == null;
    final seller = <Widget>[
      ListTile(
        contentPadding: EdgeInsets.zero,
        leading: CircleAvatar(
          backgroundColor: const Color(0xffeaf2ff),
          foregroundColor: colors.primary,
          child: const Icon(Icons.person_outline),
        ),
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
        Text(
          'About this asset',
          style: theme.textTheme.titleLarge?.copyWith(
            color: const Color(0xff0a174f),
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          item.description,
          style: theme.textTheme.bodyLarge?.copyWith(
            color: const Color(0xff385477),
            height: 1.6,
          ),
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
                        const SizedBox(height: 22),
                        ...description,
                      ],
                    ),
                  ),
                  const SizedBox(width: 28),
                  Expanded(
                    flex: 2,
                    child: Card(
                      margin: EdgeInsets.zero,
                      elevation: 2,
                      shadowColor: const Color(0x1c174b91),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(20),
                        side: const BorderSide(color: Color(0xffe0eaf8)),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            heading,
                            const SizedBox(height: 22),
                            price,
                            const Divider(height: 34),
                            ...seller,
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              )
            else ...[
              if (photo != null) ...[photo, const SizedBox(height: 20)],
              heading,
              const SizedBox(height: 18),
              price,
              const SizedBox(height: 24),
              ...description,
              const Divider(height: 36),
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
  Widget build(BuildContext context) => _DepthPhotoFrame(
    child: AspectRatio(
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
                          child: ListingCover(
                            listing: item,
                            fit: BoxFit.contain,
                          ),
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
    ),
  );
}
