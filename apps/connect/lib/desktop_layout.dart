import 'package:flutter/material.dart';

import 'assets_api.dart' show categories;

const _ink = Color(0xff102b40);
const _paper = Color(0xfff6f7f4);
const _accent = Color(0xffb9edbb);
const _city = 'assets/dar-es-salaam-waterfront.jpg';

bool isDesktop(BuildContext context) => MediaQuery.sizeOf(context).width >= 900;

class DesktopBrand extends StatelessWidget {
  const DesktopBrand({super.key});

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      ClipOval(
        child: Image.asset(
          'assets/jaytrix-official-icon.png',
          width: 40,
          height: 40,
        ),
      ),
      const SizedBox(width: 12),
      const Text(
        'JAYTRIX Connect',
        style: TextStyle(
          color: _ink,
          fontSize: 22,
          fontWeight: FontWeight.w800,
          letterSpacing: -.7,
        ),
      ),
    ],
  );
}

class DesktopWelcome extends StatelessWidget {
  const DesktopWelcome({
    super.key,
    required this.onAccount,
    required this.onBrowse,
  });
  final ValueChanged<bool> onAccount;
  final ValueChanged<String?> onBrowse;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: _paper,
    body: SafeArea(
      child: SingleChildScrollView(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1360),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(48, 22, 48, 40),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      const DesktopBrand(),
                      const Spacer(),
                      TextButton(
                        onPressed: () => onAccount(false),
                        child: const Text('Sign in'),
                      ),
                      const SizedBox(width: 14),
                      FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: _ink,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 26,
                            vertical: 18,
                          ),
                        ),
                        onPressed: () => onAccount(true),
                        child: const Text('Create account'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(30),
                    child: Stack(
                      children: [
                        Positioned.fill(
                          child: Image.asset(
                            _city,
                            fit: BoxFit.cover,
                            alignment: const Alignment(0, -.15),
                          ),
                        ),
                        const Positioned.fill(
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: [
                                  Color(0xff102b40),
                                  Color(0xf0102b40),
                                  Color(0x40102b40),
                                  Color(0x00102b40),
                                ],
                                stops: [0, .25, .67, 1],
                              ),
                            ),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 46,
                            vertical: 52,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Homes, food\nand local services.',
                                style: TextStyle(
                                  fontSize: 59,
                                  height: 1.04,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -2.5,
                                  color: Colors.white,
                                ),
                              ),
                              const SizedBox(height: 22),
                              const Text(
                                'Explore listings in your market. Sign in to order food,\nrequest a service or message a seller.',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 17,
                                  height: 1.5,
                                ),
                              ),
                              const SizedBox(height: 28),
                              FilledButton.icon(
                                onPressed: () => onBrowse(null),
                                style: FilledButton.styleFrom(
                                  backgroundColor: _accent,
                                  foregroundColor: _ink,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 24,
                                    vertical: 19,
                                  ),
                                ),
                                icon: const Icon(Icons.travel_explore),
                                label: const Text('Browse assets by market'),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 32),
                  const Text(
                    'Browse by category',
                    style: TextStyle(
                      color: _ink,
                      fontSize: 27,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -.8,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final (key, icon, tint) in const [
                        ('HOME', Icons.home_outlined, Color(0xffdbecdc)),
                        ('ROOM', Icons.bed_outlined, Color(0xffe3eafa)),
                        (
                          'CAR',
                          Icons.directions_car_outlined,
                          Color(0xfffae6d5),
                        ),
                        ('LAND', Icons.landscape_outlined, Color(0xffe9e3f0)),
                      ]) ...[
                        if (key != 'HOME') const SizedBox(width: 14),
                        Expanded(
                          child: Card(
                            elevation: 0,
                            color: Colors.white,
                            margin: EdgeInsets.zero,
                            clipBehavior: Clip.antiAlias,
                            child: InkWell(
                              onTap: () => onBrowse(key),
                              child: Padding(
                                padding: const EdgeInsets.all(18),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    CircleAvatar(
                                      backgroundColor: tint,
                                      foregroundColor: _ink,
                                      child: Icon(icon),
                                    ),
                                    const SizedBox(height: 18),
                                    Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            categories[key]!,
                                            style: const TextStyle(
                                              color: _ink,
                                              fontSize: 18,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ),
                                        const Icon(
                                          Icons.arrow_forward,
                                          size: 18,
                                          color: _ink,
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class DesktopCitySplit extends StatelessWidget {
  const DesktopCitySplit({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Center(
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 1260),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(36, 12, 36, 32),
        child: Row(
          children: [
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(26),
                child: SizedBox.expand(
                  child: Image.asset(_city, fit: BoxFit.cover),
                ),
              ),
            ),
            const SizedBox(width: 32),
            Expanded(child: child),
          ],
        ),
      ),
    ),
  );
}

class HomeDestination {
  const HomeDestination(
    this.title,
    this.icon,
    this.page, {
    this.description,
    this.photo,
  });
  final String title;
  final IconData icon;
  final Widget Function() page;
  final String? description, photo;

  void open(BuildContext context) =>
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => page()));

  Widget tile(BuildContext context) => Card(
    child: ListTile(
      leading: Icon(icon),
      title: Text(title),
      subtitle: description == null ? null : Text(description!),
      trailing: const Icon(Icons.chevron_right),
      onTap: () => open(context),
    ),
  );
}

class DesktopHome extends StatelessWidget {
  const DesktopHome({
    super.key,
    required this.name,
    required this.destinations,
    required this.inbox,
  });
  final String name;
  final List<HomeDestination> destinations;
  final Widget inbox;

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: _paper,
    child: ListView(
      padding: const EdgeInsets.fromLTRB(36, 28, 36, 48),
      children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1280),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 260,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'My activity',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(height: 12),
                      inbox,
                      for (final item in destinations.where(
                        (item) => item.photo == null,
                      ))
                        item.tile(context),
                    ],
                  ),
                ),
                const SizedBox(width: 32),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Welcome, $name',
                        style: Theme.of(context).textTheme.headlineLarge,
                      ),
                      const SizedBox(height: 22),
                      LayoutBuilder(
                        builder: (context, constraints) {
                          final columns = constraints.maxWidth < 740 ? 2 : 3;
                          return Wrap(
                            spacing: 14,
                            runSpacing: 14,
                            children: [
                              for (final item in destinations.where(
                                (item) => item.photo != null,
                              ))
                                SizedBox(
                                  width:
                                      (constraints.maxWidth -
                                          (columns - 1) * 14) /
                                      columns,
                                  child: Card(
                                    margin: EdgeInsets.zero,
                                    clipBehavior: Clip.antiAlias,
                                    color: Colors.white,
                                    elevation: 0,
                                    child: InkWell(
                                      onTap: () => item.open(context),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.stretch,
                                        children: [
                                          AspectRatio(
                                            aspectRatio: 1.7,
                                            child: Image.asset(
                                              item.photo!,
                                              fit: BoxFit.cover,
                                            ),
                                          ),
                                          Padding(
                                            padding: const EdgeInsets.all(16),
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  item.title,
                                                  style: Theme.of(
                                                    context,
                                                  ).textTheme.titleLarge,
                                                ),
                                                const SizedBox(height: 6),
                                                Text(item.description!),
                                              ],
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
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    ),
  );
}

class MarketplaceBanner extends StatelessWidget {
  const MarketplaceBanner({
    super.key,
    required this.title,
    required this.photo,
  });
  final String title, photo;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(24),
    child: Stack(
      children: [
        Positioned.fill(
          child: Image.asset(
            photo,
            fit: BoxFit.cover,
            excludeFromSemantics: true,
          ),
        ),
        const Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  Color(0xfa102b40),
                  Color(0xd9102b40),
                  Color(0x20102b40),
                ],
                stops: [0, .43, 1],
              ),
            ),
          ),
        ),
        Container(
          width: double.infinity,
          alignment: Alignment.bottomLeft,
          constraints: BoxConstraints(
            minHeight: isDesktop(context) ? 194 : 148,
          ),
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 470),
            child: Text(
              title,
              style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                color: Colors.white,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

class MarketplaceCards extends StatelessWidget {
  const MarketplaceCards({super.key, required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      if (!isDesktop(context) || box.maxWidth < 680) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: children,
        );
      }
      return Wrap(
        spacing: 16,
        runSpacing: 8,
        children: [
          for (final card in children)
            SizedBox(width: (box.maxWidth - 16) / 2, child: card),
        ],
      );
    },
  );
}

class DesktopBrowse extends StatelessWidget {
  const DesktopBrowse({
    super.key,
    required this.filters,
    required this.results,
    this.onRefresh,
    this.filterTitle = 'Filters',
    this.heading,
    this.resultsTitle = 'Listings',
  });
  final List<Widget> filters, results;
  final String filterTitle, resultsTitle;
  final Widget? heading;
  final RefreshCallback? onRefresh;

  @override
  Widget build(BuildContext context) {
    final resultList = ListView(
      primary: false,
      physics: const AlwaysScrollableScrollPhysics(),
      children: [
        heading ??
            Text(
              resultsTitle,
              style: Theme.of(context).textTheme.headlineMedium,
            ),
        const SizedBox(height: 16),
        ...results,
      ],
    );
    return ColoredBox(
      color: _paper,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1320),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(32, 20, 32, 24),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 296,
                  child: SingleChildScrollView(
                    primary: false,
                    child: Card(
                      elevation: 0,
                      margin: EdgeInsets.zero,
                      color: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(22),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              filterTitle,
                              style: Theme.of(context).textTheme.titleLarge,
                            ),
                            const SizedBox(height: 20),
                            ...filters,
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 24),
                Expanded(
                  child: onRefresh == null
                      ? resultList
                      : RefreshIndicator(
                          onRefresh: onRefresh!,
                          child: resultList,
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
