import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import 'account_api.dart';
import 'desktop_layout.dart';
import 'food_checkout.dart';
import 'food_orders_page.dart' show FoodOrdersPage;
import 'assets_api.dart' show Json, Market, formatPrice;

class FoodPage extends StatefulWidget {
  const FoodPage({super.key, required this.market, required this.token});
  final String token;
  final Market market;

  @override
  State<FoodPage> createState() => _FoodPageState();
}

class _FoodPageState extends State<FoodPage> {
  final area = TextEditingController();
  final form = GlobalKey<FormState>();
  String? selected;
  String selectedCategory = 'All Food';
  final favorites = <String>{};
  GlobalKey resultsKey = GlobalKey();

  static const _categories = <(String, String)>[
    ('🍽️', 'All Food'),
    ('🍕', 'Pizza'),
    ('🍔', 'Burger'),
    ('🍲', 'African Food'),
    ('🍟', 'Fast Food'),
    ('🥤', 'Drinks'),
    ('🍿', 'Snacks'),
    ('🐟', 'Seafood'),
    ('•••', 'Others'),
  ];

  static const _restaurants = <_FeaturedRestaurant>[
    _FeaturedRestaurant(
      name: 'Kigamboni Grill',
      rating: '4.7',
      reviews: '1.2k',
      area: 'Kigamboni, Dar es Salaam',
      delivery: '25 – 40 min',
      image: 'assets/dashboard/pilau.webp',
      category: 'African Food',
    ),
    _FeaturedRestaurant(
      name: 'Burger House',
      rating: '4.6',
      reviews: '980',
      area: 'Dar es Salaam',
      delivery: '20 – 35 min',
      image: 'assets/dashboard/burger.webp',
      category: 'Burger',
    ),
    _FeaturedRestaurant(
      name: 'Mama Kitchen',
      rating: '4.8',
      reviews: '1.5k',
      area: 'Mikocheni, Dar es Salaam',
      delivery: '25 – 45 min',
      image: 'assets/dashboard/chicken.webp',
      category: 'African Food',
    ),
    _FeaturedRestaurant(
      name: 'Pizza Point',
      rating: '4.7',
      reviews: '870',
      area: 'Masaki, Dar es Salaam',
      delivery: '30 – 50 min',
      image: 'assets/food-pasta.jpg',
      category: 'Pizza',
    ),
  ];

  @override
  void dispose() {
    area.dispose();
    super.dispose();
  }

  void search() {
    if (area.text.trim().isEmpty) {
      if (form.currentState != null) {
        form.currentState!.validate();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Enter your delivery area.')),
        );
      }
      return;
    }
    FocusScope.of(context).unfocus();
    final next = area.text.trim();
    if (selected == next) return;
    setState(() {
      selected = next;
      resultsKey = GlobalKey();
    });
  }

  @override
  Widget build(BuildContext context) {
    final wide = isDesktop(context);
    final title = 'Restaurants in ${widget.market.name}';
    final banner = MarketplaceBanner(
      title: title,
      photo: 'assets/food-pasta.jpg',
    );
    final filters = <Widget>[
      Form(
        key: form,
        child: TextFormField(
          controller: area,
          maxLength: 120,
          textInputAction: TextInputAction.search,
          onFieldSubmitted: (_) => search(),
          validator: (value) =>
              (value ?? '').trim().isEmpty ? 'Enter your delivery area.' : null,
          decoration: InputDecoration(
            labelText: 'Delivery area',
            prefixIcon: const Icon(Icons.place_outlined),
            border: const OutlineInputBorder(),
            counterText: '',
            suffixIcon: wide
                ? null
                : IconButton(
                    tooltip: 'Find restaurants',
                    onPressed: search,
                    icon: const Icon(Icons.search),
                  ),
          ),
        ),
      ),
      if (wide) ...[
        const SizedBox(height: 12),
        FilledButton.icon(
          onPressed: search,
          icon: const Icon(Icons.search),
          label: const Text('Find restaurants'),
        ),
      ],
    ];
    final results = <Widget>[
      if (selected != null) ...[
        Text(
          'Restaurants serving $selected',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        _FoodList(
          key: resultsKey,
          market: widget.market,
          token: widget.token,
          area: selected!,
        ),
      ] else if (wide)
        const Text(
          'Enter your delivery area to see restaurants that serve it.',
        ),
    ];
    return Scaffold(
      appBar: connectPageBar(context, title: const Text('Food')),
      body: SafeArea(
        child: wide
            ? _FoodDashboard(
                categories: _categories,
                restaurants: _restaurants,
                selectedCategory: selectedCategory,
                favorites: favorites,
                currency: widget.market.currency,
                onCategory: (value) => setState(() => selectedCategory = value),
                onFavorite: (name) => setState(() {
                  if (!favorites.add(name)) favorites.remove(name);
                }),
                onOrder: askDeliveryArea,
                onPastOrders: openPastOrders,
                onFavorites: () => setState(() => selectedCategory = 'Saved'),
                onTrackOrder: openPastOrders,
                banner: banner,
                results: selected == null ? const [] : results,
              )
            : Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 640),
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        banner,
                        const SizedBox(height: 16),
                        ...filters,
                        const SizedBox(height: 24),
                        ...results,
                      ],
                    ),
                  ),
                ),
              ),
      ),
    );
  }

  Future<void> askDeliveryArea(_FeaturedRestaurant restaurant) async {
    final place = await showDialog<String>(
      context: context,
      builder: (_) => _DeliveryAreaDialog(initialArea: area.text),
    );
    if (!mounted || place == null || place.trim().isEmpty) return;
    area.text = place.trim();
    search();
  }

  void openPastOrders() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => FoodOrdersPage(token: widget.token),
      ),
    );
  }
}

class _DeliveryAreaDialog extends StatefulWidget {
  const _DeliveryAreaDialog({required this.initialArea});

  final String initialArea;

  @override
  State<_DeliveryAreaDialog> createState() => _DeliveryAreaDialogState();
}

class _DeliveryAreaDialogState extends State<_DeliveryAreaDialog> {
  late final controller = TextEditingController(text: widget.initialArea);

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  void submit() => Navigator.of(context).pop(controller.text.trim());

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Where should we deliver?'),
    content: TextField(
      controller: controller,
      autofocus: true,
      textInputAction: TextInputAction.done,
      onSubmitted: (_) => submit(),
      decoration: const InputDecoration(
        labelText: 'Delivery area',
        hintText: 'Enter your neighbourhood or town',
        prefixIcon: Icon(Icons.place_outlined),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: const Text('Cancel'),
      ),
      FilledButton(onPressed: submit, child: const Text('Find restaurants')),
    ],
  );
}

class _FeaturedRestaurant {
  const _FeaturedRestaurant({
    required this.name,
    required this.rating,
    required this.reviews,
    required this.area,
    required this.delivery,
    required this.image,
    required this.category,
  });

  final String name, rating, reviews, area, delivery, image, category;
}

class _FoodDashboard extends StatelessWidget {
  const _FoodDashboard({
    required this.categories,
    required this.restaurants,
    required this.selectedCategory,
    required this.favorites,
    required this.currency,
    required this.onCategory,
    required this.onFavorite,
    required this.onOrder,
    required this.onPastOrders,
    required this.onFavorites,
    required this.onTrackOrder,
    required this.banner,
    required this.results,
  });

  final List<(String, String)> categories;
  final List<_FeaturedRestaurant> restaurants;
  final String selectedCategory, currency;
  final Set<String> favorites;
  final ValueChanged<String> onCategory, onFavorite;
  final ValueChanged<_FeaturedRestaurant> onOrder;
  final VoidCallback onPastOrders, onFavorites, onTrackOrder;
  final Widget banner;
  final List<Widget> results;

  @override
  Widget build(BuildContext context) {
    final filtered = restaurants.where((restaurant) {
      if (selectedCategory == 'Saved') {
        return favorites.contains(restaurant.name);
      }
      return selectedCategory == 'All Food' ||
          restaurant.category == selectedCategory;
    }).toList();
    return ColoredBox(
      color: const Color(0xfff8faff),
      child: LayoutBuilder(
        builder: (context, bounds) {
          final columns = bounds.maxWidth >= 1280
              ? 4
              : bounds.maxWidth >= 900
              ? 3
              : bounds.maxWidth >= 620
              ? 2
              : 1;
          final cardWidth = (bounds.maxWidth - (columns - 1) * 16) / columns;
          return SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(
              bounds.maxWidth > 1100 ? 28 : 18,
              20,
              bounds.maxWidth > 1100 ? 28 : 18,
              30,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (results.isNotEmpty) ...[
                  banner,
                  const SizedBox(height: 16),
                  ...results,
                  const SizedBox(height: 24),
                ],
                _sectionHeading(
                  context,
                  icon: Icons.grid_view_rounded,
                  title: 'Food Categories',
                  action: 'View All',
                  onAction: () => onCategory('All Food'),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  height: 116,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: categories.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 12),
                    itemBuilder: (context, index) {
                      final (symbol, label) = categories[index];
                      final active = selectedCategory == label;
                      return _FoodCategoryCard(
                        symbol: symbol,
                        label: label,
                        active: active,
                        onTap: () => onCategory(label),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 28),
                _sectionHeading(
                  context,
                  icon: Icons.star_rounded,
                  title: selectedCategory == 'Saved'
                      ? 'Your Favorites'
                      : 'Featured Restaurants',
                  action: 'View All Restaurants',
                  onAction: () => onOrder(restaurants.first),
                ),
                const SizedBox(height: 10),
                if (filtered.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 24),
                    child: Text('No saved restaurants yet.'),
                  )
                else
                  Wrap(
                    spacing: 16,
                    runSpacing: 16,
                    children: [
                      for (final restaurant in filtered)
                        SizedBox(
                          width: cardWidth,
                          child: _RestaurantCard(
                            restaurant: restaurant,
                            currency: currency,
                            favorite: favorites.contains(restaurant.name),
                            onFavorite: () => onFavorite(restaurant.name),
                            onOrder: () => onOrder(restaurant),
                          ),
                        ),
                    ],
                  ),
                const SizedBox(height: 24),
                Container(
                  padding: const EdgeInsets.fromLTRB(12, 12, 12, 14),
                  decoration: BoxDecoration(
                    color: const Color(0xfff1f6ff),
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(color: const Color(0xffe6eefb)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(left: 4, bottom: 10),
                        child: _sectionHeading(
                          context,
                          icon: Icons.bolt_rounded,
                          title: 'Quick Actions',
                        ),
                      ),
                      LayoutBuilder(
                        builder: (context, actionBounds) {
                          final actionColumns = actionBounds.maxWidth < 780
                              ? 1
                              : 3;
                          final actionWidth =
                              (actionBounds.maxWidth -
                                  (actionColumns - 1) * 14) /
                              actionColumns;
                          return Wrap(
                            spacing: 14,
                            runSpacing: 12,
                            children: [
                              SizedBox(
                                width: actionWidth,
                                child: _FoodActionCard(
                                  icon: Icons.delivery_dining_rounded,
                                  title: 'Track Your Order',
                                  subtitle: 'Check delivery status',
                                  onTap: onTrackOrder,
                                ),
                              ),
                              SizedBox(
                                width: actionWidth,
                                child: _FoodActionCard(
                                  icon: Icons.shopping_bag_rounded,
                                  title: 'Past Orders',
                                  subtitle: 'View your order history',
                                  onTap: onPastOrders,
                                ),
                              ),
                              SizedBox(
                                width: actionWidth,
                                child: _FoodActionCard(
                                  icon: Icons.favorite_rounded,
                                  title: 'Your Favorites',
                                  subtitle: 'Saved restaurants',
                                  onTap: onFavorites,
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
          );
        },
      ),
    );
  }

  Widget _sectionHeading(
    BuildContext context, {
    required IconData icon,
    required String title,
    String? action,
    VoidCallback? onAction,
  }) => Row(
    children: [
      Icon(icon, color: const Color(0xff0967ed), size: 24),
      const SizedBox(width: 10),
      Expanded(
        child: Text(
          title,
          style: const TextStyle(
            color: Color(0xff102558),
            fontSize: 21,
            fontWeight: FontWeight.w800,
            letterSpacing: -.4,
          ),
        ),
      ),
      if (action != null)
        TextButton.icon(
          onPressed: onAction,
          iconAlignment: IconAlignment.end,
          icon: const Icon(Icons.arrow_forward_rounded, size: 19),
          label: Text(action),
        ),
    ],
  );
}

class _FoodCategoryCard extends StatelessWidget {
  const _FoodCategoryCard({
    required this.symbol,
    required this.label,
    required this.active,
    required this.onTap,
  });
  final String symbol, label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 126,
    child: Material(
      color: active ? const Color(0xff0868f4) : const Color(0xfff1f6ff),
      borderRadius: BorderRadius.circular(17),
      child: InkWell(
        borderRadius: BorderRadius.circular(17),
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(17),
            border: Border.all(
              color: active ? const Color(0xff0868f4) : const Color(0xffe3ecfa),
            ),
            boxShadow: const [
              BoxShadow(
                color: Color(0x100a3c88),
                blurRadius: 10,
                offset: Offset(0, 3),
              ),
            ],
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                symbol,
                style: TextStyle(fontSize: symbol == '•••' ? 29 : 34),
              ),
              const SizedBox(height: 8),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: active ? Colors.white : const Color(0xff102558),
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _RestaurantCard extends StatelessWidget {
  const _RestaurantCard({
    required this.restaurant,
    required this.currency,
    required this.favorite,
    required this.onFavorite,
    required this.onOrder,
  });
  final _FeaturedRestaurant restaurant;
  final String currency;
  final bool favorite;
  final VoidCallback onFavorite, onOrder;

  @override
  Widget build(BuildContext context) => Card(
    clipBehavior: Clip.antiAlias,
    margin: EdgeInsets.zero,
    color: Colors.white,
    elevation: 2,
    shadowColor: const Color(0x180c367c),
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(18),
      side: const BorderSide(color: Color(0xffe8eef8)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: 142,
          child: Stack(
            fit: StackFit.expand,
            children: [
              Image.asset(restaurant.image, fit: BoxFit.cover),
              Positioned(
                top: 10,
                right: 10,
                child: Material(
                  color: Colors.white,
                  shape: const CircleBorder(),
                  child: IconButton(
                    visualDensity: VisualDensity.compact,
                    tooltip: favorite
                        ? 'Remove from favorites'
                        : 'Add to favorites',
                    onPressed: onFavorite,
                    icon: Icon(
                      favorite ? Icons.favorite : Icons.favorite_border_rounded,
                      color: const Color(0xff0868f4),
                      size: 21,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                restaurant.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Color(0xff102558),
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 5),
              Row(
                children: [
                  const Icon(
                    Icons.star_rounded,
                    size: 19,
                    color: Color(0xffffb400),
                  ),
                  const SizedBox(width: 4),
                  Text(
                    '${restaurant.rating} (${restaurant.reviews} reviews)',
                    style: const TextStyle(
                      color: Color(0xff2258a8),
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 5),
              Row(
                children: [
                  const Icon(
                    Icons.location_on_rounded,
                    size: 18,
                    color: Color(0xff0967ed),
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      restaurant.area,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Color(0xff2258a8),
                        fontSize: 13,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  const Icon(
                    Icons.schedule_rounded,
                    size: 17,
                    color: Color(0xff18447f),
                  ),
                  const SizedBox(width: 5),
                  Text(
                    restaurant.delivery,
                    style: const TextStyle(
                      color: Color(0xff102558),
                      fontSize: 13,
                    ),
                  ),
                  const Spacer(),
                  const Icon(
                    Icons.delivery_dining_rounded,
                    size: 18,
                    color: Color(0xff18447f),
                  ),
                  const SizedBox(width: 4),
                  Text(
                    '$currency 2,000',
                    style: const TextStyle(
                      color: Color(0xff2258a8),
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              SizedBox(
                height: 42,
                child: FilledButton.icon(
                  onPressed: onOrder,
                  icon: const Icon(Icons.shopping_cart_rounded, size: 18),
                  label: const Text(
                    'Order Now',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xff0868f4),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _FoodActionCard extends StatelessWidget {
  const _FoodActionCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });
  final IconData icon;
  final String title, subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.white,
    borderRadius: BorderRadius.circular(17),
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(17),
      child: Container(
        constraints: const BoxConstraints(minHeight: 86),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(17),
          border: Border.all(color: const Color(0xffe5edfb)),
          boxShadow: const [
            BoxShadow(
              color: Color(0x100a3c88),
              blurRadius: 9,
              offset: Offset(0, 3),
            ),
          ],
        ),
        child: Row(
          children: [
            Icon(icon, color: const Color(0xff0868f4), size: 42),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      color: Color(0xff102558),
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      color: Color(0xff2258a8),
                      fontSize: 14,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(
              Icons.chevron_right_rounded,
              color: Color(0xff0868f4),
              size: 26,
            ),
          ],
        ),
      ),
    ),
  );
}

class _FoodList extends StatefulWidget {
  const _FoodList({
    super.key,
    required this.market,
    required this.area,
    this.restaurantId,
    this.restaurantName,
    required this.token,
  });
  final String token;
  final Market market;
  final String area;
  final int? restaurantId;
  final String? restaurantName;

  @override
  State<_FoodList> createState() => _FoodListState();
}

class _FoodListState extends State<_FoodList> {
  final rows = <Json>[];
  final quantities = <int, int>{};
  FoodCheckoutAttempt? attempt;
  bool busy = false;
  int? next;
  String? error;
  String currency = '';
  bool get menu => widget.restaurantId != null;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    if (busy) return;
    setState(() {
      busy = true;
      error = null;
    });
    final path = menu ? '/${widget.restaurantId}/menu' : '';
    final uri = Uri.parse('$apiOrigin/api/v1/food/restaurants$path').replace(
      queryParameters: {
        'market': widget.market.code,
        'area': widget.area,
        if (next != null) 'before': next.toString(),
      },
    );
    try {
      final response = await http.get(uri).timeout(const Duration(seconds: 12));
      if (!mounted) return;
      if (response.statusCode != 200) {
        setState(() {
          error = menu && response.statusCode == 404
              ? 'This restaurant is unavailable in your area.'
              : 'Could not load ${menu ? 'the menu' : 'restaurants'}.';
        });
        return;
      }
      final data = jsonDecode(utf8.decode(response.bodyBytes)) as Json;
      final items = (data['items'] as List).cast<Json>().toList();
      setState(() {
        if (menu) currency = data['restaurant']['currency'] as String;
        next = data['nextCursor'] as int?;
        rows.addAll(items);
      });
    } catch (_) {
      if (mounted) {
        setState(() => error = 'Could not load results. Please try again.');
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  void openMenu(Json restaurant) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => Scaffold(
          appBar: connectPageBar(
            context,
            title: Text(restaurant['name'] as String),
          ),
          body: SafeArea(
            child: _FoodList(
              market: widget.market,
              token: widget.token,
              area: widget.area,
              restaurantId: restaurant['id'] as int,
              restaurantName: restaurant['name'] as String,
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final count = quantities.values.fold(0, (sum, quantity) => sum + quantity);
    final review = FilledButton.icon(
      onPressed: reviewBasket,
      icon: const Icon(Icons.shopping_basket_outlined),
      label: Text('Review basket ($count)'),
    );
    final results = <Widget>[
      MarketplaceCards(children: [for (final row in rows) card(row)]),
      if (busy)
        const Padding(
          padding: EdgeInsets.all(20),
          child: Center(child: CircularProgressIndicator()),
        ),
      if (error != null) ...[
        Padding(padding: const EdgeInsets.only(top: 16), child: Text(error!)),
        TextButton(onPressed: load, child: const Text('Try again')),
      ] else if (!busy && rows.isEmpty)
        Padding(
          padding: const EdgeInsets.only(top: 16),
          child: Text(
            menu ? 'No dishes available.' : 'No open restaurants in this area.',
          ),
        )
      else if (!busy && next != null)
        TextButton(
          onPressed: load,
          child: Text(menu ? 'More dishes' : 'More restaurants'),
        ),
    ];
    if (!menu) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: results,
      );
    }
    if (isDesktop(context)) {
      return DesktopBrowse(
        filterTitle: 'Your basket',
        resultsTitle: 'Menu',
        filters: [
          if (count == 0)
            const Text('Choose a dish to add it to your basket.')
          else ...[
            for (final row in rows)
              if (quantities.containsKey(row['id']))
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Row(
                    children: [
                      Expanded(child: Text(row['name'])),
                      Text('× ${quantities[row['id']]}'),
                    ],
                  ),
                ),
            const Divider(),
            const SizedBox(height: 8),
            review,
          ],
        ],
        results: results,
      );
    }
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640),
        child: ListView(
          padding: const EdgeInsets.all(18),
          children: [
            Text('Menu', style: Theme.of(context).textTheme.headlineMedium),
            if (count > 0)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: review,
              ),
            ...results,
          ],
        ),
      ),
    );
  }

  Future<void> reviewBasket() async {
    final draft = attempt ??= FoodCheckoutAttempt();
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => FoodCheckout(
          restaurantId: widget.restaurantId!,
          restaurantName: widget.restaurantName,
          market: widget.market.code,
          area: widget.area,
          token: widget.token,
          quantities: Map.of(quantities),
          attempt: draft,
          onPlaced: () {
            if (!mounted) return;
            setState(() {
              quantities.clear();
              attempt = null;
            });
          },
        ),
      ),
    );
    if (mounted) setState(() {});
  }

  void changeQuantity(int id, int change) {
    final current = quantities[id] ?? 0;
    final n = current + change;
    if (attempt?.pendingBody != null ||
        n < 0 ||
        n > 99 ||
        (current == 0 && quantities.length >= 30)) {
      return;
    }
    setState(() {
      if (n == 0) {
        quantities.remove(id);
      } else {
        quantities[id] = n;
      }
      attempt = null;
    });
  }

  Widget card(Json row) {
    final dish = menu ? row : row['matchingDish'] as Json;
    final id = row['id'] as int;
    final quantity = quantities[id] ?? 0;
    final editable = attempt?.pendingBody == null;
    final code = menu ? currency : row['currency'] as String;
    final total = formatPrice(code, dish['totalWithDelivery'] as String);
    return Card(
      elevation: 0,
      margin: const EdgeInsets.only(top: 12),
      color: Theme.of(context).colorScheme.surfaceContainerLow,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Column(
        children: [
          ListTile(
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 18,
              vertical: 8,
            ),
            leading: Icon(
              menu ? Icons.dining_outlined : Icons.storefront_outlined,
            ),
            title: Text(row['name'] as String),
            subtitle: Text(
              menu
                  ? "${dish['section']} · ${formatPrice(code, dish['price'] as String)}\n$total delivered"
                  : "${dish['name']} · from $total delivered",
            ),
            trailing: menu ? null : const Icon(Icons.chevron_right),
            onTap: menu ? null : () => openMenu(row),
          ),
          if (menu)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 12, 6),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  if (quantity > 0) ...[
                    IconButton(
                      tooltip: "Remove one ${dish['name']}",
                      onPressed: editable ? () => changeQuantity(id, -1) : null,
                      icon: const Icon(Icons.remove_circle_outline),
                    ),
                    Text('$quantity'),
                  ],
                  IconButton(
                    tooltip: "Add one ${dish['name']}",
                    onPressed:
                        editable &&
                            quantity < 99 &&
                            (quantity > 0 || quantities.length < 30)
                        ? () => changeQuantity(id, 1)
                        : null,
                    icon: const Icon(Icons.add_circle_outline),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
