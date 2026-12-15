import 'assets_page.dart';
import 'desktop_layout.dart';
import 'food_page.dart';
import 'services_page.dart';
import 'service_requests_page.dart';
import 'provider_profile_page.dart';
import 'food_orders_page.dart';
import 'restaurant_catalog.dart';
import 'assets_api.dart';
import 'account_page.dart';
import 'account_api.dart';
import 'browser_session.dart';
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kDebugMode, kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart'
    show BrowserContextMenu, Clipboard, ClipboardData;

Future<void> main() async {
  if (kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS)) {
    WidgetsFlutterBinding.ensureInitialized();
    // Let Flutter show Copy next to the text selected with a long press.
    await BrowserContextMenu.disableContextMenu();
  }
  runApp(const ConnectApp());
}

const _assetPreviewEnabled = bool.fromEnvironment('ASSET_PREVIEW');

class ConnectApp extends StatelessWidget {
  const ConnectApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'JAYTRIX Connect',
    debugShowCheckedModeBanner: false,
    theme: kIsWeb
        ? connectWebTheme()
        : ThemeData(
            colorSchemeSeed: const Color(0xff1178ed),
            useMaterial3: true,
          ),
    home:
        (kDebugMode || _assetPreviewEnabled) &&
            Uri.base.queryParameters['preview'] == 'assets'
        ? HomePage(
            name: 'Jemsi Pallangyo',
            token: 'asset-preview-token',
            memberId: 'asset-preview-member',
            initialArea: HomeArea.assets,
            initialPage: (_) => const AssetsMarketEntry(
              previewMode: true,
              displayName: 'Jemsi Pallangyo',
            ),
          )
        : const WelcomePage(),
  );
}

Widget _foodMarket(String token) => MarketsPage(
  title: 'Food delivery',
  openMarket: (market) => FoodPage(market: market, token: token),
);
Widget _serviceMarket(String token, [String category = '']) => MarketsPage(
  title: 'Services',
  openMarket: (market) =>
      ServicesPage(market: market, token: token, initialCategory: category),
);

class WelcomePage extends StatefulWidget {
  const WelcomePage({super.key});

  @override
  State<WelcomePage> createState() => _WelcomePageState();
}

class _WelcomePageState extends State<WelcomePage> {
  bool restoring = kIsWeb;

  @override
  void initState() {
    super.initState();
    if (kIsWeb) restoreSession();
  }

  Future<void> restoreSession() async {
    final saved = loadBrowserSession();
    final refreshToken = saved?['refreshToken'];
    if (refreshToken == null || refreshToken.isEmpty) {
      if (mounted) setState(() => restoring = false);
      return;
    }
    final area = HomeArea.values
        .where((value) => value.name == loadBrowserArea())
        .firstOrNull;
    try {
      final auth = await refreshIdentityToken(refreshToken);
      final profile = await openProfile(auth.token);
      final session = (
        name: profile.name,
        token: auth.token,
        refreshToken: auth.refreshToken,
        memberId: profile.memberId,
      );
      saveBrowserSession({
        'refreshToken': auth.refreshToken,
        'token': auth.token,
        'name': profile.name,
        'memberId': profile.memberId,
      });
      if (!mounted) return;
      final navigator = Navigator.of(context);
      navigator.pushReplacement(
        memberHome(navigator, session, initialArea: area),
      );
    } catch (_) {
      final token = saved?['token'];
      final name = saved?['name'];
      final memberId = saved?['memberId'];
      if (mounted && token != null && name != null && memberId != null) {
        final navigator = Navigator.of(context);
        navigator.pushReplacement(
          memberHome(navigator, (
            name: name,
            token: token,
            refreshToken: refreshToken,
            memberId: memberId,
          ), initialArea: area),
        );
      } else {
        clearBrowserSession();
        if (mounted) setState(() => restoring = false);
      }
    }
  }

  MaterialPageRoute<void> memberHome(
    NavigatorState navigator,
    MemberSession session, {
    HomeArea? initialArea,
    WidgetBuilder? initialPage,
  }) => MaterialPageRoute(
    builder: (_) => PopScope(
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) clearConversationDrafts(navigator, session.token);
      },
      child: HomePage(
        name: session.name,
        token: session.token,
        memberId: session.memberId,
        initialArea: initialArea,
        initialPage: initialPage,
      ),
    ),
  );

  Future<void> openAccount(
    BuildContext context,
    bool register, {
    HomeArea? area,
    Widget Function(String)? afterSignIn,
  }) async {
    final session = await AccountPage.open(context, register: register);
    if (session == null || !context.mounted) return;
    final navigator = Navigator.of(context);
    navigator.push(
      memberHome(
        navigator,
        session,
        initialArea: area,
        initialPage: afterSignIn == null
            ? null
            : (_) => afterSignIn(session.token),
      ),
    );
  }

  Future<void> browse(
    BuildContext context, [
    String? category,
    String query = '',
  ]) async {
    final navigator = Navigator.of(context);
    MemberSession? session;
    await navigator.push<void>(
      MaterialPageRoute(
        builder: (_) => AssetsMarketEntry(
          token: session?.token,
          memberId: session?.memberId,
          displayName: session?.name,
          onSignedIn: (member) => session = member,
          initialCategory: category,
          initialQuery: query,
        ),
      ),
    );
    final member = session;
    if (context.mounted && member != null) {
      navigator.push(memberHome(navigator, member));
    }
  }

  @override
  Widget build(BuildContext context) {
    if (restoring) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    return isDesktop(context)
        ? DesktopWelcome(
            onAccount: (register) => openAccount(context, register),
            onFood: () => openAccount(
              context,
              false,
              area: HomeArea.food,
              afterSignIn: _foodMarket,
            ),
            onServices: (category) => openAccount(
              context,
              false,
              area: HomeArea.services,
              afterSignIn: (token) => _serviceMarket(token, category),
            ),
            onOrders: () => openAccount(
              context,
              false,
              area: HomeArea.orders,
              afterSignIn: (token) => FoodOrdersPage(token: token),
            ),
            onMessages: () => openAccount(
              context,
              false,
              area: HomeArea.messages,
              afterSignIn: (token) =>
                  ConversationInboxPage.marketplace(token: token),
            ),
            onBrowse: (category, query) => browse(context, category, query),
          )
        : Scaffold(
            backgroundColor: const Color(0xff071b39),
            body: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 540),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Image.asset(
                      'assets/dar-salaam-phone-background.jpg',
                      fit: BoxFit.cover,
                    ),
                    const DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [Color(0x22071b39), Color(0xf7071b39)],
                        ),
                      ),
                    ),
                    SafeArea(
                      child: Padding(
                        padding: const EdgeInsets.all(28),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Spacer(),
                            ClipOval(
                              child: Image.asset(
                                'assets/jaytrix-official-icon.png',
                                width: 60,
                                height: 60,
                              ),
                            ),
                            const SizedBox(height: 16),
                            const Text(
                              'JAYTRIX Connect',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 32,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 8),
                            const Text(
                              'Find homes, food, services and people near you.',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 17,
                              ),
                            ),
                            const SizedBox(height: 28),
                            for (final register in [true, false])
                              SizedBox(
                                width: double.infinity,
                                child: Padding(
                                  padding: const EdgeInsets.only(bottom: 6),
                                  child: FilledButton(
                                    style: register
                                        ? null
                                        : FilledButton.styleFrom(
                                            backgroundColor: const Color(
                                              0xff173657,
                                            ),
                                          ),
                                    onPressed: () =>
                                        openAccount(context, register),
                                    child: Text(
                                      register ? 'Create account' : 'Sign in',
                                    ),
                                  ),
                                ),
                              ),
                            TextButton(
                              style: TextButton.styleFrom(
                                foregroundColor: Colors.white,
                              ),
                              onPressed: () => browse(context),
                              child: const Text('Browse assets by market'),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
  }
}

class HomePage extends StatefulWidget {
  const HomePage({
    super.key,
    required this.name,
    required this.token,
    this.memberId,
    this.initialArea,
    this.initialPage,
  });
  final String name;
  final String token;
  final String? memberId;
  final HomeArea? initialArea;
  final WidgetBuilder? initialPage;
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  bool workspaceOpened = false;
  String get token => widget.token;
  String get name => widget.name;
  String? get memberId => widget.memberId;

  @override
  Widget build(BuildContext context) {
    final destinations = <HomeArea, HomeDestination>{
      HomeArea.food: HomeDestination(
        'Food',
        Icons.restaurant_outlined,
        () => _foodMarket(token),
        description: 'Browse restaurants and menus',
      ),
      HomeArea.orders: HomeDestination(
        'My food orders',
        Icons.receipt_long_outlined,
        () => FoodOrdersPage(token: token),
      ),
      HomeArea.incoming: HomeDestination(
        'Restaurant orders',
        Icons.storefront_outlined,
        () => FoodOrdersPage(token: token, incoming: true),
      ),
      HomeArea.assets: HomeDestination(
        'Browse assets',
        Icons.public,
        () => AssetsMarketEntry(
          token: token,
          memberId: memberId,
          displayName: name,
        ),
        description: 'Homes, rooms, land and cars',
      ),
      HomeArea.listings: HomeDestination(
        'My listings',
        Icons.inventory_2_outlined,
        () => AssetsPage.mine(token: token),
      ),
      HomeArea.restaurants: HomeDestination(
        'My restaurants',
        Icons.store_outlined,
        () => RestaurantCatalog(token: token),
      ),
      HomeArea.services: HomeDestination(
        'Services',
        Icons.home_repair_service_outlined,
        () => _serviceMarket(token),
        description: 'Find a service provider',
      ),
      HomeArea.requests: HomeDestination(
        'Service requests',
        Icons.event_note_outlined,
        () => ServiceRequestsPage(token: token),
      ),
      HomeArea.serviceInbox: HomeDestination(
        'Service inbox',
        Icons.forum_outlined,
        () => ConversationInboxPage.services(token: token),
        description: 'Messages about your service requests',
      ),
      HomeArea.provider: HomeDestination(
        'My provider profile',
        Icons.badge_outlined,
        () => ProviderProfilePage(token: token),
        description: 'Manage coverage, prices and availability',
      ),
    };
    if (kIsWeb ||
        isDesktop(context) ||
        workspaceOpened ||
        widget.initialPage != null) {
      workspaceOpened = true;
      destinations.addAll({
        HomeArea.profile: HomeDestination(
          'Profile',
          Icons.account_circle,
          () => _MemberAccountPage(
            area: HomeArea.profile,
            name: name,
            destinations: destinations,
          ),
        ),
        HomeArea.settings: HomeDestination(
          'Settings',
          Icons.settings,
          () => _MemberAccountPage(
            area: HomeArea.settings,
            name: name,
            destinations: destinations,
          ),
        ),
        HomeArea.help: HomeDestination(
          'Help & Support',
          Icons.help,
          () => _MemberAccountPage(
            area: HomeArea.help,
            name: name,
            destinations: destinations,
          ),
        ),
        HomeArea.messages: HomeDestination(
          'Messages',
          Icons.forum_outlined,
          () => ConversationInboxPage.marketplace(token: token),
        ),
        HomeArea.notifications: HomeDestination(
          'Notifications',
          Icons.notifications_outlined,
          () => NotificationsPage(token: token),
        ),
      });
      void signOut() {
        clearBrowserSession();
        Navigator.of(context).popUntil((route) => route.isFirst);
      }

      return MemberWorkspace(
        key: ValueKey(token),
        token: token,
        destinations: destinations,
        initialArea: widget.initialArea,
        initialPage: widget.initialPage,
        onSignOut: signOut,
        dashboard: (inner) => DesktopHome(
          token: token,
          name: name,
          destinations: destinations,
          notifications: HomeInboxEntry.notifications(token: token),
          onMessages: () => destinations[HomeArea.messages]!.open(
            inner,
            section: HomeArea.messages,
          ),
          onNotifications: () => destinations[HomeArea.notifications]!.open(
            inner,
            section: HomeArea.notifications,
          ),
          onService: (category) => Navigator.of(inner).push(
            MaterialPageRoute(
              settings: const RouteSettings(arguments: HomeArea.services),
              builder: (_) => _serviceMarket(token, category),
            ),
          ),
          onSignOut: signOut,
          onSearch: (query) => Navigator.of(inner).push(
            MaterialPageRoute(
              settings: const RouteSettings(arguments: HomeArea.assets),
              builder: (_) => AssetsMarketEntry(
                token: token,
                memberId: memberId,
                displayName: name,
                initialQuery: query,
              ),
            ),
          ),
        ),
      );
    }
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: const Text('Home'),
        actions: [
          HomeInboxEntry.notifications(token: token),
          TextButton(
            onPressed: () =>
                Navigator.of(context).popUntil((route) => route.isFirst),
            child: const Text('Sign out'),
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: ListView(
              padding: const EdgeInsets.all(24),
              children: [
                Text(
                  'Welcome, $name',
                  style: Theme.of(context).textTheme.headlineMedium,
                ),
                const SizedBox(height: 24),
                HomeInboxEntry.messages(token: token),
                for (final item in destinations.values) item.tile(context),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MemberAccountPage extends StatelessWidget {
  const _MemberAccountPage({
    required this.area,
    required this.name,
    required this.destinations,
  });
  final HomeArea area;
  final String name;
  final Map<HomeArea, HomeDestination> destinations;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    Widget entry(HomeArea target) {
      final destination = destinations[target]!;
      return ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 3),
        leading: DecoratedBox(
          decoration: BoxDecoration(
            color: const Color(0xffedf4ff),
            borderRadius: BorderRadius.circular(12),
          ),
          child: SizedBox(
            width: 46,
            height: 46,
            child: Icon(destination.icon, color: const Color(0xff075ce5)),
          ),
        ),
        title: Text(
          destination.title,
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
        subtitle: Text(switch (target) {
          HomeArea.listings => 'Manage your listings and enquiries',
          HomeArea.orders => 'Track your orders and delivery updates',
          HomeArea.restaurants => 'Manage your restaurant and menu',
          HomeArea.incoming => 'Review orders from your customers',
          HomeArea.requests => 'Review services you have booked',
          HomeArea.serviceInbox => 'Manage requests from customers',
          HomeArea.provider => 'Update your professional profile',
          _ => 'Open ${destination.title.toLowerCase()}',
        }),
        trailing: const Icon(Icons.arrow_forward_ios_rounded, size: 16),
        onTap: () => destination.open(context, section: target),
      );
    }

    Widget profileOverview() => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Card(
          margin: EdgeInsets.zero,
          clipBehavior: Clip.antiAlias,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                height: 152,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Image.asset(
                      'assets/dashboard/profile-overview.webp',
                      fit: BoxFit.cover,
                      excludeFromSemantics: true,
                    ),
                    const DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [Color(0x00031842), Color(0xdd031842)],
                        ),
                      ),
                    ),
                    const Positioned(
                      left: 22,
                      bottom: 18,
                      child: Text(
                        'Your profile',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 25,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(20),
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  runSpacing: 14,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        CircleAvatar(
                          radius: 32,
                          backgroundColor: const Color(0xffeaf2ff),
                          foregroundColor: const Color(0xff075ce5),
                          child: Text(
                            name.trim().isEmpty
                                ? 'J'
                                : name.trim().characters.first.toUpperCase(),
                            style: const TextStyle(
                              fontSize: 23,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        const SizedBox(width: 14),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            ConstrainedBox(
                              constraints: BoxConstraints(
                                maxWidth:
                                    (MediaQuery.sizeOf(context).width - 145)
                                        .clamp(160.0, 360.0)
                                        .toDouble(),
                              ),
                              child: Text(
                                name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Color(0xff09224a),
                                  fontSize: 19,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                            const SizedBox(height: 3),
                            const Text(
                              'JAYTRIX Connect member',
                              style: TextStyle(
                                color: Color(0xff526580),
                                fontSize: 15,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    OutlinedButton.icon(
                      onPressed: () => destinations[HomeArea.settings]!.open(
                        context,
                        section: HomeArea.settings,
                      ),
                      icon: const Icon(Icons.settings_outlined, size: 19),
                      label: const Text('Account settings'),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        Text(
          'Your Connect activity',
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w800,
            color: const Color(0xff09224a),
          ),
        ),
        const SizedBox(height: 5),
        const Text(
          'Manage listings, food orders and professional services from here.',
          style: TextStyle(color: Color(0xff526580), fontSize: 15),
        ),
        const SizedBox(height: 16),
        LayoutBuilder(
          builder: (context, box) {
            const gap = 14.0;
            final columns = box.maxWidth >= 880
                ? 3
                : box.maxWidth >= 560
                ? 2
                : 1;
            final cellWidth = (box.maxWidth - gap * (columns - 1)) / columns;
            final groups = [
              ('Assets', Icons.inventory_2_outlined, [HomeArea.listings]),
              (
                'Food delivery',
                Icons.restaurant_outlined,
                [HomeArea.orders, HomeArea.restaurants, HomeArea.incoming],
              ),
              (
                'Services',
                Icons.home_repair_service_outlined,
                [HomeArea.requests, HomeArea.serviceInbox, HomeArea.provider],
              ),
            ];
            return Wrap(
              spacing: gap,
              runSpacing: gap,
              children: [
                for (final (title, icon, links) in groups)
                  SizedBox(
                    width: cellWidth,
                    child: Card(
                      margin: EdgeInsets.zero,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Padding(
                            padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
                            child: Row(
                              children: [
                                Icon(icon, color: const Color(0xff075ce5)),
                                const SizedBox(width: 9),
                                Text(
                                  title,
                                  style: const TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w800,
                                    color: Color(0xff09224a),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          for (final target in links) entry(target),
                          const SizedBox(height: 6),
                        ],
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );

    Widget settingsOverview() {
      Widget panel({
        required String title,
        required String subtitle,
        required IconData icon,
        required Widget child,
      }) => Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: const Color(0xffe5edf8)),
          boxShadow: const [
            BoxShadow(
              color: Color(0x100a3678),
              blurRadius: 16,
              offset: Offset(0, 5),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(icon, color: const Color(0xff0968ef), size: 29),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          color: Color(0xff09265b),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        style: const TextStyle(
                          fontSize: 14,
                          color: Color(0xff285794),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            child,
          ],
        ),
      );

      Widget infoRow(IconData icon, String label, String value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 9),
        child: Row(
          children: [
            Icon(icon, color: const Color(0xff0968ef), size: 21),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                label,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: Color(0xff102a5b),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Flexible(
              child: Text(
                value,
                textAlign: TextAlign.end,
                style: const TextStyle(fontSize: 14, color: Color(0xff285794)),
              ),
            ),
          ],
        ),
      );

      Widget preferenceRow({
        required IconData icon,
        required String title,
        required String value,
        VoidCallback? onTap,
      }) => ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 4),
        leading: Icon(icon, color: const Color(0xff0968ef), size: 25),
        title: Text(
          title,
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: Color(0xff102a5b),
          ),
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              value,
              style: const TextStyle(fontSize: 14, color: Color(0xff285794)),
            ),
            if (onTap != null) ...[
              const SizedBox(width: 4),
              const Icon(Icons.chevron_right_rounded, color: Color(0xff0968ef)),
            ],
          ],
        ),
        onTap: onTap,
      );

      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Row(
            children: [
              Icon(Icons.settings_rounded, size: 33, color: Color(0xff0968ef)),
              SizedBox(width: 12),
              Text(
                'Settings',
                style: TextStyle(
                  fontSize: 30,
                  fontWeight: FontWeight.w800,
                  color: Color(0xff09265b),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          LayoutBuilder(
            builder: (context, box) {
              final wide = box.maxWidth >= 1000;
              final account = panel(
                title: 'Account Settings',
                subtitle: 'Manage your account information',
                icon: Icons.account_circle_outlined,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        CircleAvatar(
                          radius: 48,
                          backgroundColor: const Color(0xffeaf2ff),
                          child: Text(
                            name.trim().isEmpty
                                ? 'J'
                                : name.trim().characters.first.toUpperCase(),
                            style: const TextStyle(
                              fontSize: 34,
                              fontWeight: FontWeight.w800,
                              color: Color(0xff0968ef),
                            ),
                          ),
                        ),
                        const SizedBox(width: 17),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 21,
                                  fontWeight: FontWeight.w800,
                                  color: Color(0xff09265b),
                                ),
                              ),
                              const SizedBox(height: 4),
                              const Text(
                                'JAYTRIX Connect member',
                                style: TextStyle(
                                  fontSize: 15,
                                  color: Color(0xff285794),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        OutlinedButton.icon(
                          onPressed: () => destinations[HomeArea.profile]!.open(
                            context,
                            section: HomeArea.profile,
                          ),
                          icon: const Icon(Icons.edit_outlined, size: 18),
                          label: const Text('View Profile'),
                        ),
                      ],
                    ),
                    const Divider(height: 24),
                    infoRow(Icons.person_outline_rounded, 'Full Name', name),
                    infoRow(
                      Icons.verified_user_outlined,
                      'Account Type',
                      'Member',
                    ),
                    infoRow(
                      Icons.email_outlined,
                      'Email Address',
                      'Managed by sign-in provider',
                    ),
                    infoRow(
                      Icons.location_on_outlined,
                      'Location',
                      'Detected when choosing a market',
                    ),
                  ],
                ),
              );
              final security = panel(
                title: 'Security Settings',
                subtitle: 'Keep your account secure',
                icon: Icons.shield_outlined,
                child: Column(
                  children: [
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(
                        Icons.lock_outline_rounded,
                        color: Color(0xff0968ef),
                        size: 25,
                      ),
                      title: const Text(
                        'Change Password',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      trailing: const Icon(
                        Icons.chevron_right_rounded,
                        color: Color(0xff0968ef),
                      ),
                      onTap: () => showAccountPasswordReset(context),
                    ),
                    const Divider(height: 1),
                    const ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(
                        Icons.verified_user_rounded,
                        color: Color(0xff18a96b),
                        size: 25,
                      ),
                      title: Text(
                        'Secure sign-in',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      subtitle: Text('Your account uses secure authentication'),
                    ),
                  ],
                ),
              );
              final preferences = panel(
                title: 'Preferences',
                subtitle: 'Customize your experience',
                icon: Icons.tune_rounded,
                child: Column(
                  children: [
                    preferenceRow(
                      icon: Icons.language_rounded,
                      title: 'Language',
                      value: 'English',
                    ),
                    const Divider(height: 1),
                    preferenceRow(
                      icon: Icons.dark_mode_outlined,
                      title: 'Theme Mode',
                      value: 'Light',
                    ),
                    const Divider(height: 1),
                    preferenceRow(
                      icon: Icons.notifications_active_outlined,
                      title: 'Notifications',
                      value: 'Manage',
                      onTap: () => destinations[HomeArea.notifications]!.open(
                        context,
                        section: HomeArea.notifications,
                      ),
                    ),
                  ],
                ),
              );
              final system = panel(
                title: 'System Information',
                subtitle: 'Your account details',
                icon: Icons.info_outline_rounded,
                child: Column(
                  children: [
                    infoRow(
                      Icons.verified_outlined,
                      'Account Status',
                      'Active',
                    ),
                    infoRow(Icons.web_rounded, 'Session', 'This device'),
                    infoRow(
                      Icons.devices_rounded,
                      'Device',
                      kIsWeb ? 'Web browser' : defaultTargetPlatform.name,
                    ),
                  ],
                ),
              );
              if (!wide) {
                return Column(
                  children: [
                    account,
                    const SizedBox(height: 16),
                    security,
                    const SizedBox(height: 16),
                    preferences,
                    const SizedBox(height: 16),
                    system,
                  ],
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    flex: 6,
                    child: Column(
                      children: [account, const SizedBox(height: 16), security],
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    flex: 5,
                    child: Column(
                      children: [
                        preferences,
                        const SizedBox(height: 16),
                        system,
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
        ],
      );
    }

    Widget helpOverview() {
      const faqs = <(String, String, HomeArea)>[
        (
          'How can I create an account?',
          'Choose Sign in, then create an account using your name, email address and a secure password.',
          HomeArea.profile,
        ),
        (
          'How do I place an order?',
          'Choose your delivery market, open a restaurant, add dishes to your basket and enter your delivery details.',
          HomeArea.food,
        ),
        (
          'How can I track my order?',
          'Open Food Delivery and choose Past Orders to see an order’s latest status and delivery updates.',
          HomeArea.orders,
        ),
        (
          'How do I connect with other users?',
          'Open Messages to continue a conversation with a seller, service provider or another member.',
          HomeArea.messages,
        ),
        (
          'Is my data safe and secure?',
          'Use a unique password and keep your sign-in details private. Account security options are available in Settings.',
          HomeArea.settings,
        ),
        (
          'How do I update my profile?',
          'Open your Profile page to review your account details and manage your activity.',
          HomeArea.profile,
        ),
      ];

      Widget contactAction({
        required IconData icon,
        required String title,
        required String subtitle,
        required VoidCallback onTap,
      }) => Card(
        margin: EdgeInsets.zero,
        color: const Color(0xfff3f7ff),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(17),
          side: const BorderSide(color: Color(0xffe2ebfb)),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(17),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(17),
            child: Row(
              children: [
                Icon(icon, color: const Color(0xff0968ef), size: 34),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                          color: Color(0xff09265b),
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        subtitle,
                        style: const TextStyle(
                          fontSize: 14,
                          color: Color(0xff285794),
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(
                  Icons.chevron_right_rounded,
                  color: Color(0xff0968ef),
                  size: 23,
                ),
              ],
            ),
          ),
        ),
      );

      Future<void> copySupportDetail(String value, String label) async {
        await Clipboard.setData(ClipboardData(text: value));
        if (context.mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text('$label copied')));
        }
      }

      Widget panel({
        required String title,
        required IconData icon,
        required Widget child,
      }) => Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: const Color(0xffe6edf8)),
          boxShadow: const [
            BoxShadow(
              color: Color(0x100b377c),
              blurRadius: 16,
              offset: Offset(0, 5),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(icon, color: const Color(0xff0968ef), size: 30),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    title,
                    style: const TextStyle(
                      fontSize: 21,
                      fontWeight: FontWeight.w800,
                      color: Color(0xff09265b),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            child,
          ],
        ),
      );

      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 58,
                height: 58,
                decoration: const BoxDecoration(
                  color: Color(0xff0968ef),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.help_outline_rounded,
                  color: Colors.white,
                  size: 38,
                ),
              ),
              const SizedBox(width: 16),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Help & Support',
                      style: TextStyle(
                        fontSize: 30,
                        fontWeight: FontWeight.w800,
                        color: Color(0xff09265b),
                      ),
                    ),
                    SizedBox(height: 3),
                    Text(
                      'We’re here to help you anytime',
                      style: TextStyle(fontSize: 17, color: Color(0xff285794)),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          LayoutBuilder(
            builder: (context, box) {
              final wide = box.maxWidth >= 980;
              final faqPanel = panel(
                title: 'Frequently Asked Questions',
                icon: Icons.menu_book_rounded,
                child: Column(
                  children: [
                    for (final (question, answer, target) in faqs)
                      Card(
                        margin: const EdgeInsets.only(bottom: 8),
                        color: const Color(0xfff5f8fe),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(13),
                          side: const BorderSide(color: Color(0xffe4edfb)),
                        ),
                        child: ExpansionTile(
                          leading: const CircleAvatar(
                            radius: 15,
                            backgroundColor: Color(0xff0968ef),
                            child: Text(
                              'Q',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 14,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          title: Text(
                            question,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: Color(0xff102a5b),
                            ),
                          ),
                          children: [
                            Padding(
                              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                              child: Align(
                                alignment: Alignment.centerLeft,
                                child: Text(
                                  answer,
                                  style: const TextStyle(
                                    fontSize: 14,
                                    height: 1.4,
                                    color: Color(0xff455a78),
                                  ),
                                ),
                              ),
                            ),
                            Align(
                              alignment: Alignment.centerLeft,
                              child: entry(target),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              );
              final supportPanel = panel(
                title: 'Get Support',
                icon: Icons.support_agent_rounded,
                child: LayoutBuilder(
                  builder: (context, inner) {
                    final columns = inner.maxWidth > 470 ? 2 : 1;
                    final width =
                        (inner.maxWidth - (columns - 1) * 12) / columns;
                    return Wrap(
                      spacing: 12,
                      runSpacing: 12,
                      children: [
                        SizedBox(
                          width: width,
                          child: contactAction(
                            icon: Icons.forum_rounded,
                            title: 'Live Chat',
                            subtitle: 'Chat with our support team',
                            onTap: () => destinations[HomeArea.messages]!.open(
                              context,
                              section: HomeArea.messages,
                            ),
                          ),
                        ),
                        SizedBox(
                          width: width,
                          child: contactAction(
                            icon: Icons.email_rounded,
                            title: 'Send Email',
                            subtitle: 'Tap to copy support email',
                            onTap: () => copySupportDetail(
                              'jemsifredrick4@gmail.com',
                              'Support email',
                            ),
                          ),
                        ),
                        SizedBox(
                          width: width,
                          child: contactAction(
                            icon: Icons.call_rounded,
                            title: 'Call Us',
                            subtitle: '+255 683 186 987',
                            onTap: () => copySupportDetail(
                              '+255 683 186 987',
                              'Support number',
                            ),
                          ),
                        ),
                        SizedBox(
                          width: width,
                          child: contactAction(
                            icon: Icons.confirmation_number_rounded,
                            title: 'Open Ticket',
                            subtitle: 'Create a support ticket',
                            onTap: () => destinations[HomeArea.messages]!.open(
                              context,
                              section: HomeArea.messages,
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              );
              return Column(
                children: [
                  if (wide)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(flex: 6, child: faqPanel),
                        const SizedBox(width: 16),
                        Expanded(flex: 4, child: supportPanel),
                      ],
                    )
                  else ...[
                    faqPanel,
                    const SizedBox(height: 16),
                    supportPanel,
                  ],
                  const SizedBox(height: 16),
                  if (wide)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(
                          flex: 5,
                          child: panel(
                            title: 'Contact Information',
                            icon: Icons.info_rounded,
                            child: const Column(
                              children: [
                                _HelpContactRow(
                                  icon: Icons.call_rounded,
                                  label: 'Phone Number',
                                  value: '+255 683 186 987',
                                ),
                                _HelpContactRow(
                                  icon: Icons.email_rounded,
                                  label: 'Email Address',
                                  value: 'jemsifredrick4@gmail.com',
                                ),
                                _HelpContactRow(
                                  icon: Icons.location_on_rounded,
                                  label: 'Our Office',
                                  value: 'Dar es Salaam, Tanzania',
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          flex: 7,
                          child: Container(
                            padding: const EdgeInsets.all(22),
                            decoration: BoxDecoration(
                              color: const Color(0xfff1f6ff),
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(
                                color: const Color(0xffe2ebfb),
                              ),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      const Row(
                                        children: [
                                          Icon(
                                            Icons.lightbulb_rounded,
                                            color: Color(0xff0968ef),
                                            size: 30,
                                          ),
                                          SizedBox(width: 10),
                                          Expanded(
                                            child: Text(
                                              'Need More Help?',
                                              style: TextStyle(
                                                fontSize: 21,
                                                fontWeight: FontWeight.w800,
                                                color: Color(0xff09265b),
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 12),
                                      const Text(
                                        'If you didn’t find what you’re looking for, feel free to reach out to our team.',
                                        style: TextStyle(
                                          fontSize: 16,
                                          height: 1.4,
                                          color: Color(0xff102a5b),
                                        ),
                                      ),
                                      const SizedBox(height: 16),
                                      FilledButton.icon(
                                        onPressed: () =>
                                            destinations[HomeArea.messages]!
                                                .open(
                                                  context,
                                                  section: HomeArea.messages,
                                                ),
                                        icon: const Icon(
                                          Icons.headset_mic_rounded,
                                        ),
                                        label: const Text(
                                          'Contact Support Now',
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 16),
                                SizedBox(
                                  width: 160,
                                  height: 130,
                                  child: Stack(
                                    alignment: Alignment.center,
                                    children: [
                                      Container(
                                        width: 138,
                                        height: 92,
                                        decoration: BoxDecoration(
                                          color: const Color(0xffdceaff),
                                          borderRadius: BorderRadius.circular(
                                            18,
                                          ),
                                        ),
                                        child: const Icon(
                                          Icons.laptop_mac_rounded,
                                          color: Color(0xff075ce5),
                                          size: 72,
                                        ),
                                      ),
                                      const Positioned(
                                        top: 0,
                                        right: 0,
                                        child: CircleAvatar(
                                          radius: 25,
                                          backgroundColor: Color(0xff0968ef),
                                          child: Icon(
                                            Icons.question_mark_rounded,
                                            color: Colors.white,
                                            size: 31,
                                          ),
                                        ),
                                      ),
                                      const Positioned(
                                        left: 0,
                                        bottom: 2,
                                        child: CircleAvatar(
                                          radius: 20,
                                          backgroundColor: Colors.white,
                                          child: Icon(
                                            Icons.chat_bubble_rounded,
                                            color: Color(0xff0968ef),
                                            size: 23,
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
                      ],
                    )
                  else
                    Column(
                      children: [
                        panel(
                          title: 'Contact Information',
                          icon: Icons.info_rounded,
                          child: const Column(
                            children: [
                              _HelpContactRow(
                                icon: Icons.call_rounded,
                                label: 'Phone Number',
                                value: '+255 683 186 987',
                              ),
                              _HelpContactRow(
                                icon: Icons.email_rounded,
                                label: 'Email Address',
                                value: 'jemsifredrick4@gmail.com',
                              ),
                              _HelpContactRow(
                                icon: Icons.location_on_rounded,
                                label: 'Our Office',
                                value: 'Dar es Salaam, Tanzania',
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),
                        FilledButton.icon(
                          onPressed: () => destinations[HomeArea.messages]!
                              .open(context, section: HomeArea.messages),
                          icon: const Icon(Icons.headset_mic_rounded),
                          label: const Text('Contact Support Now'),
                        ),
                      ],
                    ),
                ],
              );
            },
          ),
        ],
      );
    }

    return Scaffold(
      appBar: connectPageBar(context, title: Text(destinations[area]!.title)),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth:
                  area == HomeArea.help || area == HomeArea.settings
                  ? 1480
                  : 1080,
            ),
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                if (area == HomeArea.profile) ...[
                  profileOverview(),
                ] else if (area == HomeArea.settings) ...[
                  settingsOverview(),
                ] else if (area == HomeArea.help) ...[
                  helpOverview(),
                ] else
                  for (final (question, answer, target) in const [
                    (
                      'How do I track a food order?',
                      'Open your orders and select one to see its latest status.',
                      HomeArea.orders,
                    ),
                    (
                      'How do I check a service visit?',
                      'Open your service requests and choose the job to see its visit time and messages.',
                      HomeArea.requests,
                    ),
                    (
                      'How do I contact a seller?',
                      'Choose a conversation in Messages to continue discussing a listing.',
                      HomeArea.messages,
                    ),
                  ])
                    Card(
                      child: ExpansionTile(
                        title: Text(question),
                        children: [
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            child: Text(answer),
                          ),
                          entry(target),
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

class _HelpContactRow extends StatelessWidget {
  const _HelpContactRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label, value;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 9),
    child: Row(
      children: [
        Icon(icon, color: const Color(0xff0968ef), size: 23),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            label,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: Color(0xff102a5b),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Flexible(
          child: SelectableText(
            value,
            textAlign: TextAlign.end,
            style: const TextStyle(fontSize: 14, color: Color(0xff164eaa)),
          ),
        ),
      ],
    ),
  );
}

class MarketsPage extends StatefulWidget {
  const MarketsPage({super.key, this.openMarket, this.title = 'Marketplace'});
  final Widget Function(Market)? openMarket;
  final String title;
  @override
  State<MarketsPage> createState() => _MarketsPageState();
}

class _MarketsPageState extends State<MarketsPage> {
  late Future<List<Market>> markets = fetchMarkets();
  final search = TextEditingController();

  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: connectPageBar(
        context,
        title: Text(widget.title),
        waterfront: true,
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1040),
            child: ListView(
              padding: EdgeInsets.all(isDesktop(context) ? 32 : 20),
              children: [
                Text('Choose a market', style: theme.textTheme.headlineMedium),
                const SizedBox(height: 20),
                FutureBuilder<List<Market>>(
                  future: markets,
                  builder: (context, snapshot) {
                    if (snapshot.connectionState != ConnectionState.done) {
                      return const LinearProgressIndicator();
                    }
                    if (snapshot.hasError) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Could not load available markets.'),
                          TextButton(
                            onPressed: () => setState(() {
                              markets = fetchMarkets();
                            }),
                            child: const Text('Try again'),
                          ),
                        ],
                      );
                    }
                    final items = snapshot.requireData;
                    if (items.isEmpty) {
                      return const Text('No markets available yet.');
                    }
                    final query = search.text.trim().toLowerCase();
                    final matches = items.where(
                      (market) =>
                          market.name.toLowerCase().contains(query) ||
                          market.code.toLowerCase() == query,
                    );
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (items.length > 1) ...[
                          TextField(
                            controller: search,
                            onChanged: (_) => setState(() {}),
                            decoration: InputDecoration(
                              labelText: 'Search markets',
                              prefixIcon: const Icon(Icons.search),
                              suffixIcon: search.text.isEmpty
                                  ? null
                                  : IconButton(
                                      tooltip: 'Clear search',
                                      icon: const Icon(Icons.close),
                                      onPressed: () => setState(search.clear),
                                    ),
                              border: const OutlineInputBorder(
                                borderRadius: BorderRadius.all(
                                  Radius.circular(16),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),
                        ],
                        if (matches.isEmpty)
                          const Text('No markets match your search.')
                        else
                          MarketplaceCards(
                            children: [
                              for (final market in matches)
                                Card(
                                  clipBehavior: Clip.antiAlias,
                                  child: ListTile(
                                    contentPadding: const EdgeInsets.symmetric(
                                      horizontal: 20,
                                      vertical: 10,
                                    ),
                                    leading: CircleAvatar(
                                      backgroundColor:
                                          theme.colorScheme.primaryContainer,
                                      child: Icon(
                                        Icons.public,
                                        color: theme.colorScheme.primary,
                                      ),
                                    ),
                                    title: Text(
                                      market.name,
                                      style: theme.textTheme.titleLarge,
                                    ),
                                    subtitle: Text(
                                      'Prices in ${market.currency}',
                                    ),
                                    trailing: const Icon(Icons.chevron_right),
                                    onTap: () => Navigator.of(context).push(
                                      MaterialPageRoute(
                                        builder: (_) =>
                                            widget.openMarket?.call(market) ??
                                            AssetsPage.browse(market: market),
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
