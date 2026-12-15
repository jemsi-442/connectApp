part of 'desktop_layout.dart';

class MemberWorkspace extends StatefulWidget {
  const MemberWorkspace({
    super.key,
    required this.destinations,
    required this.token,
    required this.dashboard,
    required this.onSignOut,
    this.initialArea,
    this.initialPage,
  });
  final Map<HomeArea, HomeDestination> destinations;
  final String token;
  final WidgetBuilder dashboard;
  final VoidCallback onSignOut;
  final HomeArea? initialArea;
  final WidgetBuilder? initialPage;

  @override
  State<MemberWorkspace> createState() => _MemberWorkspaceState();
}

class _SectionObserver extends NavigatorObserver {
  _SectionObserver(this.changed);
  final VoidCallback changed;
  final routes = <Route<dynamic>>[];

  HomeArea? get currentArea => routes.reversed
      .map((route) {
        final argument = route.settings.arguments;
        if (argument is HomeArea) return argument;
        return HomeArea.values
            .where((area) => area.name == route.settings.name)
            .firstOrNull;
      })
      .whereType<HomeArea>()
      .firstOrNull;

  void persistArea() {
    final area = currentArea;
    if (area != null) {
      saveBrowserArea(area.name);
    } else if (routes.length <= 1) {
      saveBrowserArea(null);
    }
  }

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    routes.add(route);
    persistArea();
    changed();
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    routes.remove(route);
    persistArea();
    changed();
  }

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) {
    routes.remove(route);
    persistArea();
    changed();
  }
}

class _MemberMenu extends InheritedWidget {
  const _MemberMenu({
    required this.desktop,
    required this.expanded,
    required this.toggle,
    required this.goBack,
    required this.dashboardScroll,
    required super.child,
  });
  final bool desktop, expanded;
  final VoidCallback toggle;
  final VoidCallback goBack;
  final ScrollController dashboardScroll;
  String get tooltip =>
      desktop ? (expanded ? 'Hide menu' : 'Show menu') : 'Open menu';
  static _MemberMenu? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_MemberMenu>();
  @override
  bool updateShouldNotify(_MemberMenu old) =>
      desktop != old.desktop || expanded != old.expanded;
}

class _MemberWorkspaceState extends State<MemberWorkspace> {
  final scaffold = GlobalKey<ScaffoldState>();
  final navigator = GlobalKey<NavigatorState>();
  final dashboardScroll = ScrollController();
  late final observer = _SectionObserver(updateSection);
  HomeArea? active;
  int badgeRevision = 0;
  static HomeArea? sidebarArea(HomeArea? area) => switch (area) {
    HomeArea.listings => HomeArea.assets,
    HomeArea.orders ||
    HomeArea.incoming ||
    HomeArea.restaurants => HomeArea.food,
    HomeArea.requests ||
    HomeArea.serviceInbox ||
    HomeArea.provider => HomeArea.services,
    _ => area,
  };

  bool railVisible = true;
  void updateSection() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final routeArea = observer.currentArea;
      final next = observer.routes.length <= 1 ? null : routeArea ?? active;
      saveBrowserArea(next?.name);
      if (next != active) {
        setState(() {
          active = next;
          badgeRevision++;
        });
      }
    });
  }

  @override
  void dispose() {
    dashboardScroll.dispose();
    super.dispose();
  }

  bool get canLeavePage =>
      observer.routes.last.popDisposition != RoutePopDisposition.doNotPop;

  void home() {
    if (!canLeavePage) return;
    navigator.currentState!.popUntil((r) => r.isFirst);
    if (dashboardScroll.hasClients) {
      dashboardScroll.animateTo(
        0,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
    }
  }

  void open(HomeArea area) {
    if (!canLeavePage || observer.routes.last.settings.name == area.name) {
      return;
    }
    saveBrowserArea(area.name);
    navigator.currentState!.pushAndRemoveUntil(
      MaterialPageRoute<void>(
        settings: RouteSettings(name: area.name, arguments: area),
        builder: (_) => widget.destinations[area]!.page(),
      ),
      (r) => r.isFirst,
    );
  }

  Widget navigation({required bool drawer}) {
    void go(VoidCallback action) {
      if (drawer) scaffold.currentState?.closeDrawer();
      action();
    }

    Widget link(
      String title,
      IconData icon,
      VoidCallback onTap, {
      bool selected = false,
      Widget? badge,
    }) => Padding(
      padding: const EdgeInsets.only(bottom: 1),
      child: ListTile(
        dense: true,
        minTileHeight: 43,
        minLeadingWidth: 30,
        horizontalTitleGap: 15,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14),
        selected: selected,
        selectedTileColor: const Color(0xff006bff),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        leading: Icon(icon, size: 26, color: const Color(0xffedf5ff)),
        title: Text(
          title,
          style: TextStyle(
            color: Colors.white,
            fontSize: 15,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
          ),
        ),
        trailing: badge,
        onTap: () => go(onTap),
      ),
    );
    return Material(
      color: const Color(0xff001842),
      child: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 20),
          children: [
            const SizedBox(
              height: 137,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: _HomeWordmark(inverse: true, stacked: true),
              ),
            ),
            Align(
              alignment: Alignment.centerRight,
              child: IconButton(
                tooltip: 'Collapse sidebar',
                color: const Color(0xffedf5ff),
                iconSize: 28,
                onPressed: () => setState(() => railVisible = false),
                icon: const Icon(Icons.menu_open_rounded),
              ),
            ),
            const SizedBox(height: 18),
            link(
              'Dashboard',
              Icons.home_rounded,
              home,
              selected: active == null,
            ),
            for (final (area, title, icon) in const [
              (HomeArea.assets, 'Assets', Icons.business_center_rounded),
              (HomeArea.food, 'Food Delivery', Icons.business_center_rounded),
              (HomeArea.services, 'Services', Icons.handyman_rounded),
              (HomeArea.messages, 'Messages', Icons.chat_bubble_rounded),
              (
                HomeArea.notifications,
                'Notifications',
                Icons.notifications_rounded,
              ),
              (HomeArea.profile, 'Profile', Icons.account_circle_rounded),
              (HomeArea.settings, 'Settings', Icons.settings_rounded),
              (HomeArea.help, 'Help & Support', Icons.help_rounded),
            ])
              link(
                title,
                icon,
                () => open(area),
                selected: sidebarArea(active) == area,
                badge:
                    (area == HomeArea.messages ||
                        area == HomeArea.notifications)
                    ? HomeInboxEntry.badge(
                        token: widget.token,
                        messages: area == HomeArea.messages,
                        revision: badgeRevision,
                      )
                    : null,
              ),
            link('Logout', Icons.logout_rounded, () {
              if (canLeavePage) widget.onSignOut();
            }),
          ],
        ),
      ),
    );
  }

  Widget collapsedNavigation() {
    Widget item(
      String title,
      IconData icon,
      VoidCallback onTap, {
      bool selected = false,
      Widget? badge,
    }) => Padding(
      padding: const EdgeInsets.only(bottom: 5),
      child: Tooltip(
        message: title,
        child: Material(
          color: selected ? const Color(0xff006bff) : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
          child: InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: onTap,
            child: SizedBox(
              width: 50,
              height: 48,
              child: Stack(
                alignment: Alignment.center,
                clipBehavior: Clip.none,
                children: [
                  Icon(icon, size: 27, color: const Color(0xffedf5ff)),
                  if (badge != null) Positioned(top: 1, right: 0, child: badge),
                ],
              ),
            ),
          ),
        ),
      ),
    );

    return Material(
      color: const Color(0xff001842),
      child: SafeArea(
        child: ListView(
          padding: const EdgeInsets.symmetric(vertical: 12),
          children: [
            Tooltip(
              message: 'JAYTRIX Connect',
              child: SizedBox(
                height: 54,
                child: Center(
                  child: ClipOval(
                    child: Image.asset(
                      'assets/jaytrix-official-icon.png',
                      width: 42,
                      height: 42,
                      fit: BoxFit.cover,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
            item('Expand menu', Icons.menu_rounded, () {
              setState(() => railVisible = true);
            }),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 17, vertical: 8),
              child: Divider(color: Color(0xff244064), height: 1),
            ),
            item(
              'Dashboard',
              Icons.home_rounded,
              home,
              selected: active == null,
            ),
            for (final (area, title, icon) in const [
              (HomeArea.assets, 'Assets', Icons.business_center_rounded),
              (HomeArea.food, 'Food Delivery', Icons.restaurant_rounded),
              (HomeArea.services, 'Services', Icons.handyman_rounded),
              (HomeArea.messages, 'Messages', Icons.chat_bubble_rounded),
              (
                HomeArea.notifications,
                'Notifications',
                Icons.notifications_rounded,
              ),
              (HomeArea.profile, 'Profile', Icons.account_circle_rounded),
              (HomeArea.settings, 'Settings', Icons.settings_rounded),
              (HomeArea.help, 'Help & Support', Icons.help_rounded),
            ])
              item(
                title,
                icon,
                () => open(area),
                selected: sidebarArea(active) == area,
                badge:
                    (area == HomeArea.messages ||
                        area == HomeArea.notifications)
                    ? HomeInboxEntry.badge(
                        token: widget.token,
                        messages: area == HomeArea.messages,
                        revision: badgeRevision,
                      )
                    : null,
              ),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 17, vertical: 4),
              child: Divider(color: Color(0xff244064), height: 1),
            ),
            item('Logout', Icons.logout_rounded, () {
              if (canLeavePage) widget.onSignOut();
            }),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final desktop = isDesktop(context);
    return Scaffold(
      key: scaffold,
      drawer: desktop ? null : Drawer(child: navigation(drawer: true)),
      body: SafeArea(
        child: Row(
          children: [
            if (desktop)
              SizedBox(
                width: railVisible
                    ? (MediaQuery.sizeOf(context).width * .132).clamp(
                        205.0,
                        250.0,
                      )
                    : 76,
                child: railVisible
                    ? navigation(drawer: false)
                    : collapsedNavigation(),
              ),
            Expanded(
              child: LayoutBuilder(
                builder: (context, box) {
                  final media = MediaQuery.of(context);
                  return MediaQuery(
                    data: media.copyWith(
                      size: Size(box.maxWidth, media.size.height),
                    ),
                    child: _MemberMenu(
                      desktop: desktop,
                      dashboardScroll: dashboardScroll,
                      expanded: desktop && railVisible,
                      toggle: () {
                        if (desktop) {
                          setState(() => railVisible = !railVisible);
                        } else {
                          scaffold.currentState?.openDrawer();
                        }
                      },
                      goBack: () {
                        if (canLeavePage && navigator.currentState!.canPop()) {
                          navigator.currentState!.maybePop();
                        }
                      },
                      child: NotificationListener<InboxReadNotification>(
                        onNotification: (_) {
                          setState(() => badgeRevision++);
                          return false;
                        },
                        child: NavigatorPopHandler<Object?>(
                          onPopWithResult: (result) {
                            if (scaffold.currentState?.isDrawerOpen == true) {
                              scaffold.currentState!.closeDrawer();
                            } else if (navigator.currentState!.canPop()) {
                              navigator.currentState!.maybePop(result);
                            }
                          },
                          child: Navigator(
                            key: navigator,
                            observers: [observer],
                            onGenerateInitialRoutes: (_, _) => [
                              MaterialPageRoute<void>(
                                settings: const RouteSettings(name: '/'),
                                builder: widget.dashboard,
                              ),
                              if (widget.initialArea != null)
                                MaterialPageRoute<void>(
                                  settings: RouteSettings(
                                    name: widget.initialArea!.name,
                                    arguments: widget.initialArea,
                                  ),
                                  builder:
                                      widget.initialPage ??
                                      (_) => widget
                                          .destinations[widget.initialArea]!
                                          .page(),
                                ),
                            ],
                            onGenerateRoute: (_) => null,
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
