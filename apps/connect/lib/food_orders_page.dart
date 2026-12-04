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

const _actions = {
  'CONFIRMED': 'Accept order',
  'REJECTED': 'Decline order',
  'PREPARING': 'Start preparing',
  'OUT_FOR_DELIVERY': 'Mark out for delivery',
  'DELIVERED': 'Mark as delivered',
};

Future<Json> _orders(
  String token, {
  required bool incoming,
  String path = '',
  int? before,
}) async {
  final collection = incoming ? 'incoming-orders' : 'orders';
  final uri = Uri.parse('$apiOrigin/api/v1/me/food/$collection$path').replace(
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
  const FoodOrdersPage({super.key, required this.token, this.incoming = false});
  final bool incoming;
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
      final page = await _orders(
        widget.token,
        incoming: widget.incoming,
        before: more ? next : null,
      );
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
          incoming: widget.incoming,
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
      title: Text(widget.incoming ? 'Restaurant orders' : 'My food orders'),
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
                Text(
                  widget.incoming
                      ? 'Your restaurants have no orders yet.'
                      : 'You have no food orders yet.',
                )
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
    this.incoming = false,
    this.onUpdate,
    required this.token,
  });
  final int orderId;
  final bool incoming;
  final ValueChanged<String>? onUpdate;
  final String token;

  @override
  State<FoodTrackingPage> createState() => _FoodTrackingPageState();
}

class _FoodTrackingPageState extends State<FoodTrackingPage> {
  late Future<Json> tracking = fetch();
  int revision = 0;
  Json? receipt;
  bool updating = false;
  Future<Json> fetch() async {
    final request = ++revision;
    if (widget.incoming && receipt == null) {
      receipt = await _orders(
        widget.token,
        incoming: true,
        path: '/${widget.orderId}',
      );
    }
    final data = await _orders(
      widget.token,
      incoming: widget.incoming,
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

  Future<void> changeStatus(String status) async {
    if (updating || !widget.incoming) return;
    setState(() => updating = true);
    try {
      if (status == 'REJECTED') {
        final confirmed = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: Text('Decline order #${widget.orderId}?'),
            content: const Text(
              'The customer will see that the restaurant declined this order.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Keep order'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Decline order'),
              ),
            ],
          ),
        );
        if (!mounted || confirmed != true) return;
      }
      final response = await http
          .put(
            Uri.parse(
              '$apiOrigin/api/v1/me/food/incoming-orders/${widget.orderId}/status',
            ),
            headers: {
              'Authorization': 'Bearer ${widget.token}',
              'Content-Type': 'application/json',
            },
            body: jsonEncode({'status': status}),
          )
          .timeout(const Duration(seconds: 15));
      if (!mounted) return;
      if (response.statusCode == 409) {
        throw const AccountError(
          'The order changed. Checking its latest status.',
        );
      }
      if (response.statusCode != 200) {
        throw const AccountError(
          'Could not confirm the update. Checking the order status.',
        );
      }
      final data = jsonDecode(utf8.decode(response.bodyBytes)) as Json;
      widget.onUpdate?.call(data['status'] as String);
      setState(() {
        tracking = Future.value(data);
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            e is AccountError
                ? e.message
                : 'Could not confirm the update. Checking the order status.',
          ),
        ),
      );
      refresh();
    } finally {
      if (mounted) setState(() => updating = false);
    }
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
          onPressed: updating ? null : refresh,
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
                  if (widget.incoming && receipt != null) ...[
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              receipt!['restaurantName'],
                              style: Theme.of(context).textTheme.titleLarge,
                            ),
                            const SizedBox(height: 12),
                            for (final item in receipt!['items'] as List)
                              Text("${item['quantity']} × ${item['name']}"),
                            const Divider(),
                            Text(
                              "Total · ${formatPrice(receipt!['currency'], receipt!['total'])}",
                            ),
                            const SizedBox(height: 8),
                            Text("Deliver to ${receipt!['deliveryAddress']}"),
                          ],
                        ),
                      ),
                    ),
                    for (final status
                        in (data['allowedNextStatuses'] as List)
                            .whereType<String>())
                      if (_actions.containsKey(status))
                        status == 'REJECTED'
                            ? OutlinedButton(
                                onPressed: updating
                                    ? null
                                    : () => changeStatus(status),
                                child: Text(_actions[status]!),
                              )
                            : FilledButton(
                                onPressed: updating
                                    ? null
                                    : () => changeStatus(status),
                                child: Text(_actions[status]!),
                              ),
                    const SizedBox(height: 16),
                  ],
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
