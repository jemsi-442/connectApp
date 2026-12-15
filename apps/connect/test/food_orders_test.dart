import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:jaytrix_connect/food_checkout.dart' show foodPaymentSandbox;
import 'package:jaytrix_connect/food_orders_page.dart';

void main() {
  testWidgets(
    'tracking keeps the latest event and order context across widths',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1280, 800);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      var reads = 0;
      var receiptReads = 0;
      var paymentReads = 0;
      await http.runWithClient(
        () async {
          await tester.pumpWidget(
            const MaterialApp(
              home: FoodTrackingPage(
                orderId: 7,
                token: 'buyer',
                restaurantName: 'Harbour Kitchen',
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(
            tester.getCenter(find.text('Current status')).dx,
            lessThan(tester.getCenter(find.text('Order history')).dx),
          );
          expect(find.text('Out for delivery'), findsNWidgets(2));
          expect(find.text('Harbour Kitchen'), findsOneWidget);
          expect(find.text('Mark as delivered'), findsNothing);
          expect(
            tester.getCenter(find.text('Preparing')).dy,
            lessThan(tester.getCenter(find.text('Order placed')).dy),
          );
          tester.view.physicalSize = const Size(390, 800);
          await tester.pumpAndSettle();
          expect(find.text('Order tracking'), findsOneWidget);
          expect(find.text('Out for delivery'), findsOneWidget);
          expect(find.text('Harbour Kitchen'), findsOneWidget);
          expect(reads, 1);
          await tester.tap(find.byTooltip('Refresh tracking'));
          await tester.pumpAndSettle();
          expect(find.text('Delivered'), findsOneWidget);
          expect(reads, 2);
          expect(receiptReads, 0);
          await tester.tap(find.text('View receipt'));
          await tester.pumpAndSettle();
          await tester.tap(find.text('Try again'));
          await tester.pumpAndSettle();
          expect(find.text('Order receipt'), findsOneWidget);
          expect(find.text('2 × TZS 3,000'), findsOneWidget);
          expect(find.text('TZS 7,250'), findsOneWidget);
          expect(find.text('Garden Road'), findsOneWidget);
          if (foodPaymentSandbox) {
            await tester.ensureVisible(find.text('Retry payment details'));
            await tester.tap(find.text('Retry payment details'));
            await tester.pumpAndSettle();
            expect(find.text('saved-ref-7'), findsOneWidget);
            expect(find.byTooltip('Copy payment reference'), findsOneWidget);
          }
          tester.view.physicalSize = const Size(1280, 800);
          await tester.pumpAndSettle();
          expect(find.text('Pilau'), findsOneWidget);
          expect(receiptReads, 2);
          expect(paymentReads, foodPaymentSandbox ? 2 : 0);
          await tester.pageBack();
          await tester.pumpAndSettle();
          expect(find.text('Order history'), findsOneWidget);
          expect(reads, 2);
        },
        () => MockClient((request) async {
          if (foodPaymentSandbox &&
              request.url.path == '/api/v1/me/food/orders/7/sandbox-payment') {
            expect(request.method, 'GET');
            expect(request.headers['Authorization'], 'Bearer buyer');
            if (++paymentReads == 1) return http.Response('', 503);
            return http.Response(
              '{"status":"CONFIRMED","reference":"saved-ref-7"}',
              200,
            );
          }
          if (request.url.path == '/api/v1/me/food/orders/7') {
            expect(request.method, 'GET');
            expect(request.headers['Authorization'], 'Bearer buyer');
            if (++receiptReads == 1) return http.Response('', 503);
            return http.Response(
              jsonEncode({
                'restaurantName': 'Harbour Kitchen',
                'createdAt': '2026-12-01T10:00:00Z',
                'currency': 'TZS',
                'deliveryAddress': 'Garden Road',
                'subtotal': '6000',
                'deliveryFee': '1250',
                'total': '7250',
                'items': [
                  {
                    'name': 'Pilau',
                    'quantity': 2,
                    'unitPrice': '3000',
                    'lineTotal': '6000',
                  },
                ],
              }),
              200,
            );
          }
          expect(request.url.path, '/api/v1/me/food/orders/7/tracking');
          reads++;
          final statuses = [
            'PLACED',
            'PREPARING',
            'OUT_FOR_DELIVERY',
            if (reads > 1) 'DELIVERED',
          ];
          return http.Response(
            jsonEncode({
              'status': statuses.last,
              'history': [
                for (final (index, status) in statuses.indexed)
                  {'status': status, 'occurredAt': '2026-12-01T10:0$index:00Z'},
              ],
            }),
            200,
          );
        }),
      );
    },
  );

  testWidgets('older orders survive a page retry and a tracking update', (
    tester,
  ) async {
    var olderRequests = 0;
    await http.runWithClient(
      () async {
        await tester.pumpWidget(
          const MaterialApp(home: FoodOrdersPage(token: 'buyer')),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('More orders'));
        await tester.pumpAndSettle();
        expect(find.text('Kitchen 2'), findsOneWidget);
        await tester.tap(find.text('Try again'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Kitchen 1'));
        await tester.pumpAndSettle();
        expect(find.text('Out for delivery'), findsOneWidget);
        expect(find.text('Mark as delivered'), findsNothing);
        await tester.tap(find.byTooltip('Refresh tracking'));
        await tester.pumpAndSettle();
        expect(find.text('Out for delivery'), findsOneWidget);
        await tester.pageBack();
        await tester.pumpAndSettle();
        expect(find.text('Kitchen 2'), findsOneWidget);
        expect(
          find.textContaining('Order #1 · Out for delivery'),
          findsOneWidget,
        );
        expect(olderRequests, 2);
      },
      () => MockClient((request) async {
        expect(request.headers['Authorization'], 'Bearer buyer');
        if (request.url.path.endsWith('/1/tracking')) {
          return http.Response(
            jsonEncode({
              'status': 'OUT_FOR_DELIVERY',
              'allowedNextStatuses': ['DELIVERED'],
              'history': [
                {
                  'status': 'OUT_FOR_DELIVERY',
                  'occurredAt': '2026-12-01T10:00:00Z',
                },
              ],
            }),
            200,
          );
        }
        expect(request.url.path, '/api/v1/me/food/orders');
        final older = request.url.queryParameters['before'] == '2';
        if (older && ++olderRequests == 1) return http.Response('', 503);
        final id = older ? 1 : 2;
        return http.Response(
          jsonEncode({
            'items': [
              {
                'id': id,
                'restaurantName': 'Kitchen $id',
                'currency': 'TZS',
                'total': '4250',
                'status': 'PLACED',
              },
            ],
            'nextCursor': older ? null : 2,
          }),
          200,
        );
      }),
    );
  });

  testWidgets(
    'a restaurant can cancel a decline and recover from a stale action',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1280, 800);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      var writes = 0;
      var status = 'PLACED';
      Map<String, dynamic> timeline() => {
        'status': status,
        'allowedNextStatuses': status == 'PLACED'
            ? ['CONFIRMED', 'REJECTED']
            : [],
        'history': [
          {'status': status, 'occurredAt': '2026-12-01T10:00:00Z'},
        ],
      };
      await http.runWithClient(
        () async {
          await tester.pumpWidget(
            const MaterialApp(
              home: FoodTrackingPage(
                orderId: 1,
                token: 'merchant',
                incoming: true,
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(find.text('2 × Pilau'), findsOneWidget);
          await tester.tap(find.text('Decline order'));
          await tester.pumpAndSettle();
          await tester.tap(find.text('Keep order'));
          await tester.pumpAndSettle();
          expect(writes, 0);
          await tester.tap(find.text('Accept order'));
          await tester.pumpAndSettle();
          expect(writes, 1);
          expect(find.text('Declined by restaurant'), findsNWidgets(2));
          expect(find.text('Accept order'), findsNothing);
        },
        () => MockClient((request) async {
          const path = '/api/v1/me/food/incoming-orders/1';
          expect(request.headers['Authorization'], 'Bearer merchant');
          if (request.url.path == path) {
            return http.Response(
              jsonEncode({
                'restaurantName': 'Kitchen',
                'items': [
                  {'quantity': 2, 'name': 'Pilau'},
                ],
                'total': '6000',
                'currency': 'TZS',
                'deliveryAddress': 'Garden Road',
              }),
              200,
            );
          }
          if (request.url.path == '$path/tracking') {
            return http.Response(jsonEncode(timeline()), 200);
          }
          expect(request.url.path, '$path/status');
          expect(request.method, 'PUT');
          expect(jsonDecode(request.body), {'status': 'CONFIRMED'});
          writes++;
          status = 'REJECTED';
          return http.Response('', 409);
        }),
      );
    },
  );

  testWidgets(
    'the kitchen queue keeps its tickets when all orders responds late',
    (tester) async {
      final allOrders = Completer<http.Response>();
      final kitchenQueries = <Map<String, String>>[];
      await http.runWithClient(
        () async {
          await tester.pumpWidget(
            const MaterialApp(
              home: FoodOrdersPage(token: 'merchant', incoming: true),
            ),
          );
          await tester.tap(find.text('Kitchen queue'));
          await tester.pumpAndSettle();
          expect(find.text('2 × Pilau'), findsOneWidget);
          allOrders.complete(
            http.Response('{"items":[],"nextCursor":null}', 200),
          );
          await tester.pumpAndSettle();
          expect(find.textContaining('Order #4'), findsOneWidget);
          await tester.tap(find.text('More orders'));
          await tester.pumpAndSettle();
          expect(find.text('1 × Rice'), findsOneWidget);
          expect(find.text('2 × Pilau'), findsOneWidget);
          expect(kitchenQueries, [
            isEmpty,
            {'after': '4'},
          ]);
          await tester.tap(find.byTooltip('Refresh orders'));
          await tester.pumpAndSettle();
          expect(kitchenQueries.last, isEmpty);
          expect(find.text('1 × Rice'), findsNothing);
        },
        () => MockClient((request) async {
          const base = '/api/v1/me/food/incoming-orders';
          expect(request.headers['Authorization'], 'Bearer merchant');
          if (request.url.path == base) return allOrders.future;
          expect(request.url.path, '$base/kitchen');
          kitchenQueries.add(request.url.queryParameters);
          final first = request.url.queryParameters.isEmpty;
          return http.Response(
            jsonEncode({
              'items': [
                {
                  'id': first ? 4 : 9,
                  'restaurantName': 'Kitchen',
                  'status': first ? 'CONFIRMED' : 'PREPARING',
                  'items': [
                    {
                      'name': first ? 'Pilau' : 'Rice',
                      'quantity': first ? 2 : 1,
                    },
                  ],
                },
              ],
              'nextCursor': first ? 4 : null,
            }),
            200,
          );
        }),
      );
    },
  );

  testWidgets(
    'deliveries use the dispatch cursor and preserve dispatch order',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(360, 720);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await http.runWithClient(
        () async {
          await tester.pumpWidget(
            const MaterialApp(
              home: FoodOrdersPage(token: 'seller', incoming: true),
            ),
          );
          await tester.pumpAndSettle();
          await tester.tap(find.text('Deliveries'));
          await tester.pumpAndSettle();
          expect(find.text('Harbour'), findsOneWidget);
          expect(find.textContaining('Dispatched '), findsOneWidget);
          await tester.tap(find.text('More orders'));
          await tester.pumpAndSettle();
          final first = find.textContaining('Order #25');
          final second = find.textContaining('Order #2 ·');
          expect(
            tester.getTopLeft(first).dy,
            lessThan(tester.getTopLeft(second).dy),
          );
          expect(find.text('More orders'), findsNothing);
          expect(tester.takeException(), isNull);
        },
        () => MockClient((request) async {
          const base = '/api/v1/me/food/incoming-orders';
          expect(request.headers['Authorization'], 'Bearer seller');
          if (request.url.path == base) {
            return http.Response('{"items":[],"nextCursor":null}', 200);
          }
          expect(request.url.path, '$base/deliveries');
          final first = request.url.queryParameters.isEmpty;
          if (!first) expect(request.url.queryParameters, {'after': '81'});
          return http.Response(
            jsonEncode({
              'items': [
                {
                  'id': first ? 25 : 2,
                  'restaurantName': 'Kitchen',
                  'area': first ? 'Harbour' : 'City centre',
                  'status': 'OUT_FOR_DELIVERY',
                  'dispatchedAt': first
                      ? '2026-12-01T10:00:00Z'
                      : '2026-12-01T11:00:00Z',
                },
              ],
              'nextCursor': first ? 81 : null,
            }),
            200,
          );
        }),
      );
    },
  );

  testWidgets(
    'active orders page backwards and reconcile the latest tracking event',
    (tester) async {
      await http.runWithClient(
        () async {
          await tester.pumpWidget(
            const MaterialApp(home: FoodOrdersPage(token: 'buyer')),
          );
          await tester.pumpAndSettle();
          expect(find.text('Kitchen queue'), findsNothing);
          await tester.tap(find.text('Active orders'));
          await tester.pumpAndSettle();
          await tester.tap(find.text('More orders'));
          await tester.pumpAndSettle();
          expect(find.textContaining('Updated '), findsNWidgets(2));
          await tester.tap(find.text('Kitchen 7'));
          await tester.pumpAndSettle();
          await tester.pageBack();
          await tester.pumpAndSettle();
          expect(find.textContaining('Order #7 · Preparing'), findsOneWidget);
          expect(find.textContaining('2025'), findsNothing);
          await tester.tap(find.text('Kitchen 4'));
          await tester.pumpAndSettle();
          await tester.pageBack();
          await tester.pumpAndSettle();
          expect(find.text('Kitchen 4'), findsNothing);
          expect(find.text('Kitchen 7'), findsOneWidget);
        },
        () => MockClient((request) async {
          const path = '/api/v1/me/food/orders';
          expect(request.headers['Authorization'], 'Bearer buyer');
          if (request.url.path == path) {
            return http.Response('{"items":[],"nextCursor":null}', 200);
          }
          if (request.url.path.endsWith('/tracking')) {
            final status = request.url.path == '$path/7/tracking'
                ? 'PREPARING'
                : 'REJECTED';
            return http.Response(
              jsonEncode({
                'status': status,
                'history': [
                  {'status': status, 'occurredAt': '2026-06-01T12:00:00Z'},
                ],
              }),
              200,
            );
          }
          expect(request.url.path, '$path/active');
          final first = request.url.queryParameters.isEmpty;
          if (!first) expect(request.url.queryParameters, {'before': '7'});
          final id = first ? 7 : 4;
          return http.Response(
            jsonEncode({
              'items': [
                {
                  'id': id,
                  'restaurantName': 'Kitchen $id',
                  'status': 'PLACED',
                  'total': '4250',
                  'currency': 'TZS',
                  'statusChangedAt': first
                      ? '2025-06-01T12:00:00Z'
                      : '2026-06-01T12:00:00Z',
                },
              ],
              'nextCursor': first ? 7 : null,
            }),
            200,
          );
        }),
      );
    },
  );
}
