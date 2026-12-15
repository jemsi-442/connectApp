import 'dart:convert';

import 'package:flutter/material.dart';
import 'browser_text_selection.dart';
import 'package:http/http.dart' as http;

import 'account_api.dart';
import 'desktop_layout.dart';
import 'food_checkout.dart';
import 'service_requests_page.dart' show openFoodOrderMessages;
import 'assets_api.dart' show Json, formatPrice;

const _statuses = {
  'PLACED': 'Order placed',
  'CONFIRMED': 'Confirmed by restaurant',
  'REJECTED': 'Declined by restaurant',
  'PREPARING': 'Preparing',
  'OUT_FOR_DELIVERY': 'Out for delivery',
  'DELIVERED': 'Delivered',
};

String foodOrderStatus(String status) => _statuses[status] ?? status;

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
  Map<String, String>? query,
}) async {
  final collection = incoming ? 'incoming-orders' : 'orders';
  final uri = Uri.parse(
    '$apiOrigin/api/v1/me/food/$collection$path',
  ).replace(queryParameters: query);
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

String _orderTime(BuildContext context, String value) {
  final date = DateTime.parse(value).toLocal();
  final locale = MaterialLocalizations.of(context);
  return '${locale.formatMediumDate(date)} · ${locale.formatTimeOfDay(TimeOfDay.fromDateTime(date), alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context))}';
}

enum _OrderView {
  all('All orders', '', Icons.receipt_long_outlined),
  active('Active orders', '/active', Icons.schedule_outlined),
  kitchen('Kitchen queue', '/kitchen', Icons.restaurant_menu),
  deliveries('Deliveries', '/deliveries', Icons.local_shipping_outlined);

  const _OrderView(this.label, this.path, this.icon);
  final String label;
  final String path;
  final IconData icon;

  String get cursorParameter => switch (this) {
    _OrderView.all || _OrderView.active => 'before',
    _OrderView.kitchen || _OrderView.deliveries => 'after',
  };

  bool includes(String status) => switch (this) {
    _OrderView.all => true,
    _OrderView.active =>
      status == 'PLACED' ||
          status == 'CONFIRMED' ||
          status == 'PREPARING' ||
          status == 'OUT_FOR_DELIVERY',
    _OrderView.kitchen => status == 'CONFIRMED' || status == 'PREPARING',
    _OrderView.deliveries => status == 'OUT_FOR_DELIVERY',
  };
}

class FoodOrdersPage extends StatefulWidget {
  const FoodOrdersPage({super.key, required this.token, this.incoming = false});
  final bool incoming;
  final String token;

  @override
  State<FoodOrdersPage> createState() => _FoodOrdersPageState();
}

class _FoodOrdersPageState extends State<FoodOrdersPage> {
  final items = <Json>[];
  final reorderAttempts = <int, FoodCheckoutAttempt>{};
  int? next;
  var view = _OrderView.all;
  int requestId = 0;
  bool loading = false;
  bool retryMore = false;
  String? error;

  @override
  void initState() {
    super.initState();
    load();
  }

  void selectView(_OrderView value) {
    if (view == value) return;
    setState(() {
      view = value;
      items.clear();
      next = null;
      loading = false;
    });
    load();
  }

  Future<void> load({bool more = false}) async {
    if (loading) return;
    final request = ++requestId;
    setState(() {
      loading = true;
      error = null;
      retryMore = more;
    });
    try {
      final page = await _orders(
        widget.token,
        incoming: widget.incoming,
        path: view.path,
        query: more ? {view.cursorParameter: next!.toString()} : null,
      );
      if (!mounted || request != requestId) return;
      final rows = (page['items'] as List).cast<Json>();
      setState(() {
        if (!more) items.clear();
        items.addAll(rows);
        next = page['nextCursor'] as int?;
      });
    } catch (e) {
      if (mounted && request == requestId) setState(() => error = _error(e));
    } finally {
      if (mounted && request == requestId) setState(() => loading = false);
    }
  }

  Future<void> reorder(Json order) async {
    final id = order['id'] as int;
    final attempt = reorderAttempts.putIfAbsent(id, FoodCheckoutAttempt.new);
    var placed = false;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => FoodCheckout.reorder(
          orderId: id,
          restaurantId: order['restaurantId'],
          restaurantName: order['restaurantName'],
          market: order['marketCode'],
          area: order['area'],
          token: widget.token,
          attempt: attempt,
          onPlaced: () => placed = true,
        ),
      ),
    );
    if (!mounted) return;
    if (attempt.pendingBody == null) reorderAttempts.remove(id);
    if (placed) await load();
  }

  Future<void> track(Json order) async {
    Json? latest;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => FoodTrackingPage(
          orderId: order['id'],
          restaurantName: order['restaurantName'],
          incoming: widget.incoming,
          token: widget.token,
          onUpdate: (tracking) => latest = tracking,
        ),
      ),
    );
    final tracking = latest;
    if (!mounted || tracking == null) return;
    final status = tracking['status'] as String;
    setState(() {
      if (!view.includes(status)) {
        items.removeWhere((item) => item['id'] == order['id']);
        return;
      }
      for (final item in items.where((item) => item['id'] == order['id'])) {
        item['status'] = status;
        if (view == _OrderView.active) {
          item['statusChangedAt'] =
              (tracking['history'] as List).last['occurredAt'];
        }
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final wide =
        isWideWeb(context) && MediaQuery.textScalerOf(context).scale(16) <= 24;
    return Scaffold(
      appBar: connectPageBar(
        context,
        waterfront: true,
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
            constraints: BoxConstraints(maxWidth: wide ? 1040 : 640),
            child: Column(
              children: [
                Padding(
                  padding: EdgeInsets.fromLTRB(16, wide ? 24 : 8, 16, 0),
                  child: SegmentedButton<_OrderView>(
                    showSelectedIcon: false,
                    segments: [
                      for (final option
                          in widget.incoming
                              ? const [
                                  _OrderView.all,
                                  _OrderView.kitchen,
                                  _OrderView.deliveries,
                                ]
                              : const [_OrderView.all, _OrderView.active])
                        ButtonSegment(value: option, label: Text(option.label)),
                    ],
                    selected: {view},
                    onSelectionChanged: (selection) =>
                        selectView(selection.single),
                  ),
                ),
                Expanded(
                  child: ListView(
                    key: ValueKey(view),
                    padding: const EdgeInsets.all(16),
                    children: [
                      for (final order in items)
                        Card(
                          margin: wide
                              ? const EdgeInsets.only(bottom: 12)
                              : null,
                          child: ListTile(
                            contentPadding: wide
                                ? const EdgeInsets.symmetric(
                                    horizontal: 24,
                                    vertical: 10,
                                  )
                                : null,
                            titleTextStyle: wide
                                ? Theme.of(context).textTheme.titleLarge
                                : null,
                            leading: wide
                                ? CircleAvatar(child: Icon(view.icon))
                                : Icon(view.icon),
                            title: Text(order['restaurantName']),
                            subtitle: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  "Order #${order['id']} · ${foodOrderStatus(order['status'])}",
                                ),
                                if (view == _OrderView.kitchen)
                                  for (final item in order['items'] as List)
                                    Text(
                                      "${item['quantity']} × ${item['name']}",
                                    )
                                else if (view == _OrderView.deliveries) ...[
                                  Text(order['area']),
                                  Text(
                                    "Dispatched ${_orderTime(context, order['dispatchedAt'])}",
                                  ),
                                ] else ...[
                                  if (!wide)
                                    Text(
                                      formatPrice(
                                        order['currency'],
                                        order['total'],
                                      ),
                                    ),
                                  if (view == _OrderView.active)
                                    Text(
                                      "Updated ${_orderTime(context, order['statusChangedAt'])}",
                                    ),
                                ],
                                if (!widget.incoming &&
                                    view == _OrderView.all &&
                                    (order['status'] == 'DELIVERED' ||
                                        order['status'] == 'REJECTED'))
                                  TextButton.icon(
                                    onPressed: loading
                                        ? null
                                        : () => reorder(order),
                                    icon: const Icon(Icons.replay),
                                    label: const Text('Order again'),
                                  ),
                              ],
                            ),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (wide &&
                                    (view == _OrderView.all ||
                                        view == _OrderView.active)) ...[
                                  Text(
                                    formatPrice(
                                      order['currency'],
                                      order['total'],
                                    ),
                                    style: Theme.of(
                                      context,
                                    ).textTheme.titleMedium,
                                  ),
                                  const SizedBox(width: 20),
                                ],
                                const Icon(Icons.chevron_right),
                              ],
                            ),
                            onTap: loading ? null : () => track(order),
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
                      ] else if (items.isEmpty && next == null)
                        Text(switch (view) {
                          _OrderView.deliveries =>
                            'No orders out for delivery.',
                          _OrderView.kitchen => 'No orders to prepare.',
                          _OrderView.active => 'No active orders.',
                          _OrderView.all =>
                            widget.incoming
                                ? 'Your restaurants have no orders yet.'
                                : 'You have no food orders yet.',
                        })
                      else if (next != null)
                        TextButton(
                          onPressed: () => load(more: true),
                          child: const Text('More orders'),
                        ),
                    ],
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

class _SavedFoodReceipt extends StatefulWidget {
  const _SavedFoodReceipt({required this.orderId, required this.token});
  final int orderId;
  final String token;

  @override
  State<_SavedFoodReceipt> createState() => _SavedFoodReceiptState();
}

class _SavedFoodReceiptState extends State<_SavedFoodReceipt> {
  late Future<Json> receipt = load();
  late Future<Json?> payment = loadPayment();
  Future<Json> load() =>
      _orders(widget.token, incoming: false, path: '/${widget.orderId}');

  Future<Json?> loadPayment() async {
    final response = await readSandboxPayment(widget.orderId, widget.token);
    if (response.statusCode == 404) return null;
    if (response.statusCode != 200) {
      throw const AccountError('Could not load payment details.');
    }
    return jsonDecode(utf8.decode(response.bodyBytes)) as Json;
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: connectPageBar(
      context,
      waterfront: true,
      title: const Text('Order receipt'),
      actions: [
        CopyOrderDetailButton(
          label: 'Copy order number',
          value: widget.orderId.toString(),
        ),
      ],
    ),
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: isWideWeb(context) ? double.infinity : 640,
          ),
          child: FutureBuilder<Json>(
            future: receipt,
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
                      onPressed: () => setState(() {
                        receipt = load();
                      }),
                      child: const Text('Try again'),
                    ),
                  ],
                );
              }
              final order = snapshot.requireData;
              final theme = Theme.of(context).textTheme;
              final heading = Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(order['restaurantName'], style: theme.headlineSmall),
                  Text(
                    "Order #${widget.orderId} · ${_orderTime(context, order['createdAt'])}",
                  ),
                ],
              );
              final summary = <Widget>[
                ...foodReceiptTotals(context, order),
                const Divider(),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.place_outlined),
                  title: const Text('Delivery address'),
                  subtitle: Text(order['deliveryAddress']),
                ),
                if (foodPaymentSandbox && order['currency'] == 'TZS')
                  FutureBuilder<Json?>(
                    future: payment,
                    builder: (context, snapshot) {
                      if (snapshot.connectionState != ConnectionState.done) {
                        return const LinearProgressIndicator();
                      }
                      if (snapshot.hasError) {
                        return TextButton(
                          onPressed: () => setState(() {
                            payment = loadPayment();
                          }),
                          child: const Text('Retry payment details'),
                        );
                      }
                      final details = snapshot.data;
                      return details == null
                          ? const SizedBox.shrink()
                          : sandboxPaymentDetails(details);
                    },
                  ),
              ];
              final items = foodReceiptItems(order);
              if (isWideWeb(context)) {
                return DesktopBrowse(
                  filterTitle: 'Order summary',
                  filters: summary,
                  heading: heading,
                  results: items,
                );
              }
              return ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  heading,
                  const SizedBox(height: 20),
                  ...items,
                  const SizedBox(height: 16),
                  ...summary,
                ],
              );
            },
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
    this.fromMessages = false,
    this.restaurantName,
    this.onUpdate,
    required this.token,
  });
  final int orderId;
  final bool incoming;
  final bool fromMessages;
  final String? restaurantName;
  final ValueChanged<Json>? onUpdate;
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
      widget.onUpdate?.call(data);
    }
    return data;
  }

  void refresh() {
    final updated = fetch();
    setState(() {
      tracking = updated;
    });
  }

  Widget receiptButton() => OutlinedButton.icon(
    onPressed: () => Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) =>
            _SavedFoodReceipt(orderId: widget.orderId, token: widget.token),
      ),
    ),
    icon: const Icon(Icons.receipt_long_outlined),
    label: const Text('View receipt'),
  );

  Future<void> changeStatus(String status) async {
    if (updating || !widget.incoming) return;
    setState(() => updating = true);
    try {
      if (status == 'REJECTED') {
        final confirmed = await showDialog<bool>(
          context: context,
          builder: (context) => connectAlertDialog(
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
      widget.onUpdate?.call(data);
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

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: connectPageBar(
      context,
      waterfront: true,
      title: Text('Order #${widget.orderId}'),
      actions: [
        CopyOrderDetailButton(
          label: 'Copy order number',
          value: widget.orderId.toString(),
        ),
        if (!widget.fromMessages)
          IconButton(
            tooltip: 'Order messages',
            icon: const Icon(Icons.chat_bubble_outline),
            onPressed: updating
                ? null
                : () => openFoodOrderMessages(
                    context,
                    token: widget.token,
                    orderId: widget.orderId,
                  ),
          ),
        IconButton(
          tooltip: 'Refresh tracking',
          onPressed: updating ? null : refresh,
          icon: const Icon(Icons.refresh),
        ),
      ],
    ),
    body: SafeArea(
      child: FutureBuilder<Json>(
        future: tracking,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(_error(snapshot.error!)),
                  TextButton(
                    onPressed: refresh,
                    child: const Text('Try again'),
                  ),
                  if (!widget.incoming) receiptButton(),
                ],
              ),
            );
          }
          final data = snapshot.requireData;
          final status = data['status'] as String;
          final history = (data['history'] as List)
              .cast<Json>()
              .reversed
              .toList();
          final theme = Theme.of(context);
          final merchant = widget.incoming ? receipt : null;
          final restaurant =
              merchant?['restaurantName'] ?? widget.restaurantName;
          final details = <Widget>[
            if (restaurant != null)
              Text(restaurant, style: theme.textTheme.titleLarge),
            if (!widget.incoming) receiptButton(),
            if (merchant != null) ...[
              const SizedBox(height: 12),
              for (final item in merchant['items'] as List)
                Text("${item['quantity']} × ${item['name']}"),
              const Divider(),
              Text(
                "Total · ${formatPrice(merchant['currency'], merchant['total'])}",
              ),
              const SizedBox(height: 8),
              Text("Deliver to ${merchant['deliveryAddress']}"),
              for (final next
                  in (data['allowedNextStatuses'] as List).whereType<String>())
                if (_actions.containsKey(next))
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: next == 'REJECTED'
                        ? OutlinedButton(
                            onPressed: updating
                                ? null
                                : () => changeStatus(next),
                            child: Text(_actions[next]!),
                          )
                        : FilledButton(
                            onPressed: updating
                                ? null
                                : () => changeStatus(next),
                            child: Text(_actions[next]!),
                          ),
                  ),
            ],
          ];
          final timeline = Card(
            color: theme.colorScheme.surface,
            margin: EdgeInsets.zero,
            elevation: 0,
            child: Column(
              children: [
                for (final (index, event) in history.indexed) ...[
                  if (index > 0) const Divider(height: 1, indent: 72),
                  ListTile(
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 4,
                    ),
                    leading: CircleAvatar(
                      backgroundColor: index == 0
                          ? theme.colorScheme.primaryContainer
                          : theme.colorScheme.surfaceContainerHighest,
                      child: Icon(_statusIcon(event['status']), size: 20),
                    ),
                    title: Text(_statuses[event['status']] ?? event['status']),
                    subtitle: Text(_orderTime(context, event['occurredAt'])),
                  ),
                ],
                if (history.isEmpty)
                  const ListTile(title: Text('No tracking events yet.')),
              ],
            ),
          );
          if (isDesktop(context)) {
            return DesktopBrowse(
              filterTitle: 'Current status',
              filters: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: CircleAvatar(
                    backgroundColor: theme.colorScheme.primaryContainer,
                    child: Icon(_statusIcon(status)),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  _statuses[status] ?? status,
                  style: theme.textTheme.headlineSmall,
                ),
                if (history.isNotEmpty)
                  Text(_orderTime(context, history.first['occurredAt'])),
                if (details.isNotEmpty) ...[
                  const Divider(height: 32),
                  ...details,
                ],
              ],
              resultsTitle: 'Order history',
              results: [timeline],
            );
          }
          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  if (details.isNotEmpty) ...[
                    ...details,
                    const SizedBox(height: 16),
                  ],
                  Text('Order tracking', style: theme.textTheme.headlineSmall),
                  const SizedBox(height: 12),
                  if (history.isEmpty) Text(_statuses[status] ?? status),
                  timeline,
                ],
              ),
            ),
          );
        },
      ),
    ),
  );
}

IconData _statusIcon(String status) => switch (status) {
  'PLACED' => Icons.receipt_long_outlined,
  'CONFIRMED' => Icons.task_alt,
  'PREPARING' => Icons.restaurant_menu,
  'OUT_FOR_DELIVERY' => Icons.delivery_dining,
  'DELIVERED' => Icons.check_circle_outline,
  'REJECTED' => Icons.cancel_outlined,
  _ => Icons.schedule_outlined,
};
