import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'browser_text_selection.dart';
import 'browser_session.dart';

import 'assets_api.dart' show categories, Listing, Json;
import 'listing_cover.dart';
import 'listing_editor.dart' show ListingEditor;
import 'food_orders_page.dart' show FoodTrackingPage, foodOrderStatus;
import 'service_requests_page.dart'
    show
        HomeInboxEntry,
        InboxReadNotification,
        readMemberPage,
        notificationTitle,
        conversationSubject,
        openMemberConversation;
import 'service_categories.dart' show serviceCategories;

part 'desktop_welcome.dart';
part 'web_style.dart';
part 'member_dashboard.dart';
part 'member_workspace.dart';

const _ink = Color(0xff102b40);
const _paper = Color(0xfff6f7f4);
const _blue = Color(0xff095edc);
const _city = 'assets/dar-es-salaam-waterfront.jpg';

bool isDesktop(BuildContext context) => MediaQuery.sizeOf(context).width >= 900;

class DesktopBrand extends StatelessWidget {
  const DesktopBrand({super.key, this.inverse = false});
  final bool inverse;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      CircleAvatar(
        radius: 19,
        backgroundColor: Colors.white,
        child: ClipOval(
          child: Image.asset(
            'assets/jaytrix-official-icon.png',
            width: 34,
            height: 34,
          ),
        ),
      ),
      const SizedBox(width: 8),
      Flexible(
        child: Text.rich(
          TextSpan(
            children: [
              const TextSpan(text: 'JAYTRIX '),
              TextSpan(
                text: 'Connect',
                style: TextStyle(
                  color: inverse ? const Color(0xff71cbff) : _blue,
                ),
              ),
            ],
          ),
          style: TextStyle(
            color: inverse ? Colors.white : _ink,
            fontSize: 21,
            fontWeight: FontWeight.w800,
            letterSpacing: -.8,
          ),
        ),
      ),
    ],
  );
}

class _ListingSearch extends StatefulWidget {
  const _ListingSearch(this.onSearch, {this.textStyle});
  final TextStyle? textStyle;
  final ValueChanged<String> onSearch;
  @override
  State<_ListingSearch> createState() => _ListingSearchState();
}

class _ListingSearchState extends State<_ListingSearch> {
  final controller = TextEditingController();
  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => TextField(
    controller: controller,
    style: widget.textStyle,
    maxLength: 120,
    textInputAction: TextInputAction.search,
    onSubmitted: (value) => widget.onSearch(value.trim()),
    decoration: InputDecoration(
      hintText: 'Search listings',
      hintStyle: widget.textStyle,
      counterText: '',
      filled: true,
      fillColor: const Color(0xfff1f5fc),
      isDense: true,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide.none,
      ),
      suffixIcon: IconButton(
        tooltip: 'Search listings',
        icon: const Icon(Icons.search, color: _blue),
        onPressed: () => widget.onSearch(controller.text.trim()),
      ),
    ),
  );
}

class _WaterfrontHero extends StatelessWidget {
  const _WaterfrontHero({
    required this.child,
    this.alignment = const Alignment(0, -.22),
  });
  final Alignment alignment;
  final Widget child;
  @override
  Widget build(BuildContext context) => Stack(
    children: [
      Positioned.fill(
        child: Image.asset(
          _city,
          fit: BoxFit.cover,
          alignment: alignment,
          excludeFromSemantics: true,
        ),
      ),
      const Positioned.fill(
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                Color(0xff061a40),
                Color(0xfa092859),
                Color(0x64063068),
                Color(0x29052258),
              ],
              stops: [0, .34, .72, 1],
            ),
          ),
        ),
      ),
      child,
    ],
  );
}

class DesktopAccountLayout extends StatelessWidget {
  const DesktopAccountLayout({super.key, required this.form});
  final Widget form;

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 1160;
    return Stack(
      fit: StackFit.expand,
      children: [
        Image.asset(_city, fit: BoxFit.cover, excludeFromSemantics: true),
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xffdcecff), Color(0xf1dcecff), Color(0xbe2585ed)],
              stops: [0, .55, 1],
            ),
          ),
        ),
        Center(
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: wide ? 44 : 20,
              vertical: wide ? 28 : 16,
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1440, maxHeight: 900),
              child: Card(
                margin: EdgeInsets.zero,
                color: Colors.white,
                elevation: 10,
                shadowColor: const Color(0x55244072),
                clipBehavior: Clip.antiAlias,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(26),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      flex: 52,
                      child: LayoutBuilder(
                        builder: (context, panel) {
                          final inset = (panel.maxWidth * .075).clamp(
                            20.0,
                            54.0,
                          );
                          return ColoredBox(
                            color: const Color(0xff076bd5),
                            child: SingleChildScrollView(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Container(
                                    constraints: BoxConstraints(
                                      minHeight:
                                          panel.maxHeight -
                                          panel.maxWidth * 428 / 750,
                                    ),
                                    decoration: const BoxDecoration(
                                      gradient: LinearGradient(
                                        begin: Alignment.topCenter,
                                        end: Alignment.bottomCenter,
                                        colors: [
                                          Color(0xff031c51),
                                          Color(0xff052666),
                                          Color(0xff076bd5),
                                        ],
                                        stops: [0, .6, 1],
                                      ),
                                    ),
                                    padding: EdgeInsets.fromLTRB(
                                      inset,
                                      22,
                                      inset,
                                      12,
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceEvenly,
                                      children: [
                                        Row(
                                          children: [
                                            IconButton(
                                              tooltip: 'Back',
                                              color: Colors.white,
                                              onPressed: () =>
                                                  Navigator.maybePop(context),
                                              icon: const Icon(
                                                Icons.arrow_back,
                                              ),
                                            ),
                                            const SizedBox(width: 8),
                                            const Flexible(
                                              child: FittedBox(
                                                fit: BoxFit.scaleDown,
                                                alignment: Alignment.centerLeft,
                                                child: _HomeWordmark(
                                                  inverse: true,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 20),
                                        Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              'Welcome to',
                                              style: _homeHeading.copyWith(
                                                color: Colors.white,
                                                fontSize: wide ? 40 : 30,
                                                height: 1.1,
                                              ),
                                            ),
                                            Text.rich(
                                              const TextSpan(
                                                children: [
                                                  TextSpan(text: 'JAYTRIX '),
                                                  TextSpan(
                                                    text: 'Connect',
                                                    style: TextStyle(
                                                      color: Color(0xff22b9ff),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                              style: _homeHeading.copyWith(
                                                color: Colors.white,
                                                fontSize: (panel.maxWidth * .09)
                                                    .clamp(36.0, 65.0),
                                                height: 1.08,
                                                letterSpacing: -1.5,
                                              ),
                                            ),
                                            const SizedBox(height: 12),
                                            Text(
                                              'Find local services, browse listings and order food with one account.',
                                              style: _homeCopy.copyWith(
                                                color: Colors.white,
                                                fontSize: wide ? 22 : 18,
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 20),
                                        Row(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            for (final (icon, label) in const [
                                              (
                                                Icons.shopping_cart_outlined,
                                                'Marketplace',
                                              ),
                                              (
                                                Icons.delivery_dining,
                                                'Food delivery',
                                              ),
                                              (
                                                Icons.handyman_outlined,
                                                'Services',
                                              ),
                                              (
                                                Icons.forum_outlined,
                                                'Messages',
                                              ),
                                            ])
                                              Expanded(
                                                child: Column(
                                                  children: [
                                                    Icon(
                                                      icon,
                                                      color: Colors.white,
                                                      size: 26,
                                                    ),
                                                    const SizedBox(height: 5),
                                                    Text(
                                                      label,
                                                      textAlign:
                                                          TextAlign.center,
                                                      style: _homeControl
                                                          .copyWith(
                                                            color: Colors.white,
                                                            fontSize: wide
                                                                ? 15
                                                                : 13,
                                                          ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                  AspectRatio(
                                    aspectRatio: 750 / 428,
                                    child: ShaderMask(
                                      blendMode: BlendMode.dstIn,
                                      shaderCallback: (bounds) =>
                                          const LinearGradient(
                                            begin: Alignment.topCenter,
                                            end: Alignment.bottomCenter,
                                            colors: [
                                              Colors.transparent,
                                              Colors.white,
                                            ],
                                            stops: [0, .07],
                                          ).createShader(bounds),
                                      child: Image.asset(
                                        'assets/account/waterfront.webp',
                                        fit: BoxFit.cover,
                                        semanticLabel:
                                            'A professional by the Dar es Salaam waterfront',
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                    Expanded(flex: 48, child: form),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class HomeDestination {
  const HomeDestination(this.title, this.icon, this.page, {this.description});
  final String title;
  final IconData icon;
  final Widget Function() page;
  final String? description;

  void open(BuildContext context, {HomeArea? section}) =>
      Navigator.of(context).push(
        MaterialPageRoute(
          settings: RouteSettings(name: section?.name, arguments: section),
          builder: (_) => page(),
        ),
      );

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

class ServiceDetailLayout extends StatelessWidget {
  const ServiceDetailLayout({
    super.key,
    required this.summary,
    required this.content,
  });
  final Widget summary, content;

  @override
  Widget build(BuildContext context) => Center(
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 1100),
      child: LayoutBuilder(
        builder: (context, box) {
          final wide =
              box.maxWidth >= 780 &&
              MediaQuery.textScalerOf(context).scale(16) <= 22;
          return ListView(
            padding: EdgeInsets.all(wide ? 24 : 16),
            children: [
              if (wide)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(flex: 4, child: summary),
                    const SizedBox(width: 24),
                    Expanded(flex: 6, child: content),
                  ],
                )
              else
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [summary, const SizedBox(height: 16), content],
                ),
            ],
          );
        },
      ),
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
      color: kIsWeb ? _webCanvas : _paper,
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
                        side: kIsWeb
                            ? const BorderSide(color: _webBorder)
                            : BorderSide.none,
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
