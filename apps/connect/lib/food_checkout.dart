import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import 'account_api.dart';
import 'desktop_layout.dart';
import 'food_orders_page.dart';
import 'assets_api.dart' show Json, formatPrice, newClientKey;

const foodPaymentSandbox = bool.fromEnvironment('FOOD_PAYMENT_SANDBOX');

class FoodCheckoutAttempt {
  final key = newClientKey();
  Json? pendingBody;
  Json? reviewedQuote;
}

class FoodCheckout extends StatefulWidget {
  const FoodCheckout({
    super.key,
    required this.restaurantId,
    this.restaurantName,
    required this.market,
    required this.area,
    required this.token,
    required this.quantities,
    required this.attempt,
    required this.onPlaced,
  }) : previousOrderId = null;

  const FoodCheckout.reorder({
    super.key,
    required int orderId,
    required this.restaurantId,
    this.restaurantName,
    required this.market,
    required this.area,
    required this.token,
    required this.attempt,
    required this.onPlaced,
  }) : previousOrderId = orderId,
       quantities = const {};

  final int? previousOrderId;
  final int restaurantId;
  final String? restaurantName;
  final String market, area, token;
  final Map<int, int> quantities;
  final FoodCheckoutAttempt attempt;
  final VoidCallback onPlaced;

  @override
  State<FoodCheckout> createState() => _FoodCheckoutState();
}

class _FoodCheckoutState extends State<FoodCheckout> {
  final address = TextEditingController();
  final form = GlobalKey<FormState>();
  Json? quote, order, payment;
  String? message;
  bool busy = false;

  Json get basket => {
    'market': widget.market,
    'area': widget.area,
    'items': [
      for (final e in widget.quantities.entries)
        {'itemId': e.key, 'quantity': e.value},
    ],
  };

  @override
  void initState() {
    super.initState();
    final body = widget.attempt.pendingBody;
    if (body == null) {
      run(loadQuote);
    } else {
      address.text = body['deliveryAddress'];
      quote = widget.attempt.reviewedQuote;
      message = 'Retry to retrieve your order confirmation.';
    }
  }

  @override
  void dispose() {
    address.dispose();
    super.dispose();
  }

  Future<void> run(Future<void> Function() task) async {
    if (busy) return;
    setState(() {
      busy = true;
      message = null;
    });
    try {
      await task();
    } catch (_) {
      if (mounted) {
        message = widget.attempt.pendingBody != null
            ? 'Confirmation unavailable. Retry to check the same order.'
            : 'Could not reach the service. Please try again.';
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<http.Response> put(String path, [Json? body]) => http
      .put(
        Uri.parse('$apiOrigin/api/v1/me/food/$path'),
        headers: {
          'Authorization': 'Bearer ${widget.token}',
          if (body != null) 'Content-Type': 'application/json',
        },
        body: body == null ? null : jsonEncode(body),
      )
      .timeout(const Duration(seconds: 15));

  void failure(http.Response response, Json data) {
    if (data['code'] == 'BASKET_PRICE_CHANGED') {
      quote = data['currentQuote'] as Json;
      message =
          'The price changed. Review the updated total before placing your order.';
    } else if (data['code'] == 'DISHES_UNAVAILABLE') {
      quote = data['availableItemsQuote'] as Json?;
      message = quote == null
          ? 'These dishes are unavailable. Choose other dishes from the menu.'
          : 'Some dishes are unavailable. Review the remaining items before placing your order.';
    } else {
      message = response.statusCode == 401
          ? 'Your session expired. Sign in again.'
          : data['message'] is String
          ? data['message']
          : 'The request could not be completed.';
    }
  }

  Future<void> loadQuote() async {
    final source = widget.previousOrderId;
    final path = source == null
        ? '/food/restaurants/${widget.restaurantId}/quote'
        : '/me/food/orders/$source/reorder-quote';
    final response = await http
        .post(
          Uri.parse('$apiOrigin/api/v1$path'),
          headers: {
            'Content-Type': 'application/json',
            if (source != null) 'Authorization': 'Bearer ${widget.token}',
          },
          body: jsonEncode(
            source == null
                ? basket
                : {'market': widget.market, 'area': widget.area},
          ),
        )
        .timeout(const Duration(seconds: 15));
    if (!mounted) return;
    final data = jsonDecode(utf8.decode(response.bodyBytes)) as Json;
    if (response.statusCode == 200) {
      quote = data;
    } else {
      failure(response, data);
    }
  }

  Future<void> place() async {
    final accepted = quote!;
    final draft = widget.attempt;
    final body = draft.pendingBody ??= {
      'market': widget.market,
      'area': widget.area,
      'restaurantId': widget.restaurantId,
      'deliveryAddress': address.text.trim(),
      'currency': accepted['currency'],
      'expectedTotal': accepted['total'],
      'items': [
        for (final line in accepted['items'])
          {'itemId': line['itemId'], 'quantity': line['quantity']},
      ],
    };
    draft.reviewedQuote = accepted;
    final response = await put('orders/${draft.key}', body);
    if (!mounted) return;
    final data = jsonDecode(utf8.decode(response.bodyBytes)) as Json;
    if (response.statusCode == 200) {
      order = data;
      draft.pendingBody = null;
      widget.onPlaced();
    } else {
      if (response.statusCode >= 400 && response.statusCode < 500) {
        draft.pendingBody = null;
      }
      failure(response, data);
    }
  }

  Future<void> sandbox() async {
    final path = "orders/${order!['id']}/sandbox-payment";
    final suffix = payment == null ? '' : '/confirmation';
    var response = await put('$path$suffix');
    // If fulfilment closed the order, show the server's final simulation state.
    if (suffix.isNotEmpty && response.statusCode == 409) {
      response = await http
          .get(
            Uri.parse('$apiOrigin/api/v1/me/food/$path'),
            headers: {'Authorization': 'Bearer ${widget.token}'},
          )
          .timeout(const Duration(seconds: 15));
    }
    if (!mounted) return;
    final data = jsonDecode(utf8.decode(response.bodyBytes)) as Json;
    if (response.statusCode == 200) {
      payment = data;
    } else if (response.statusCode == 404) {
      message = 'Sandbox payment is unavailable for this order.';
    } else {
      failure(response, data);
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = order ?? quote;
    final currency = data?['currency'] as String?;
    final theme = Theme.of(context);
    final status = <Widget>[
      if (message != null)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Semantics(liveRegion: true, child: Text(message!)),
        ),
      if (busy) const LinearProgressIndicator(),
    ];
    final items = <Widget>[
      if (data != null)
        for (final item in data['items'])
          Card(
            elevation: 0,
            child: ListTile(
              leading: const Icon(Icons.restaurant_outlined),
              title: Text(item['name']),
              subtitle: Text(
                "${item['quantity']} × ${formatPrice(currency!, item['unitPrice'])}",
              ),
              trailing: Text(formatPrice(currency, item['lineTotal'])),
            ),
          ),
    ];
    final summary = <Widget>[
      if (data != null) ...[
        for (final entry in {
          'Subtotal': 'subtotal',
          'Delivery': 'deliveryFee',
          'Total': 'total',
        }.entries) ...[
          if (entry.key == 'Total') const Divider(),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Row(
              children: [
                Expanded(child: Text(entry.key)),
                Expanded(
                  child: Text(
                    formatPrice(currency!, data[entry.value]),
                    textAlign: TextAlign.end,
                    style: entry.key == 'Total'
                        ? theme.textTheme.titleMedium
                        : null,
                  ),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 12),
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.place_outlined),
          title: Text(order?['deliveryAddress'] ?? widget.area),
          subtitle: Text(order == null ? 'Delivery area' : widget.area),
        ),
      ],
      if (order == null && quote != null)
        Form(
          key: form,
          child: TextFormField(
            controller: address,
            maxLength: 400,
            readOnly: busy || widget.attempt.pendingBody != null,
            decoration: const InputDecoration(
              labelText: 'Delivery address',
              border: OutlineInputBorder(),
            ),
            validator: (v) => (v ?? '').trim().isEmpty
                ? 'Enter your delivery address.'
                : null,
          ),
        ),
      ...status,
      if (!busy)
        if (order == null && quote == null)
          OutlinedButton(
            onPressed: () => run(loadQuote),
            child: const Text('Retry quote'),
          )
        else if (order == null)
          FilledButton(
            onPressed: () {
              if (form.currentState!.validate()) {
                FocusScope.of(context).unfocus();
                run(place);
              }
            },
            child: Text(
              widget.attempt.pendingBody == null
                  ? 'Place order'
                  : 'Retry order',
            ),
          )
        else ...[
          OutlinedButton.icon(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => FoodTrackingPage(
                  orderId: order!['id'],
                  restaurantName:
                      order!['restaurantName'] ?? widget.restaurantName,
                  token: widget.token,
                ),
              ),
            ),
            icon: const Icon(Icons.delivery_dining),
            label: const Text('Track order'),
          ),
          if (foodPaymentSandbox && currency == 'TZS') ...[
            if (payment != null)
              ListTile(
                title: Text("Sandbox payment: ${payment!['status']}"),
                subtitle: SelectableText(payment!['reference']),
              ),
            if (payment == null || payment!['status'] == 'PENDING')
              FilledButton.tonal(
                onPressed: () => run(sandbox),
                child: Text(
                  payment == null
                      ? 'Start sandbox payment'
                      : 'Confirm sandbox payment',
                ),
              ),
          ],
        ],
    ];
    final restaurant =
        order?['restaurantName'] as String? ?? widget.restaurantName;
    final heading = order == null
        ? 'Basket items'
        : "Order #${order!['id']} placed";
    return PopScope(
      canPop: !busy,
      child: Scaffold(
        appBar: AppBar(
          title: Text(order == null ? 'Your basket' : 'Order receipt'),
        ),
        body: SafeArea(
          child: isDesktop(context) && data != null
              ? DesktopBrowse(
                  filterTitle: 'Order summary',
                  filters: summary,
                  heading: MarketplaceBanner(
                    title: restaurant ?? heading,
                    photo: 'assets/food-pasta.jpg',
                  ),
                  results: [
                    if (restaurant != null) ...[
                      Text(heading, style: theme.textTheme.titleLarge),
                      const SizedBox(height: 12),
                    ],
                    ...items,
                  ],
                )
              : Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 620),
                    child: ListView(
                      padding: const EdgeInsets.all(20),
                      children: [
                        if (data != null) ...[
                          Text(heading, style: theme.textTheme.headlineSmall),
                          if (restaurant != null) Text(restaurant),
                          const SizedBox(height: 12),
                          ...items,
                          const SizedBox(height: 12),
                        ],
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: summary,
                        ),
                      ],
                    ),
                  ),
                ),
        ),
      ),
    );
  }
}
