part of 'desktop_layout.dart';

enum HomeArea {
  assets,
  listings,
  food,
  orders,
  incoming,
  restaurants,
  services,
  requests,
  serviceInbox,
  provider,
  messages,
  notifications,
  profile,
  settings,
  help,
}

enum _Feed {
  listings('assets'),
  orders('food/orders'),
  requests('services/requests'),
  messages('messages'),
  activity('notifications');

  const _Feed(this.path);
  final String path;
}

class DesktopHome extends StatefulWidget {
  const DesktopHome({
    super.key,
    required this.token,
    required this.name,
    required this.destinations,
    required this.notifications,
    required this.onMessages,
    required this.onNotifications,
    required this.onService,
    required this.onSignOut,
    required this.onSearch,
  });

  final String token, name;
  final Map<HomeArea, HomeDestination> destinations;
  final Widget notifications;
  final VoidCallback onMessages, onNotifications, onSignOut;
  final ValueChanged<String> onService, onSearch;

  @override
  State<DesktopHome> createState() => _DesktopHomeState();
}

class _DesktopHomeState extends State<DesktopHome> {
  final pages = <_Feed, Json>{};
  final failed = <_Feed>{};
  bool visible = false;
  int revision = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final current = ModalRoute.isCurrentOf(context) ?? true;
    if (visible != current) {
      visible = current;
      if (current) refresh();
    }
  }

  void refresh() {
    final request = ++revision;
    setState(failed.clear);
    for (final feed in _Feed.values) {
      load(feed, request);
    }
  }

  Future<void> load(_Feed feed, int request) async {
    try {
      final page = await readMemberPage(
        widget.token,
        feed.path,
        query: {
          'limit': feed == _Feed.activity ? '4' : '20',
          if (feed == _Feed.messages) ...{
            'kind': 'MARKETPLACE',
            'folder': 'all',
          },
        },
      );
      if (mounted && request == revision) {
        setState(() {
          failed.remove(feed);
          pages[feed] = page;
        });
      }
    } catch (_) {
      if (mounted && request == revision) setState(() => failed.add(feed));
    }
  }

  void open(HomeArea area) =>
      widget.destinations[area]!.open(context, section: area);

  String get initials {
    final words = widget.name
        .trim()
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty);
    if (words.isEmpty) return 'J';
    return (words.first.characters.first +
            (words.length > 1 ? words.last.characters.first : ''))
        .toUpperCase();
  }

  Widget toolbar(bool desktop) => Material(
    color: Colors.white,
    child: Padding(
      padding: EdgeInsets.symmetric(horizontal: desktop ? 18 : 4, vertical: 8),
      child: Row(
        children: [
          IconButton(
            tooltip: _MemberMenu.of(context)!.tooltip,
            icon: Icon(
              _MemberMenu.of(context)!.expanded
                  ? Icons.menu_open_rounded
                  : Icons.menu_rounded,
              size: 28,
            ),
            onPressed: _MemberMenu.of(context)!.toggle,
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Align(
              alignment: Alignment.centerLeft,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 460),
                child: _ListingSearch(
                  widget.onSearch,
                  textStyle: const TextStyle(fontSize: 16),
                ),
              ),
            ),
          ),
          widget.notifications,
          PopupMenuButton<String>(
            tooltip: 'Account menu',
            onSelected: (value) => value == 'profile'
                ? open(HomeArea.profile)
                : widget.onSignOut(),
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'profile', child: Text('Profile')),
              PopupMenuItem(value: 'signout', child: Text('Sign out')),
            ],
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircleAvatar(
                    radius: 20,
                    backgroundColor: _paleBlue,
                    foregroundColor: _navy,
                    child: Text(
                      initials,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  if (desktop) ...[
                    const SizedBox(width: 8),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 160),
                      child: Text(
                        widget.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const Icon(Icons.expand_more, size: 20),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    ),
  );

  String count(_Feed feed) {
    final page = pages[feed];
    if (page == null || failed.contains(feed)) return '—';
    if (feed == _Feed.messages) return page['unreadThreads']?.toString() ?? '—';
    if (feed == _Feed.activity) return page['unreadCount']?.toString() ?? '—';
    final items = page['items'] as List;
    return "${items.length}${page['nextCursor'] != null ? '+' : ''}";
  }

  Widget metric(
    String title,
    String caption,
    _Feed feed,
    IconData icon,
    Color color,
    VoidCallback action,
  ) {
    final compact = MediaQuery.sizeOf(context).width < 600;
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: action,
        child: Padding(
          padding: EdgeInsets.all(compact ? 10 : 14),
          child: Row(
            children: [
              Container(
                width: compact ? 42 : 54,
                height: compact ? 42 : 54,
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: Colors.white, size: compact ? 23 : 29),
              ),
              SizedBox(width: compact ? 8 : 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: _navy,
                      ),
                    ),
                    Text(
                      count(feed),
                      style: const TextStyle(
                        fontSize: 28,
                        height: 1.12,
                        fontWeight: FontWeight.w900,
                        color: _navy,
                      ),
                    ),
                    Text(
                      caption,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: const Color(0xff526580),
                      ),
                    ),
                  ],
                ),
              ),
              if (!compact)
                const Icon(Icons.arrow_forward, size: 21, color: _blue),
            ],
          ),
        ),
      ),
    );
  }

  Widget grid(
    double width,
    int columns,
    List<Widget> cells, {
    List<double>? weights,
  }) {
    final layoutWeights = weights ?? List<double>.filled(cells.length, 1);
    final unitWidth = weights == null
        ? (width - (columns - 1) * 12) / columns
        : (width - (cells.length - 1) * 12) /
              layoutWeights.reduce((total, weight) => total + weight);
    return Wrap(
      spacing: 12,
      runSpacing: 12,
      children: [
        for (final (index, child) in cells.indexed)
          SizedBox(
            width: unitWidth * (weights == null ? 1 : layoutWeights[index]),
            child: child,
          ),
      ],
    );
  }

  Widget panel(
    String title,
    Widget body, {
    String? actionLabel,
    VoidCallback? onAction,
  }) => Card(
    margin: EdgeInsets.zero,
    child: Padding(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    color: _navy,
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              if (onAction != null)
                TextButton(
                  onPressed: onAction,
                  child: Text(
                    actionLabel ?? 'View all',
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          body,
        ],
      ),
    ),
  );

  Widget actionTiles(List<(String, IconData, VoidCallback)> actions) =>
      LayoutBuilder(
        builder: (context, box) =>
            grid(box.maxWidth, box.maxWidth >= 180 ? 2 : 1, [
              for (final (label, icon, action) in actions)
                Material(
                  color: _paleBlue,
                  borderRadius: BorderRadius.circular(11),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(11),
                    onTap: action,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        vertical: 13,
                        horizontal: 3,
                      ),
                      child: Column(
                        children: [
                          Icon(icon, color: _actionBlue, size: 28),
                          const SizedBox(height: 7),
                          Text(
                            label,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 15,
                              color: _navy,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ]),
      );

  Widget preview(
    _Feed feed,
    String empty,
    Widget Function(Json) row, {
    Widget? emptyAction,
  }) {
    if (failed.contains(feed)) {
      return TextButton.icon(
        icon: const Icon(Icons.refresh),
        label: const Text('Retry loading'),
        onPressed: () => load(feed, revision),
      );
    }
    final items = pages[feed]?['items'] as List?;
    if (items == null) return const LinearProgressIndicator();
    if (items.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(empty, style: const TextStyle(fontSize: 15)),
            if (emptyAction != null) ...[
              const SizedBox(height: 8),
              emptyAction,
            ],
          ],
        ),
      );
    }
    return Column(
      children: [
        for (final (i, item)
            in items.take(feed == _Feed.activity ? 4 : 3).indexed) ...[
          if (i > 0) const Divider(height: 12),
          row(item as Json),
        ],
      ],
    );
  }

  Widget line(Widget leading, String title, String detail) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Row(
      children: [
        SizedBox(width: 46, height: 46, child: leading),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: _navy,
                ),
              ),
              Text(
                detail,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: const Color(0xff526580),
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );

  void editListing([Listing? listing]) {
    Navigator.of(context).push<bool>(
      MaterialPageRoute(
        settings: const RouteSettings(arguments: HomeArea.listings),
        builder: (_) => ListingEditor(token: widget.token, listing: listing),
      ),
    );
  }

  Widget listingPreview(Json json) {
    final listing = Listing.fromJson(json);
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: listing.key == null
          ? () => open(HomeArea.listings)
          : () => editListing(listing),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          children: [
            SizedBox(
              width: 76,
              height: 78,
              child: listing.coverId != null && listing.key != null
                  ? ListingCover(listing: listing, token: widget.token)
                  : const DecoratedBox(
                      decoration: BoxDecoration(
                        color: _paleBlue,
                        borderRadius: BorderRadius.all(Radius.circular(12)),
                      ),
                      child: Icon(Icons.inventory_2_outlined, color: _blue),
                    ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    listing.formattedPrice,
                    style: Theme.of(
                      context,
                    ).textTheme.titleMedium?.copyWith(color: _navy),
                  ),
                  Text(
                    listing.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 3),
                  Text(
                    [
                      listing.area,
                      if (listing.status == 'PUBLISHED')
                        'Published'
                      else if (listing.status == 'DRAFT')
                        'Draft',
                    ].join(' · '),
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                ],
              ),
            ),
            const Icon(Icons.edit_outlined, size: 20, color: _blue),
          ],
        ),
      ),
    );
  }

  Widget messagePreview(Json item) {
    final kind = item['kind'] as String?;
    final name = item['member']['displayName'] as String;
    final latest = item['latestMessage'] as Json;
    final unread = item['unreadCount'] as int? ?? 0;
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: kind == null
          ? widget.onMessages
          : () => openMemberConversation(
              context,
              widget.token,
              item,
              kind: kind,
              settings: const RouteSettings(arguments: HomeArea.messages),
            ),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          children: [
            CircleAvatar(
              radius: 21,
              backgroundColor: _paleBlue,
              foregroundColor: _blue,
              child: Text(
                name.trim().isEmpty
                    ? '?'
                    : name.trim().characters.first.toUpperCase(),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: _navy,
                    ),
                  ),
                  if (kind != null)
                    Text(
                      conversationSubject(item, kind),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: _blue,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  Text(
                    "${latest['sentByMe'] == true ? 'You: ' : ''}${latest['text']}",
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 6),
            if (unread > 0)
              Semantics(
                label: '$unread unread',
                excludeSemantics: true,
                child: Badge.count(count: unread, backgroundColor: _blue),
              )
            else
              const Icon(Icons.chevron_right, size: 18),
          ],
        ),
      ),
    );
  }

  Widget latestOrder(Json order) => InkWell(
    borderRadius: BorderRadius.circular(10),
    onTap: () => Navigator.of(context).push(
      MaterialPageRoute(
        settings: const RouteSettings(arguments: HomeArea.orders),
        builder: (_) => FoodTrackingPage(
          token: widget.token,
          orderId: order['id'],
          restaurantName: order['restaurantName'],
        ),
      ),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          const Icon(Icons.receipt_long_outlined, size: 24, color: _blue),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  order['restaurantName'],
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                Text(
                  [
                    "Order #${order['id']}",
                    if (order['status'] case final String status)
                      foodOrderStatus(status),
                  ].join(' · '),
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ],
            ),
          ),
          const Icon(Icons.chevron_right, size: 18),
        ],
      ),
    ),
  );

  Widget popularFood() => panel(
    'Popular food',
    LayoutBuilder(
      builder: (context, box) {
        final dishes = [
          ('Burger', 'assets/dashboard/burger.webp'),
          ('Pilau', 'assets/dashboard/pilau.webp'),
          ('Chips Chicken', 'assets/dashboard/chicken.webp'),
        ];
        return Row(
          children: [
            for (final (name, image) in dishes)
              Expanded(
                child: InkWell(
                  borderRadius: BorderRadius.circular(9),
                  onTap: () => open(HomeArea.food),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 3),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(9),
                          child: Image.asset(
                            image,
                            width: box.maxWidth,
                            height: 78,
                            fit: BoxFit.cover,
                            excludeFromSemantics: true,
                          ),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: _navy,
                            fontWeight: FontWeight.w700,
                            fontSize: 14,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    ),
    actionLabel: 'See all',
    onAction: () => open(HomeArea.food),
  );

  Widget profileOverview() {
    final values = [
      (count(_Feed.listings), 'Assets', Icons.inventory_2_outlined),
      (count(_Feed.orders), 'Orders', Icons.restaurant_outlined),
      (count(_Feed.requests), 'Services', Icons.home_repair_service_outlined),
      (count(_Feed.messages), 'Messages', Icons.forum_outlined),
    ];
    return panel(
      'User Profile Overview',
      Column(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Image.asset(
              'assets/dashboard/profile-overview.webp',
              width: double.infinity,
              height: 88,
              fit: BoxFit.cover,
              excludeFromSemantics: true,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              CircleAvatar(
                radius: 30,
                backgroundColor: _paleBlue,
                foregroundColor: _blue,
                child: Text(initials),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.name,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const Text('Member', style: TextStyle(fontSize: 14)),
                  ],
                ),
              ),
              TextButton(
                onPressed: () => open(HomeArea.profile),
                child: const Text('View profile'),
              ),
            ],
          ),
          const Divider(height: 20),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              for (final (value, label, icon) in values)
                Expanded(
                  child: Column(
                    children: [
                      Icon(icon, size: 23, color: _blue),
                      Text(
                        value,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: _navy,
                        ),
                      ),
                      Text(
                        label,
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  String timeSince(DateTime createdAt) {
    final elapsed = DateTime.now().difference(createdAt);
    if (elapsed.inMinutes < 1) return 'Just now';
    if (elapsed.inHours < 1) return '${elapsed.inMinutes} min ago';
    if (elapsed.inDays < 1) return '${elapsed.inHours} hr ago';
    if (elapsed.inDays == 1) return 'Yesterday';
    return '${elapsed.inDays} days ago';
  }

  Widget activityPreview(Json item) {
    final createdAt = DateTime.parse(item['createdAt']).toLocal();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 7),
            child: Icon(Icons.circle, size: 11, color: _blue),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              notificationTitle(item['type']),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: _navy,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Text(
            timeSince(createdAt),
            style: const TextStyle(fontSize: 13, color: Color(0xff526580)),
          ),
        ],
      ),
    );
  }

  Widget dashboardFooter() => Container(
    margin: const EdgeInsets.only(top: 24),
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 18),
    decoration: const BoxDecoration(
      border: Border(top: BorderSide(color: Color(0xffdce5f2))),
    ),
    child: Wrap(
      alignment: WrapAlignment.spaceBetween,
      runSpacing: 8,
      children: [
        Text(
          '© ${DateTime.now().year} JAYTRIX Connect. All rights reserved.',
          style: const TextStyle(fontSize: 14, color: Color(0xff526580)),
        ),
        const Text(
          'Technology  |  Innovation  |  Excellence',
          style: TextStyle(fontSize: 14, color: _navy),
        ),
      ],
    ),
  );

  Widget dashboard(double width) {
    final scaled = MediaQuery.textScalerOf(context).scale(16);
    final columns = width >= 990 && scaled <= 20
        ? 4
        : width >= 575 && scaled <= 24
        ? 2
        : 1;
    final summaryColumns = columns == 1 && width >= 340 && scaled <= 18
        ? 2
        : columns;
    final order = (pages[_Feed.orders]?['items'] as List?)?.firstOrNull;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: DecoratedBox(
            decoration: const BoxDecoration(
              color: Color(0xff03347b),
              image: DecorationImage(
                image: AssetImage('assets/dashboard/skyline.webp'),
                alignment: Alignment.centerRight,
                fit: BoxFit.fitHeight,
              ),
            ),
            child: DecoratedBox(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    Color(0xff032f76),
                    Color(0xff03347b),
                    Color(0x0003347b),
                  ],
                  stops: [0, .40, .85],
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 22,
                  vertical: 20,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Welcome back, ${widget.name}!',
                      style: const TextStyle(
                        fontSize: 25,
                        fontWeight: FontWeight.w900,
                        color: Colors.white,
                      ),
                    ),
                    const Text(
                      'Explore services, food, assets, and more.',
                      style: TextStyle(color: Colors.white, fontSize: 17),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        grid(width, summaryColumns, [
          metric(
            'Assets',
            'Your listings',
            _Feed.listings,
            Icons.inventory_2_outlined,
            const Color(0xff0875ed),
            () => open(HomeArea.listings),
          ),
          metric(
            'Food orders',
            'Your orders',
            _Feed.orders,
            Icons.restaurant_outlined,
            const Color(0xff108348),
            () => open(HomeArea.orders),
          ),
          metric(
            'Services',
            'Your requests',
            _Feed.requests,
            Icons.work_outline,
            const Color(0xff5348cc),
            () => open(HomeArea.requests),
          ),
          metric(
            'Notifications',
            'Unread alerts',
            _Feed.activity,
            Icons.notifications_outlined,
            const Color(0xffbf5b13),
            widget.onNotifications,
          ),
        ]),
        const SizedBox(height: 12),
        grid(width, columns, [
          panel(
            'Your profile',
            Column(
              children: [
                CircleAvatar(
                  radius: 34,
                  backgroundColor: _paleBlue,
                  child: Text(
                    initials,
                    style: const TextStyle(
                      color: _actionBlue,
                      fontSize: 25,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  widget.name,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const Text('Member'),
                const SizedBox(height: 10),
                FilledButton(
                  onPressed: () => open(HomeArea.profile),
                  child: const Text('View profile'),
                ),
              ],
            ),
          ),
          panel(
            'Featured services',
            actionTiles([
              for (final (offering, icon) in [
                (_Offering.web, Icons.language),
                (_Offering.systems, Icons.business_center_outlined),
                (_Offering.mobile, Icons.smartphone_outlined),
                (_Offering.support, Icons.headset_mic_outlined),
              ])
                (
                  offering.title,
                  icon,
                  () =>
                      _findDigitalService(context, offering, widget.onService),
                ),
            ]),
            actionLabel: 'See all',
            onAction: () => open(HomeArea.services),
          ),
          panel(
            'Food delivery',
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: Row(
                    children: [
                      for (final picture in [
                        'assets/dashboard/burger.webp',
                        'assets/dashboard/pilau.webp',
                        'assets/dashboard/chicken.webp',
                      ])
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 1),
                            child: Image.asset(
                              picture,
                              height: 104,
                              fit: BoxFit.cover,
                              excludeFromSemantics: true,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: () => open(HomeArea.food),
                  icon: const Icon(Icons.restaurant_menu, size: 24),
                  label: const Text('Find restaurants'),
                ),
                if (order != null && !failed.contains(_Feed.orders)) ...[
                  const Divider(height: 20),
                  Text(
                    'Latest order',
                    style: Theme.of(context).textTheme.labelLarge,
                  ),
                  latestOrder(order as Json),
                ],
              ],
            ),
            actionLabel: 'See all',
            onAction: () => open(HomeArea.food),
          ),
          panel(
            'Quick actions',
            actionTiles([
              (
                'Browse assets',
                Icons.sell_outlined,
                () => open(HomeArea.assets),
              ),
              (
                'Order food',
                Icons.restaurant_outlined,
                () => open(HomeArea.food),
              ),
              (
                'Book service',
                Icons.calendar_month_outlined,
                () => open(HomeArea.services),
              ),
              (
                'Track order',
                Icons.local_shipping_outlined,
                () => open(HomeArea.orders),
              ),
            ]),
          ),
        ], weights: columns == 4 ? [1, 1.55, 1.3, 1.05] : null),
        const SizedBox(height: 12),
        grid(width, columns, [
          panel(
            'Your assets',
            preview(
              _Feed.listings,
              'No listings yet.',
              listingPreview,
              emptyAction: FilledButton.tonalIcon(
                onPressed: () => editListing(),
                icon: const Icon(Icons.add, size: 18),
                label: const Text('Create listing'),
              ),
            ),
            onAction: () => open(HomeArea.listings),
          ),
          popularFood(),
          panel(
            'Explore professionals',
            actionTiles([
              for (final code in [
                'PLUMBER',
                'ELECTRICIAN',
                'CLEANING',
                'TECHNICIAN',
              ])
                (
                  serviceCategories[code]!.$1,
                  serviceCategories[code]!.$2,
                  () => widget.onService(code),
                ),
            ]),
            actionLabel: 'See all',
            onAction: () => open(HomeArea.services),
          ),
          panel(
            'Messages',
            preview(_Feed.messages, 'No conversations yet.', messagePreview),
            actionLabel: 'See all',
            onAction: widget.onMessages,
          ),
        ], weights: columns == 4 ? [1.1, 1.1, 1.3, 1.3] : null),
        const SizedBox(height: 12),
        grid(width, columns >= 3 ? 2 : columns, [
          profileOverview(),
          panel(
            'Recent activity',
            preview(_Feed.activity, 'No recent activity.', activityPreview),
            onAction: widget.onNotifications,
          ),
        ]),
        dashboardFooter(),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final desktop = _MemberMenu.of(context)!.desktop;
    return ColoredBox(
      color: _webCanvas,
      child: Column(
        children: [
          toolbar(desktop),
          Expanded(
            child: ListView(
              controller: _MemberMenu.of(context)!.dashboardScroll,
              padding: EdgeInsets.all(desktop ? 16 : 12),
              children: [
                LayoutBuilder(
                  builder: (context, box) => dashboard(box.maxWidth),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
