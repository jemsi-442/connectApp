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
import 'package:flutter/material.dart';

void main() => runApp(const ConnectApp());

class ConnectApp extends StatelessWidget {
  const ConnectApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'JAYTRIX Connect',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      colorSchemeSeed: const Color(0xff1178ed),
      useMaterial3: true,
    ),
    home: const WelcomePage(),
  );
}

class WelcomePage extends StatelessWidget {
  const WelcomePage({super.key});

  void openAccount(BuildContext context, bool register) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => AccountPage(
          register: register,
          homeBuilder: (name, token, memberId) => PopScope(
            onPopInvokedWithResult: (didPop, _) {
              if (didPop) {
                clearConversationDrafts(Navigator.of(context), token);
              }
            },
            child: HomePage(name: name, token: token, memberId: memberId),
          ),
        ),
      ),
    );
  }

  void browse(BuildContext context, [String? category]) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => MarketsPage(
          openMarket: (market) =>
              AssetsPage.browse(market: market, initialCategory: category),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => isDesktop(context)
      ? DesktopWelcome(
          onAccount: (register) => openAccount(context, register),
          onBrowse: (category) => browse(context, category),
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
                            style: TextStyle(color: Colors.white, fontSize: 17),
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

class HomePage extends StatelessWidget {
  const HomePage({
    super.key,
    required this.name,
    required this.token,
    this.memberId,
  });
  final String name;
  final String token;
  final String? memberId;
  @override
  Widget build(BuildContext context) {
    final destinations = <HomeDestination>[
      HomeDestination(
        'Food',
        Icons.restaurant_outlined,
        () => MarketsPage(
          openMarket: (market) => FoodPage(market: market, token: token),
        ),
        description: 'Browse restaurants and menus',
        photo: 'assets/food-pasta.jpg',
      ),
      HomeDestination(
        'My food orders',
        Icons.receipt_long_outlined,
        () => FoodOrdersPage(token: token),
      ),
      HomeDestination(
        'Restaurant orders',
        Icons.storefront_outlined,
        () => FoodOrdersPage(token: token, incoming: true),
      ),
      HomeDestination(
        'Browse assets',
        Icons.public,
        () => MarketsPage(
          openMarket: (market) => AssetsPage.browse(
            market: market,
            token: token,
            memberId: memberId,
          ),
        ),
        description: 'Homes, rooms, land and cars',
        photo: 'assets/house-exterior.jpg',
      ),
      HomeDestination(
        'My listings',
        Icons.inventory_2_outlined,
        () => AssetsPage.mine(token: token),
      ),
      HomeDestination(
        'My restaurants',
        Icons.store_outlined,
        () => RestaurantCatalog(token: token),
      ),
      HomeDestination(
        'Services',
        Icons.home_repair_service_outlined,
        () => MarketsPage(
          openMarket: (market) => ServicesPage(market: market, token: token),
        ),
        description: 'Find a service provider',
        photo: 'assets/service-electrician.jpg',
      ),
      HomeDestination(
        'Service requests',
        Icons.event_note_outlined,
        () => ServiceRequestsPage(token: token),
      ),
      HomeDestination(
        'Service inbox',
        Icons.forum_outlined,
        () => ConversationInboxPage.services(token: token),
        description: 'Messages about your service requests',
      ),
      HomeDestination(
        'My provider profile',
        Icons.badge_outlined,
        () => ProviderProfilePage(token: token),
        description: 'Manage coverage, prices and availability',
      ),
    ];
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: isDesktop(context) ? const DesktopBrand() : const Text('Home'),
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
        child: isDesktop(context)
            ? DesktopHome(
                name: name,
                destinations: destinations,
                inbox: HomeInboxEntry.messages(token: token),
              )
            : Center(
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
                      for (final item in destinations) item.tile(context),
                    ],
                  ),
                ),
              ),
      ),
    );
  }
}

class MarketsPage extends StatefulWidget {
  const MarketsPage({super.key, this.openMarket});
  final Widget Function(Market)? openMarket;
  @override
  State<MarketsPage> createState() => _MarketsPageState();
}

class _MarketsPageState extends State<MarketsPage> {
  late Future<List<Market>> markets = fetchMarkets();

  @override
  Widget build(BuildContext context) {
    final selector = FutureBuilder<List<Market>>(
      future: markets,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return Column(
            mainAxisSize: MainAxisSize.min,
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
        if (items.isEmpty) return const Text('No markets available yet.');
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            for (final market in items)
              Card(
                child: ListTile(
                  leading: const Icon(Icons.public),
                  title: Text(market.name),
                  subtitle: Text('Prices in ${market.currency}'),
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
        );
      },
    );
    return Scaffold(
      appBar: AppBar(title: const Text('Available markets')),
      body: SafeArea(
        child: isDesktop(context)
            ? DesktopCitySplit(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Choose a market',
                      style: Theme.of(context).textTheme.headlineMedium,
                    ),
                    const SizedBox(height: 12),
                    Expanded(child: selector),
                  ],
                ),
              )
            : Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 540),
                  child: selector,
                ),
              ),
      ),
    );
  }
}
