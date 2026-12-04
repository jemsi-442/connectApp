import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:jaytrix_connect/food_orders_page.dart';

void main() {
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
}
