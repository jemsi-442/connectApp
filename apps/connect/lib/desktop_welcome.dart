part of 'desktop_layout.dart';

const _navy = Color(0xff07164b);
const _actionBlue = Color(0xff0054df);
const _homeFamily = 'Roboto Home';
const _homeHeading = TextStyle(
  fontFamily: _homeFamily,
  fontWeight: FontWeight.w900,
  color: _navy,
);
const _homeControl = TextStyle(
  fontFamily: _homeFamily,
  fontWeight: FontWeight.w700,
  fontSize: 17,
);
const _homeCopy = TextStyle(
  fontFamily: _homeFamily,
  color: Color(0xff192e50),
  fontWeight: FontWeight.w500,
  fontSize: 20,
  height: 1.42,
);
const _paleBlue = Color(0xffedf3ff);

enum _Offering {
  web(
    'Web Development',
    'Find help building a website or web application.',
    'web',
  ),
  mobile(
    'Mobile Apps',
    'Discuss an app for phones or tablets with a developer.',
    'mobile',
  ),
  systems(
    'Business Systems',
    'Find help with customer records, inventory and business software.',
    'systems',
  ),
  food(
    'Food Delivery',
    'Choose a restaurant, browse its menu and place an order.',
    'food',
  ),
  market(
    'Online Marketplace',
    'Browse homes, rooms, cars and land in your market.',
    'market',
  ),
  support(
    'IT Support',
    'Get help with your devices, network or software.',
    'support',
  );

  const _Offering(this.title, this.description, this.art);
  final String title, description, art;
  String get image => 'assets/homepage/$art.webp';
}

Future<void> _findDigitalService(
  BuildContext context,
  _Offering offering,
  ValueChanged<String> onService,
) async {
  final proceed = await showDialog<bool>(
    context: context,
    builder: (dialog) => connectAlertDialog(
      icon: Image.asset(offering.image, width: 60, height: 60),
      title: Text(offering.title),
      content: Text(
        'Search the technician directory in your area and ask a provider about ${offering.title.toLowerCase()}.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialog),
          child: const Text('Close'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(dialog, true),
          child: const Text('Find a technician'),
        ),
      ],
    ),
  );
  if (context.mounted && proceed == true) onService('TECHNICIAN');
}

class DesktopWelcome extends StatefulWidget {
  const DesktopWelcome({
    super.key,
    required this.onAccount,
    required this.onBrowse,
    required this.onFood,
    required this.onServices,
    required this.onMessages,
    required this.onOrders,
  });
  final ValueChanged<bool> onAccount;
  final void Function(String? category, String query) onBrowse;
  final ValueChanged<String> onServices;
  final VoidCallback onFood, onMessages, onOrders;
  @override
  State<DesktopWelcome> createState() => _DesktopWelcomeState();
}

class _DesktopWelcomeState extends State<DesktopWelcome> {
  final services = GlobalKey();
  final professionals = GlobalKey();
  final about = GlobalKey();
  final home = GlobalKey();

  void goTo(GlobalKey target) {
    final position = target.currentContext;
    if (position != null) {
      Scrollable.ensureVisible(
        position,
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
      );
    }
  }

  Future<void> openOffering(_Offering offering) async {
    if (offering == _Offering.food) return widget.onFood();
    if (offering == _Offering.market) return widget.onBrowse(null, '');
    await _findDigitalService(context, offering, widget.onServices);
  }

  Future<void> tour() async {
    final stop = await showDialog<_TourStop>(
      context: context,
      builder: (_) => const _MarketplaceTour(),
    );
    if (!mounted || stop == null) return;
    switch (stop) {
      case _TourStop.marketplace:
        widget.onBrowse(null, '');
      case _TourStop.food:
        widget.onFood();
      case _TourStop.services:
        widget.onServices('');
    }
  }

  Widget serviceMenu() => PopupMenuButton<VoidCallback>(
    tooltip: 'Browse services',
    onSelected: (open) => open(),
    itemBuilder: (_) => [
      PopupMenuItem(
        value: () => goTo(professionals),
        child: const Row(
          children: [
            SizedBox(
              width: 30,
              child: Icon(Icons.handyman_outlined, color: _actionBlue),
            ),
            SizedBox(width: 12),
            Expanded(child: Text('Local professionals')),
          ],
        ),
      ),
      const PopupMenuDivider(),
      for (final item in _Offering.values)
        PopupMenuItem(
          value: () => openOffering(item),
          child: Row(
            children: [
              Image.asset(
                item.image,
                width: 30,
                height: 30,
                excludeFromSemantics: true,
              ),
              const SizedBox(width: 12),
              Expanded(child: Text(item.title)),
            ],
          ),
        ),
    ],
    child: const _NavMenuLabel('Services'),
  );

  Future<void> contact() async {
    final open = await showDialog<bool>(
      context: context,
      builder: (dialog) => connectAlertDialog(
        title: const Text('Contact a seller or provider'),
        content: const Text(
          'Open a listing to message its seller, or continue a conversation about an order or service in your inbox.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: const Text('Browse listings'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: const Text('Open messages'),
          ),
        ],
      ),
    );
    if (!mounted || open == null) return;
    if (open) {
      widget.onMessages();
    } else {
      widget.onBrowse(null, '');
    }
  }

  Widget marketMenu() => PopupMenuButton<String>(
    tooltip: 'Marketplace categories',
    onSelected: (value) => widget.onBrowse(value == 'all' ? null : value, ''),
    itemBuilder: (_) => [
      const PopupMenuItem(value: 'all', child: Text('All listings')),
      for (final entry in categories.entries)
        PopupMenuItem(value: entry.key, child: Text(entry.value)),
    ],
    child: const _NavMenuLabel('Marketplace'),
  );

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final wide = width >= 1180;
    final pad = width * .035;
    final sectionInset = ((width - 1360) / 2).clamp(pad, width / 2);
    final scaling = (width / 1600).clamp(.84, 1.13);
    final features = [
      (
        Icons.people_alt_rounded,
        'Find a pro',
        '${serviceCategories.length} service categories',
        () => goTo(professionals),
      ),
      (
        Icons.storefront_rounded,
        'Marketplace',
        '${categories.length} asset categories',
        () => widget.onBrowse(null, ''),
      ),
      (
        Icons.receipt_long_rounded,
        'Food orders',
        'Track a delivery',
        widget.onOrders,
      ),
      (Icons.forum_rounded, 'Inbox', 'Read and reply', widget.onMessages),
    ];
    final navStyle = TextButton.styleFrom(
      foregroundColor: _navy,
      textStyle: _homeControl,
    );
    final navigation = Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 2,
      children: [
        if (wide)
          FilledButton.icon(
            onPressed: () => goTo(home),
            style: FilledButton.styleFrom(
              textStyle: _homeControl,
              backgroundColor: _actionBlue,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            icon: const Icon(Icons.home_rounded, size: 18),
            label: const Text('Home'),
          ),
        serviceMenu(),
        marketMenu(),
        if (wide) ...[
          TextButton(
            onPressed: widget.onFood,
            style: navStyle,
            child: const Text('Food delivery'),
          ),
          TextButton(
            onPressed: () => goTo(about),
            style: navStyle,
            child: const Text('About'),
          ),
          TextButton(
            onPressed: contact,
            style: navStyle,
            child: const Text('Contact'),
          ),
        ] else
          PopupMenuButton<VoidCallback>(
            tooltip: 'More navigation',
            onSelected: (action) => action(),
            itemBuilder: (_) => [
              PopupMenuItem(
                value: widget.onFood,
                child: const Text('Food delivery'),
              ),
              PopupMenuItem(
                value: () => goTo(about),
                child: const Text('About'),
              ),
              PopupMenuItem(value: contact, child: const Text('Contact')),
            ],
            child: const _NavMenuLabel('More'),
          ),
      ],
    );
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: CustomScrollView(
          slivers: [
            PinnedHeaderSliver(
              child: Material(
                color: Colors.white,
                shape: const Border(
                  bottom: BorderSide(color: Color(0xffdce5f2)),
                ),
                child: Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: wide ? pad : 12,
                    vertical: 12,
                  ),
                  child: Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    runSpacing: 8,
                    spacing: 10,
                    children: [
                      Tooltip(
                        message: 'Return to homepage top',
                        child: InkWell(
                          onTap: () => goTo(home),
                          borderRadius: BorderRadius.circular(12),
                          child: const _HomeWordmark(),
                        ),
                      ),
                      navigation,
                      Wrap(
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 6,
                        children: [
                          SizedBox(
                            width: wide
                                ? (width * .19).clamp(220.0, 320.0)
                                : 184,
                            child: _ListingSearch(
                              (q) => widget.onBrowse(null, q),
                              textStyle: _homeControl.copyWith(
                                color: _navy,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                          IconButton(
                            onPressed: widget.onMessages,
                            tooltip: 'Messages',
                            icon: const Icon(
                              Icons.forum_outlined,
                              color: _navy,
                            ),
                          ),
                          FilledButton.icon(
                            onPressed: () => widget.onAccount(false),
                            icon: const Icon(Icons.person_outline, size: 18),
                            label: const Text('Sign in'),
                            style: FilledButton.styleFrom(
                              textStyle: _homeControl,
                              backgroundColor: _actionBlue,
                              foregroundColor: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
            SliverLayoutBuilder(
              builder: (context, viewport) {
                const previewHeight = 112.0;
                final heroHeight =
                    (viewport.viewportMainAxisExtent -
                            viewport.precedingScrollExtent -
                            previewHeight)
                        .clamp(0.0, viewport.viewportMainAxisExtent);
                return SliverToBoxAdapter(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Stack(
                        key: home,
                        children: [
                          Positioned.fill(
                            child: ColoredBox(
                              color: const Color(0xff061e52),
                              child: Align(
                                alignment: Alignment.centerRight,
                                child: FractionallySizedBox(
                                  widthFactor: .62,
                                  heightFactor: 1,
                                  child: Image.asset(
                                    width > 3.5 * heroHeight
                                        ? 'assets/homepage/waterfront-hero.webp'
                                        : 'assets/homepage/waterfront-tall.webp',
                                    fit: BoxFit.cover,
                                    alignment: wide
                                        ? const Alignment(.2, 0)
                                        : Alignment.centerRight,
                                    semanticLabel:
                                        'A professional using a laptop by the Dar es Salaam waterfront',
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const Positioned.fill(
                            child: IgnorePointer(
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    colors: [
                                      Color(0xff041a46),
                                      Color(0xff061e52),
                                      Color(0xf5092862),
                                      Color(0x00092862),
                                    ],
                                    stops: [0, .34, .43, .60],
                                  ),
                                ),
                              ),
                            ),
                          ),
                          ConstrainedBox(
                            constraints: BoxConstraints(minHeight: heroHeight),
                            child: Align(
                              alignment: Alignment.centerLeft,
                              child: Padding(
                                padding: EdgeInsets.fromLTRB(
                                  width * .05,
                                  20 * scaling,
                                  width * .04,
                                  68,
                                ),
                                child: SizedBox(
                                  width: width * .50,
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Welcome to',
                                        style: TextStyle(
                                          color: Colors.white,
                                          fontFamily: _homeFamily,
                                          fontSize: (width * .04).clamp(
                                            40.0,
                                            72.0,
                                          ),
                                          fontWeight: FontWeight.w900,
                                          height: 1.03,
                                        ),
                                      ),
                                      Text.rich(
                                        const TextSpan(
                                          children: [
                                            TextSpan(text: 'JAYTRIX '),
                                            TextSpan(
                                              text: 'Connect',
                                              style: TextStyle(
                                                color: Color(0xff23b9ff),
                                              ),
                                            ),
                                          ],
                                        ),
                                        style: TextStyle(
                                          color: Colors.white,
                                          fontFamily: _homeFamily,
                                          fontSize: (width * .055).clamp(
                                            49.0,
                                            104.0,
                                          ),
                                          height: 1.05,
                                          letterSpacing: -2.4,
                                          fontWeight: FontWeight.w900,
                                        ),
                                      ),
                                      const SizedBox(height: 8),
                                      ConstrainedBox(
                                        constraints: BoxConstraints(
                                          maxWidth: 700 * scaling,
                                        ),
                                        child: Text(
                                          'Your one-stop platform for services and business solutions.',
                                          style: TextStyle(
                                            color: Colors.white,
                                            fontWeight: FontWeight.w700,
                                            fontFamily: _homeFamily,
                                            fontSize: 31 * scaling,
                                            height: 1.15,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(height: 10),
                                      ConstrainedBox(
                                        constraints: BoxConstraints(
                                          maxWidth: 700 * scaling,
                                        ),
                                        child: Text(
                                          'Find professionals, browse listings and order food from local restaurants.',
                                          style: TextStyle(
                                            color: Colors.white,
                                            fontFamily: _homeFamily,
                                            fontWeight: FontWeight.w500,
                                            fontSize: 22 * scaling,
                                            height: 1.3,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(height: 14),
                                      Wrap(
                                        spacing: 12,
                                        runSpacing: 6,
                                        children: [
                                          FilledButton.icon(
                                            onPressed: () =>
                                                widget.onAccount(true),
                                            icon: const Icon(
                                              Icons.rocket_launch,
                                              size: 17,
                                            ),
                                            label: const Text('Get Started'),
                                            style: FilledButton.styleFrom(
                                              textStyle: _homeControl,
                                              minimumSize: const Size(158, 44),
                                              backgroundColor: _actionBlue,
                                              foregroundColor: Colors.white,
                                            ),
                                          ),
                                          OutlinedButton.icon(
                                            onPressed: tour,
                                            icon: const Icon(Icons.play_arrow),
                                            label: const Text('Take a Tour'),
                                            style: OutlinedButton.styleFrom(
                                              textStyle: _homeControl,
                                              foregroundColor: Colors.white,
                                              minimumSize: const Size(152, 44),
                                              side: const BorderSide(
                                                color: Colors.white,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                          Positioned(
                            left: width * .05,
                            bottom: 16,
                            child: TextButton.icon(
                              style: TextButton.styleFrom(
                                textStyle: _homeControl,
                                foregroundColor: Colors.white,
                              ),
                              onPressed: () => goTo(services),
                              icon: const Icon(
                                Icons.arrow_downward_rounded,
                                size: 18,
                              ),
                              label: const Text('Explore services'),
                            ),
                          ),
                        ],
                      ),
                      Padding(
                        padding: EdgeInsets.fromLTRB(
                          sectionInset,
                          16,
                          sectionInset,
                          0,
                        ),
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: _paleBlue,
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: IntrinsicHeight(
                            child: Row(
                              children: [
                                for (final (idx, feature)
                                    in features.indexed) ...[
                                  if (idx > 0)
                                    const VerticalDivider(
                                      width: 1,
                                      indent: 15,
                                      endIndent: 15,
                                      color: Color(0xffa2b8e9),
                                    ),
                                  Expanded(
                                    child: TextButton(
                                      onPressed: feature.$4,
                                      style: TextButton.styleFrom(
                                        padding: EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 16,
                                        ),
                                      ),
                                      child: Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        children: [
                                          DecoratedBox(
                                            decoration: BoxDecoration(
                                              color: Colors.white,
                                              borderRadius:
                                                  BorderRadius.circular(12),
                                            ),
                                            child: Padding(
                                              padding: const EdgeInsets.all(8),
                                              child: Icon(
                                                feature.$1,
                                                color: _actionBlue,
                                                size: wide ? 30 : 24,
                                              ),
                                            ),
                                          ),
                                          SizedBox(width: wide ? 12 : 8),
                                          Flexible(
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  feature.$2,
                                                  style: _homeHeading.copyWith(
                                                    fontSize: wide ? 25 : 20,
                                                  ),
                                                ),
                                                Text(
                                                  feature.$3,
                                                  style: const TextStyle(
                                                    fontFamily: _homeFamily,
                                                    fontWeight: FontWeight.w500,
                                                    color: _navy,
                                                    fontSize: 16,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                      ),
                      Padding(
                        key: services,
                        padding: EdgeInsets.fromLTRB(
                          sectionInset,
                          wide ? 80 : 52,
                          sectionInset,
                          wide ? 80 : 52,
                        ),
                        child: Column(
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const SizedBox(
                                  width: 72,
                                  child: Divider(color: _actionBlue),
                                ),
                                const SizedBox(width: 16),
                                Text(
                                  'Our Services',
                                  style: _homeHeading.copyWith(
                                    fontSize: wide ? 50 : 40,
                                  ),
                                ),
                                const SizedBox(width: 16),
                                const SizedBox(
                                  width: 72,
                                  child: Divider(color: _actionBlue),
                                ),
                              ],
                            ),
                            const SizedBox(height: 32),
                            LayoutBuilder(
                              builder: (context, box) {
                                final columns = box.maxWidth >= 1050 ? 3 : 2;
                                return Column(
                                  children: [
                                    for (
                                      var start = 0;
                                      start < _Offering.values.length;
                                      start += columns
                                    ) ...[
                                      if (start > 0) const SizedBox(height: 18),
                                      IntrinsicHeight(
                                        child: Row(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.stretch,
                                          children: [
                                            for (final (index, item)
                                                in _Offering.values
                                                    .skip(start)
                                                    .take(columns)
                                                    .indexed) ...[
                                              if (index > 0)
                                                const SizedBox(width: 18),
                                              Expanded(
                                                child: _OfferingCard(
                                                  item,
                                                  () => openOffering(item),
                                                ),
                                              ),
                                            ],
                                          ],
                                        ),
                                      ),
                                    ],
                                  ],
                                );
                              },
                            ),
                          ],
                        ),
                      ),
                      Padding(
                        key: professionals,
                        padding: EdgeInsets.fromLTRB(
                          sectionInset,
                          0,
                          sectionInset,
                          wide ? 72 : 48,
                        ),
                        child: _ProfessionalDirectory(
                          onSelect: widget.onServices,
                        ),
                      ),
                      _AboutSection(
                        key: about,
                        inset: sectionInset,
                        onJoin: () => widget.onAccount(true),
                      ),
                    ],
                  ),
                );
              },
            ),
            SliverToBoxAdapter(
              child: Material(
                color: const Color(0xff071a3b),
                child: Padding(
                  padding: EdgeInsets.fromLTRB(
                    sectionInset,
                    44,
                    sectionInset,
                    16,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        spacing: 48,
                        runSpacing: 24,
                        children: [
                          const _HomeWordmark(inverse: true),
                          _FooterLinks('Explore', [
                            ('Services', () => goTo(services)),
                            ('Marketplace', () => widget.onBrowse(null, '')),
                            ('Food delivery', widget.onFood),
                          ]),
                          _FooterLinks('Your account', [
                            ('Sign in', () => widget.onAccount(false)),
                            ('Messages', widget.onMessages),
                            ('My orders', widget.onOrders),
                          ]),
                          _FooterLinks('JAYTRIX Connect', [
                            ('About', () => goTo(about)),
                            ('Contact', contact),
                          ]),
                        ],
                      ),
                      const SizedBox(height: 28),
                      const Divider(height: 1, color: Color(0xff334564)),
                      const SizedBox(height: 12),
                      Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 20,
                        children: [
                          const Text(
                            '© JAYTRIX Connect',
                            style: TextStyle(
                              color: Colors.white,
                              fontFamily: _homeFamily,
                              fontWeight: FontWeight.w500,
                              fontSize: 15,
                            ),
                          ),
                          TextButton.icon(
                            onPressed: () => goTo(home),
                            style: TextButton.styleFrom(
                              textStyle: _homeControl,
                              foregroundColor: Colors.white,
                            ),
                            label: const Text('Back to top'),
                            icon: const Icon(
                              Icons.arrow_upward_rounded,
                              size: 18,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FooterLinks extends StatelessWidget {
  const _FooterLinks(this.title, this.links);
  final String title;
  final List<(String, VoidCallback)> links;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Padding(
        padding: const EdgeInsets.only(left: 10, bottom: 8),
        child: Semantics(
          header: true,
          child: Text(
            title,
            style: const TextStyle(
              color: Colors.white,
              fontFamily: _homeFamily,
              fontSize: 21,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
      for (final (label, action) in links)
        TextButton(
          onPressed: action,
          style: TextButton.styleFrom(
            foregroundColor: const Color(0xffedf4ff),
            textStyle: _homeControl,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            minimumSize: const Size(0, 40),
            alignment: Alignment.centerLeft,
          ),
          child: Text(label),
        ),
    ],
  );
}

class _NavMenuLabel extends StatelessWidget {
  const _NavMenuLabel(this.label);
  final String label;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(label, style: _homeControl.copyWith(color: _navy)),
        const Icon(Icons.expand_more, size: 16, color: _navy),
      ],
    ),
  );
}

class _HomeWordmark extends StatelessWidget {
  const _HomeWordmark({this.inverse = false, this.stacked = false});
  final bool inverse;
  final bool stacked;
  @override
  Widget build(BuildContext context) {
    final size = stacked ? 72.0 : 53.0;
    final mark = ClipOval(
      child: Image.asset(
        'assets/jaytrix-official-icon.png',
        width: size,
        height: size,
        excludeFromSemantics: true,
      ),
    );
    final name = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: stacked
          ? CrossAxisAlignment.center
          : CrossAxisAlignment.start,
      children: [
        Text.rich(
          TextSpan(
            children: [
              const TextSpan(text: 'JAYTRIX '),
              TextSpan(
                text: 'Connect',
                style: TextStyle(
                  color: inverse ? const Color(0xff57c8ff) : _actionBlue,
                ),
              ),
            ],
          ),
          style: TextStyle(
            fontFamily: _homeFamily,
            fontSize: 25,
            fontWeight: FontWeight.w900,
            letterSpacing: -.6,
            color: inverse ? Colors.white : _navy,
          ),
        ),
        Text(
          'Technology  |  Innovation  |  Excellence',
          style: TextStyle(
            fontFamily: _homeFamily,
            fontWeight: FontWeight.w500,
            fontSize: 12,
            color: inverse ? Colors.white : _navy,
          ),
        ),
      ],
    );
    if (stacked) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [mark, const SizedBox(height: 6), name],
      );
    }
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [mark, const SizedBox(width: 7), name],
    );
  }
}

class _OfferingCard extends StatelessWidget {
  const _OfferingCard(this.item, this.open);
  final _Offering item;
  final VoidCallback open;
  @override
  Widget build(BuildContext context) {
    final action = switch (item) {
      _Offering.market => 'View listings',
      _Offering.food => 'Browse restaurants',
      _ => 'Find a specialist',
    };
    return Material(
      color: Colors.white,
      elevation: 2,
      shadowColor: const Color(0x252b497b),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: const BorderSide(color: Color(0xffe0e7f1)),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: open,
        hoverColor: const Color(0xfff4f8ff),
        focusColor: const Color(0xffe6efff),
        child: Padding(
          padding: const EdgeInsets.all(26),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: Image.asset(
                  item.image,
                  width: 64,
                  height: 64,
                  fit: BoxFit.cover,
                  excludeFromSemantics: true,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                item.title,
                style: const TextStyle(
                  fontFamily: _homeFamily,
                  fontSize: 29,
                  height: 1.15,
                  letterSpacing: -.6,
                  fontWeight: FontWeight.w700,
                  color: _navy,
                ),
              ),
              const SizedBox(height: 8),
              Text(item.description, style: _homeCopy),
              const Spacer(),
              const SizedBox(height: 23),
              Row(
                children: [
                  Flexible(
                    child: Text(
                      action,
                      style: _homeControl.copyWith(color: _actionBlue),
                    ),
                  ),
                  const SizedBox(width: 7),
                  const Icon(
                    Icons.arrow_forward_rounded,
                    size: 17,
                    color: _actionBlue,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ProfessionalDirectory extends StatelessWidget {
  const _ProfessionalDirectory({required this.onSelect});
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      const Divider(height: 1, color: Color(0xffdce5f2)),
      const SizedBox(height: 42),
      Row(
        children: [
          Expanded(
            flex: 4,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(22),
              child: AspectRatio(
                aspectRatio: 1.5,
                child: Image.asset(
                  'assets/service-electrician.jpg',
                  fit: BoxFit.cover,
                  excludeFromSemantics: true,
                ),
              ),
            ),
          ),
          SizedBox(width: MediaQuery.sizeOf(context).width >= 1180 ? 56 : 28),
          Expanded(
            flex: 6,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(
                  header: true,
                  child: const Text(
                    'Find a local professional',
                    style: TextStyle(
                      color: _navy,
                      fontFamily: _homeFamily,
                      fontSize: 44,
                      height: 1.15,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -.8,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                const Text(
                  'Choose the service you need, then search for providers in your area.',
                  style: _homeCopy,
                ),
                const SizedBox(height: 20),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final entry in serviceCategories.entries)
                      ActionChip(
                        backgroundColor: const Color(0xfff4f7fb),
                        side: const BorderSide(color: Color(0xffdce5f2)),
                        avatar: Icon(
                          entry.value.$2,
                          color: _actionBlue,
                          size: 19,
                        ),
                        label: Text(entry.value.$1),
                        labelStyle: _homeControl.copyWith(color: _navy),
                        onPressed: () => onSelect(entry.key),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                TextButton.icon(
                  style: TextButton.styleFrom(
                    foregroundColor: _actionBlue,
                    textStyle: _homeControl,
                  ),
                  label: const Text('Browse all providers'),
                  icon: const Icon(Icons.arrow_forward_rounded, size: 18),
                  iconAlignment: IconAlignment.end,
                  onPressed: () => onSelect(''),
                ),
              ],
            ),
          ),
        ],
      ),
    ],
  );
}

class _AboutSection extends StatelessWidget {
  const _AboutSection({super.key, required this.inset, required this.onJoin});
  final double inset;
  final VoidCallback onJoin;

  @override
  Widget build(BuildContext context) {
    final intro = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Why choose JAYTRIX Connect?',
          style: TextStyle(
            fontFamily: _homeFamily,
            fontSize: 45,
            height: 1.1,
            letterSpacing: -1.2,
            fontWeight: FontWeight.w700,
            color: _navy,
          ),
        ),
        const SizedBox(height: 16),
        const Text(
          'Keep your orders, listings and service requests in one account.',
          style: _homeCopy,
        ),
        const SizedBox(height: 24),
        FilledButton.icon(
          onPressed: onJoin,
          label: const Text('Create an account'),
          icon: const Icon(Icons.arrow_forward, size: 18),
          iconAlignment: IconAlignment.end,
          style: FilledButton.styleFrom(
            textStyle: _homeControl,
            backgroundColor: _actionBlue,
            minimumSize: const Size(0, 48),
            foregroundColor: Colors.white,
          ),
        ),
      ],
    );
    const benefits = [
      (
        Icons.search_rounded,
        'Search listings',
        'Filter by category to find a place or vehicle.',
      ),
      (
        Icons.handshake_outlined,
        'Find local providers',
        'Compare services and contact a provider.',
      ),
      (
        Icons.receipt_long_outlined,
        'Track orders',
        'Follow a food order from your order history.',
      ),
      (
        Icons.star_outline_rounded,
        'Review a service',
        'Share feedback after a completed visit.',
      ),
    ];
    return ColoredBox(
      color: const Color(0xffeff5ff),
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: inset, vertical: 64),
        child: LayoutBuilder(
          builder: (context, box) {
            final sideBySide = box.maxWidth >= 1050;
            final details = LayoutBuilder(
              builder: (context, space) => Wrap(
                spacing: 32,
                runSpacing: 32,
                children: [
                  for (final (icon, title, description) in benefits)
                    SizedBox(
                      width: (space.maxWidth - 32) / 2,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(icon, color: _actionBlue, size: 29),
                          const SizedBox(height: 10),
                          Text(
                            title,
                            style: const TextStyle(
                              fontFamily: _homeFamily,
                              fontSize: 23,
                              fontWeight: FontWeight.w700,
                              color: _navy,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(description, style: _homeCopy),
                        ],
                      ),
                    ),
                ],
              ),
            );
            return sideBySide
                ? Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(flex: 4, child: intro),
                      const SizedBox(width: 88),
                      Expanded(flex: 6, child: details),
                    ],
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [intro, const SizedBox(height: 40), details],
                  );
          },
        ),
      ),
    );
  }
}

enum _TourStop {
  marketplace(
    'Marketplace',
    'Choose a market, then browse homes, rooms, cars and land.',
    'assets/house-exterior.jpg',
    'Browse listings',
  ),
  food(
    'Food delivery',
    'Choose a restaurant, review your basket and track your order.',
    'assets/food-pasta.jpg',
    'Find restaurants',
  ),
  services(
    'Services',
    'Compare local providers, see what they offer and send a service request.',
    'assets/service-electrician.jpg',
    'Find providers',
  );

  const _TourStop(this.title, this.description, this.photo, this.action);
  final String title, description, photo, action;
}

class _MarketplaceTour extends StatefulWidget {
  const _MarketplaceTour();
  @override
  State<_MarketplaceTour> createState() => _MarketplaceTourState();
}

class _MarketplaceTourState extends State<_MarketplaceTour> {
  int page = 0;

  @override
  Widget build(BuildContext context) {
    final stop = _TourStop.values[page];
    final total = _TourStop.values.length;
    return Dialog(
      backgroundColor: Colors.white,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: selectableOnWeb(
        SizedBox(
          width: 540,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Stack(
                  children: [
                    AspectRatio(
                      aspectRatio: 2.5,
                      child: Image.asset(
                        stop.photo,
                        fit: BoxFit.cover,
                        excludeFromSemantics: true,
                      ),
                    ),
                    Positioned(
                      top: 12,
                      right: 12,
                      child: IconButton.filled(
                        tooltip: 'Close tour',
                        onPressed: () => Navigator.pop(context),
                        icon: const Icon(Icons.close_rounded),
                        style: IconButton.styleFrom(
                          backgroundColor: Colors.white,
                          foregroundColor: _navy,
                        ),
                      ),
                    ),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(28, 24, 28, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Semantics(
                        liveRegion: true,
                        child: Text(
                          'Step ${page + 1} of $total',
                          style: const TextStyle(
                            color: Color(0xff4d6080),
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Semantics(
                        header: true,
                        child: Text(
                          stop.title,
                          style: const TextStyle(
                            color: _navy,
                            fontFamily: _homeFamily,
                            fontSize: 38,
                            height: 1.15,
                            letterSpacing: -.6,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(stop.description, style: _homeCopy),
                      const SizedBox(height: 20),
                      FilledButton.icon(
                        onPressed: () => Navigator.pop(context, stop),
                        style: FilledButton.styleFrom(
                          textStyle: _homeControl,
                          backgroundColor: _actionBlue,
                          foregroundColor: Colors.white,
                          minimumSize: const Size(0, 46),
                        ),
                        label: Text(stop.action),
                        icon: const Icon(Icons.arrow_forward_rounded, size: 18),
                        iconAlignment: IconAlignment.end,
                      ),
                      const SizedBox(height: 20),
                      const Divider(height: 1, color: Color(0xffdce5f2)),
                      const SizedBox(height: 6),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          TextButton.icon(
                            onPressed: page == 0
                                ? null
                                : () => setState(() => page--),
                            icon: const Icon(Icons.chevron_left),
                            label: const Text('Back'),
                          ),
                          if (page + 1 < total)
                            TextButton.icon(
                              onPressed: () => setState(() => page++),
                              icon: const Icon(Icons.chevron_right),
                              iconAlignment: IconAlignment.end,
                              label: const Text('Next'),
                            )
                          else
                            TextButton(
                              onPressed: () => Navigator.pop(context),
                              child: const Text('Done'),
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
      ),
    );
  }
}
