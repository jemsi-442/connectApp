import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import 'account_api.dart';
import 'desktop_layout.dart';
import 'food_checkout.dart';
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
  GlobalKey resultsKey = GlobalKey();

  @override
  void dispose() {
    area.dispose();
    super.dispose();
  }

  void search() {
    if (!form.currentState!.validate()) return;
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
      appBar: AppBar(title: const Text('Food')),
      body: SafeArea(
        child: wide
            ? DesktopBrowse(
                filterTitle: 'Delivery',
                filters: filters,
                heading: banner,
                results: results,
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
          appBar: AppBar(title: Text(restaurant['name'] as String)),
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
