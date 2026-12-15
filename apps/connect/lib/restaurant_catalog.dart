import 'dart:convert';
import 'package:flutter/material.dart';
import 'desktop_layout.dart' show connectPageBar;
import 'package:http/http.dart' as http;

import 'account_api.dart';
import 'assets_api.dart'
    show Json, Market, fetchMarkets, formatPrice, newClientKey;

const _base = '$apiOrigin/api/v1/me/food/restaurants';

Future<Json> _catalog(
  String token,
  String path, {
  int? before,
  Json? body,
}) async {
  final uri = Uri.parse('$_base$path').replace(
    queryParameters: before == null ? null : {'before': before.toString()},
  );
  final headers = {'Authorization': 'Bearer $token'};
  final request = body == null
      ? http.get(uri, headers: headers)
      : http.put(
          uri,
          headers: {...headers, 'Content-Type': 'application/json'},
          body: jsonEncode(body),
        );
  final response = await request.timeout(const Duration(seconds: 15));
  if (response.statusCode == 401) {
    throw const AccountError('Sign in again to manage your restaurants.');
  }
  final data = jsonDecode(utf8.decode(response.bodyBytes)) as Json;
  if (response.statusCode != 200) {
    throw AccountError(
      data['message'] is String
          ? data['message']
          : 'Could not complete the request.',
    );
  }
  return data;
}

String _message(Object e) => e is AccountError
    ? e.message
    : 'Could not reach the service. Please try again.';

class RestaurantCatalog extends StatefulWidget {
  const RestaurantCatalog({super.key, required this.token, this.restaurant});
  final String token;
  final Json? restaurant;
  @override
  State<RestaurantCatalog> createState() => _RestaurantCatalogState();
}

class _RestaurantCatalogState extends State<RestaurantCatalog> {
  final items = <Json>[];
  int? next;
  bool loading = false, retryMore = false;
  String? error;
  bool get menu => widget.restaurant != null;
  String get path => menu ? "/${widget.restaurant!['clientKey']}/menu" : '';

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load({bool more = false}) async {
    if (loading) return;
    setState(() {
      loading = true;
      error = null;
      retryMore = more;
    });
    try {
      final data = await _catalog(
        widget.token,
        path,
        before: more ? next : null,
      );
      if (!mounted) return;
      setState(() {
        if (!more) items.clear();
        items.addAll((data['items'] as List).cast<Json>());
        next = data['nextCursor'] as int?;
      });
    } catch (e) {
      if (mounted) setState(() => error = _message(e));
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> edit([Json? existing]) async {
    final saved = await Navigator.of(context).push<Json>(
      MaterialPageRoute(
        builder: (_) => _CatalogEditor(
          token: widget.token,
          restaurant: widget.restaurant,
          existing: existing,
        ),
      ),
    );
    if (!mounted || saved == null) return;
    if (existing == null) {
      await load();
    } else {
      setState(() {
        items[items.indexOf(existing)] = saved;
      });
    }
  }

  void openMenu(Json restaurant) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) =>
            RestaurantCatalog(token: widget.token, restaurant: restaurant),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: connectPageBar(
      context,
      title: Text(menu ? widget.restaurant!['name'] : 'My restaurants'),
      actions: [
        IconButton(
          tooltip: 'Refresh',
          onPressed: loading ? null : () => load(),
          icon: const Icon(Icons.refresh),
        ),
      ],
    ),
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              if (menu)
                Text('Menu', style: Theme.of(context).textTheme.headlineSmall),
              FilledButton.icon(
                onPressed: loading ? null : () => edit(),
                icon: const Icon(Icons.add),
                label: Text(menu ? 'Add dish' : 'Add restaurant'),
              ),
              const SizedBox(height: 12),
              for (final item in items)
                Card(
                  child: ListTile(
                    leading: Icon(
                      menu ? Icons.restaurant_menu : Icons.storefront_outlined,
                    ),
                    title: Text(item['name']),
                    subtitle: Text(
                      menu
                          ? "${item['section']} · ${formatPrice(widget.restaurant!['currency'], item['price'])}\n${item['available'] ? 'Available' : 'Sold out'}"
                          : "${item['area']} · ${item['open'] ? 'Open' : 'Closed'}\nDelivery ${formatPrice(item['currency'], item['deliveryFee'])}",
                    ),
                    trailing: menu
                        ? const Icon(Icons.edit_outlined)
                        : IconButton(
                            tooltip: "Edit ${item['name']}",
                            icon: const Icon(Icons.edit_outlined),
                            onPressed: loading ? null : () => edit(item),
                          ),
                    onTap: loading
                        ? null
                        : () => menu ? edit(item) : openMenu(item),
                  ),
                ),
              if (loading)
                const LinearProgressIndicator()
              else if (error != null) ...[
                Text(error!),
                TextButton(
                  onPressed: () => load(more: retryMore),
                  child: const Text('Try again'),
                ),
              ] else if (items.isEmpty)
                Text(
                  menu ? 'Your menu is empty.' : 'You have no restaurants yet.',
                )
              else if (next != null)
                TextButton(
                  onPressed: () => load(more: true),
                  child: Text(menu ? 'More dishes' : 'More restaurants'),
                ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _CatalogEditor extends StatefulWidget {
  const _CatalogEditor({required this.token, this.restaurant, this.existing});
  final String token;
  final Json? restaurant, existing;
  @override
  State<_CatalogEditor> createState() => _CatalogEditorState();
}

class _CatalogEditorState extends State<_CatalogEditor> {
  final form = GlobalKey<FormState>();
  final fields = <String, String>{};
  late final String clientKey = widget.existing?['clientKey'] ?? newClientKey();
  bool get dish => widget.restaurant != null;
  late bool enabled = widget.existing?[dish ? 'available' : 'open'] ?? true;
  late String? market = widget.existing?['marketCode'];
  List<Market> markets = [];
  bool saving = false, loading = false;
  String? error, marketError;

  @override
  void initState() {
    super.initState();
    if (!dish && widget.existing == null) loadMarkets();
  }

  Future<void> loadMarkets() async {
    setState(() {
      loading = true;
      marketError = null;
    });
    try {
      final available = await fetchMarkets();
      if (!mounted) return;
      setState(() {
        markets = available;
        if (markets.length == 1) market = markets.single.code;
        if (markets.isEmpty) marketError = 'No active markets are available.';
      });
    } catch (_) {
      if (mounted) {
        setState(() => marketError = 'Could not load available markets.');
      }
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> save() async {
    if (saving || !form.currentState!.validate()) return;
    form.currentState!.save();
    FocusScope.of(context).unfocus();
    setState(() {
      saving = true;
      error = null;
    });
    try {
      final path = dish
          ? "/${widget.restaurant!['clientKey']}/menu/$clientKey"
          : '/$clientKey';
      final saved = await _catalog(
        widget.token,
        path,
        body: {
          ...fields,
          if (!dish) 'market': market,
          (dish ? 'available' : 'open'): enabled,
        },
      );
      if (mounted) Navigator.pop(context, saved);
    } catch (e) {
      if (mounted) {
        setState(() {
          error = _message(e);
          saving = false;
        });
      }
    }
  }

  Widget field(String key, String label, int limit, {bool amount = false}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextFormField(
        initialValue: widget.existing?[key],
        maxLength: limit,
        enabled: !saving,
        keyboardType: amount
            ? const TextInputType.numberWithOptions(decimal: true)
            : TextInputType.text,
        maxLines: key == 'description' ? 3 : 1,
        decoration: InputDecoration(
          labelText: label,
          border: const OutlineInputBorder(),
          counterText: '',
        ),
        validator: (input) {
          final value = input?.trim() ?? '';
          if (value.isEmpty) return 'Enter the ${label.toLowerCase()}.';
          if (amount &&
              (!RegExp(r'^\d{1,12}(\.\d{1,4})?$').hasMatch(value) ||
                  (dish && !RegExp('[1-9]').hasMatch(value)))) {
            return dish
                ? 'Enter a positive price with up to four decimal places.'
                : 'Enter a nonnegative fee with up to four decimal places.';
          }
          return null;
        },
        onSaved: (value) => fields[key] = value!.trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final currency =
        widget.restaurant?['currency'] ??
        widget.existing?['currency'] ??
        markets.where((m) => m.code == market).firstOrNull?.currency;
    final entity = dish ? 'dish' : 'restaurant';
    return PopScope(
      canPop: !saving,
      child: Scaffold(
        appBar: connectPageBar(
          context,
          title: Text("${widget.existing == null ? 'Add' : 'Edit'} $entity"),
        ),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 600),
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(18),
                child: Form(
                  key: form,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      field(
                        'name',
                        dish ? 'Dish name' : 'Restaurant name',
                        120,
                      ),
                      if (dish) ...[
                        field('section', 'Menu section', 60),
                        field('description', 'Description', 600),
                      ] else ...[
                        if (widget.existing != null)
                          ListTile(title: Text('Market · $market'))
                        else if (loading)
                          const LinearProgressIndicator()
                        else if (marketError != null) ...[
                          Text(marketError!),
                          TextButton(
                            onPressed: loadMarkets,
                            child: const Text('Retry markets'),
                          ),
                        ] else
                          DropdownButtonFormField<String>(
                            initialValue: market,
                            decoration: const InputDecoration(
                              labelText: 'Market',
                            ),
                            items: [
                              for (final m in markets)
                                DropdownMenuItem(
                                  value: m.code,
                                  child: Text(m.name),
                                ),
                            ],
                            onChanged: saving
                                ? null
                                : (value) => setState(() => market = value),
                            validator: (value) =>
                                value == null ? 'Select a market.' : null,
                          ),
                        const SizedBox(height: 12),
                        field('area', 'Delivery area', 120),
                      ],
                      field(
                        dish ? 'price' : 'deliveryFee',
                        "${dish ? 'Price' : 'Delivery fee'}${currency == null ? '' : ' ($currency)'}",
                        17,
                        amount: true,
                      ),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          dish ? 'Available to order' : 'Open for orders',
                        ),
                        value: enabled,
                        onChanged: saving
                            ? null
                            : (value) => setState(() => enabled = value),
                      ),
                      if (error != null) Text(error!),
                      if (saving)
                        const LinearProgressIndicator()
                      else
                        FilledButton(
                          onPressed: loading || marketError != null
                              ? null
                              : save,
                          child: Text('Save $entity'),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
