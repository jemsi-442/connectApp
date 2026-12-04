import 'assets_page.dart';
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

  @override
  Widget build(BuildContext context) => Scaffold(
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
                                    backgroundColor: const Color(0xff173657),
                                  ),
                            onPressed: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => AccountPage(
                                  register: register,
                                  homeBuilder: (name, token, memberId) =>
                                      PopScope(
                                        onPopInvokedWithResult: (didPop, _) {
                                          if (didPop) {
                                            clearConversationDrafts(
                                              Navigator.of(context),
                                              token,
                                            );
                                          }
                                        },
                                        child: HomePage(
                                          name: name,
                                          token: token,
                                          memberId: memberId,
                                        ),
                                      ),
                                ),
                              ),
                            ),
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
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute(builder: (_) => const MarketsPage()),
                      ),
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
  Widget build(BuildContext context) => Scaffold(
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
              Card(
                child: ListTile(
                  leading: const Icon(Icons.restaurant_outlined),
                  title: const Text('Food'),
                  subtitle: const Text('Browse restaurants and menus'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => MarketsPage(
                        openMarket: (market) =>
                            FoodPage(market: market, token: token),
                      ),
                    ),
                  ),
                ),
              ),
              Card(
                child: ListTile(
                  leading: const Icon(Icons.receipt_long_outlined),
                  title: const Text('My food orders'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => FoodOrdersPage(token: token),
                    ),
                  ),
                ),
              ),
              Card(
                child: ListTile(
                  leading: const Icon(Icons.storefront_outlined),
                  title: const Text('Restaurant orders'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) =>
                          FoodOrdersPage(token: token, incoming: true),
                    ),
                  ),
                ),
              ),
              Card(
                child: ListTile(
                  leading: const Icon(Icons.public),
                  title: const Text('Browse assets'),
                  subtitle: const Text('Homes, rooms, land and cars'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => MarketsPage(
                        openMarket: (market) => AssetsPage.browse(
                          market: market,
                          token: token,
                          memberId: memberId,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              Card(
                child: ListTile(
                  leading: const Icon(Icons.inventory_2_outlined),
                  title: const Text('My listings'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => AssetsPage.mine(token: token),
                    ),
                  ),
                ),
              ),
              Card(
                child: ListTile(
                  leading: const Icon(Icons.store_outlined),
                  title: const Text('My restaurants'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => RestaurantCatalog(token: token),
                    ),
                  ),
                ),
              ),
              Card(
                child: ListTile(
                  leading: const Icon(Icons.home_repair_service_outlined),
                  title: const Text('Services'),
                  subtitle: const Text('Find a service provider'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => MarketsPage(
                        openMarket: (market) =>
                            ServicesPage(market: market, token: token),
                      ),
                    ),
                  ),
                ),
              ),
              Card(
                child: ListTile(
                  leading: const Icon(Icons.event_note_outlined),
                  title: const Text('Service requests'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => ServiceRequestsPage(token: token),
                    ),
                  ),
                ),
              ),
              Card(
                child: ListTile(
                  leading: const Icon(Icons.forum_outlined),
                  title: const Text('Service inbox'),
                  subtitle: const Text('Messages about your service requests'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) =>
                          ConversationInboxPage.services(token: token),
                    ),
                  ),
                ),
              ),
              Card(
                child: ListTile(
                  leading: const Icon(Icons.badge_outlined),
                  title: const Text('My provider profile'),
                  subtitle: const Text(
                    'Manage coverage, prices and availability',
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => ProviderProfilePage(token: token),
                    ),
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

class MarketsPage extends StatefulWidget {
  const MarketsPage({super.key, this.openMarket});
  final Widget Function(Market)? openMarket;
  @override
  State<MarketsPage> createState() => _MarketsPageState();
}

class _MarketsPageState extends State<MarketsPage> {
  late Future<List<Market>> markets = fetchMarkets();

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Available markets')),
    body: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 540),
        child: FutureBuilder<List<Market>>(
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
        ),
      ),
    ),
  );
}
