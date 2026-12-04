import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import 'account_api.dart';
import 'assets_api.dart' show Json, formatPrice;

const _statuses = {
  'PLACED': 'Order placed',
  'CONFIRMED': 'Confirmed by restaurant',
  'REJECTED': 'Declined by restaurant',
  'PREPARING': 'Preparing',
  'OUT_FOR_DELIVERY': 'Out for delivery',
  'DELIVERED': 'Delivered',
};

Future<Json> _orders(String token, {String path = '', int? before}) async {
  final uri = Uri.parse('$apiOrigin/api/v1/me/food/orders$path').replace(
    queryParameters: before == null ? null : {'before': before.toString()},
  );
  final response = await http
      .get(uri, headers: {'Authorization': 'Bearer $token'})
      .timeout(const Duration(seconds: 15));
  if (response.statusCode == 401) {
    throw const AccountError('Sign in again to view your orders.');
  }
  if (response.statusCode == 404) {
    throw const AccountError('This order is unavailable.');
  }
  if (response.statusCode != 200) {
    throw const AccountError('Could not load your orders.');
  }
  return jsonDecode(utf8.decode(response.bodyBytes)) as Json;
}

String _error(Object e) => e is AccountError
    ? e.message
    : 'Could not load order updates. Please try again.';

class FoodOrdersPage extends StatefulWidget {
  const FoodOrdersPage({super.key, required this.token});
  final String token;

  @override
  State<FoodOrdersPage> createState() => _FoodOrdersPageState();
}

class _FoodOrdersPageState extends State<FoodOrdersPage> {
  final items = <Json>[];
  int? next;
  bool loading = false;
  bool retryMore = false;
  String? error;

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
      final page = await _orders(widget.token, before: more ? next : null);
      if (!mounted) return;
      final rows = (page['items'] as List).cast<Json>();
      setState(() {
        if (!more) items.clear();
        items.addAll(rows);
        next = page['nextCursor'] as int?;
      });
    } catch (e) {
      if (mounted) setState(() => error = _error(e));
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> track(Json order) async {
    String? latest;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => FoodTrackingPage(
          orderId: order['id'],
          token: widget.token,
          onUpdate: (status) => latest = status,
        ),
      ),
    );
    if (mounted && latest != null) setState(() => order['status'] = latest);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('My food orders'),
      actions: [
        IconButton(
          tooltip: 'Refresh orders',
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
              for (final order in items)
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.receipt_long_outlined),
                    title: Text(order['restaurantName']),
                    subtitle: Text(
                      "Order #${order['id']} · ${_statuses[order['status']] ?? order['status']}\n${formatPrice(order['currency'], order['total'])}",
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => track(order),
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
                const Text('You have no food orders yet.')
              else if (next != null)
                TextButton(
                  onPressed: () => load(more: true),
                  child: const Text('More orders'),
                ),
            ],
          ),
        ),
      ),
    ),
  );
}

class FoodTrackingPage extends StatefulWidget {
  const FoodTrackingPage({
    super.key,
    required this.orderId,
    this.onUpdate,
    required this.token,
  });
  final int orderId;
  final ValueChanged<String>? onUpdate;
  final String token;

  @override
  State<FoodTrackingPage> createState() => _FoodTrackingPageState();
}

class _FoodTrackingPageState extends State<FoodTrackingPage> {
  late Future<Json> tracking = fetch();
  int revision = 0;
  Future<Json> fetch() async {
    final request = ++revision;
    final data = await _orders(
      widget.token,
      path: '/${widget.orderId}/tracking',
    );
    if (mounted && request == revision) {
      widget.onUpdate?.call(data['status'] as String);
    }
    return data;
  }

  void refresh() {
    final updated = fetch();
    setState(() {
      tracking = updated;
    });
  }

  String time(String value) {
    final date = DateTime.parse(value).toLocal();
    final locale = MaterialLocalizations.of(context);
    return '${locale.formatMediumDate(date)} · ${locale.formatTimeOfDay(TimeOfDay.fromDateTime(date), alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context))}';
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text('Order #${widget.orderId}'),
      actions: [
        IconButton(
          tooltip: 'Refresh tracking',
          onPressed: refresh,
          icon: const Icon(Icons.refresh),
        ),
      ],
    ),
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: FutureBuilder<Json>(
            future: tracking,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const Center(child: CircularProgressIndicator());
              }
              if (snapshot.hasError) {
                return Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(_error(snapshot.error!)),
                    TextButton(
                      onPressed: refresh,
                      child: const Text('Try again'),
                    ),
                  ],
                );
              }
              final data = snapshot.requireData;
              final history = (data['history'] as List).cast<Json>().reversed;
              return ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Text(
                    'Order tracking',
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 12),
                  for (final event in history)
                    Card(
                      child: ListTile(
                        leading: Icon(
                          event['status'] == data['status']
                              ? Icons.radio_button_checked
                              : Icons.check,
                        ),
                        title: Text(
                          _statuses[event['status']] ?? event['status'],
                        ),
                        subtitle: Text(time(event['occurredAt'])),
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      ),
    ),
  );
}
