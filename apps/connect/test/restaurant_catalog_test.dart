import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:jaytrix_connect/restaurant_catalog.dart';

void main() {
  testWidgets(
    'a restaurant creation retry keeps the selected market, fee and key',
    (tester) async {
      final writes = <Uri>[];
      final saved = <String, dynamic>{};
      await http.runWithClient(
        () async {
          await tester.pumpWidget(
            const MaterialApp(home: RestaurantCatalog(token: 'owner')),
          );
          await tester.pumpAndSettle();
          await tester.tap(find.text('Add restaurant'));
          await tester.pumpAndSettle();
          await tester.enterText(
            find.widgetWithText(TextFormField, 'Restaurant name'),
            'Corner kitchen',
          );
          await tester.enterText(
            find.widgetWithText(TextFormField, 'Delivery area'),
            'District 1',
          );
          final fee = find.widgetWithText(TextFormField, 'Delivery fee (KES)');
          await tester.enterText(fee, '-1');
          final button = find.text('Save restaurant');
          await tester.ensureVisible(button);
          await tester.tap(button);
          await tester.pumpAndSettle();
          expect(writes, isEmpty);
          expect(find.textContaining('nonnegative fee'), findsOneWidget);
          await tester.enterText(fee, '0');
          await tester.ensureVisible(button);
          await tester.tap(button);
          await tester.pumpAndSettle();
          expect(
            find.textContaining('Could not reach the service'),
            findsOneWidget,
          );
          await tester.ensureVisible(button);
          await tester.tap(button);
          await tester.pumpAndSettle();
          expect(writes, hasLength(2));
          expect(writes.first, writes.last);
          expect(find.text('Corner kitchen'), findsOneWidget);
          expect(find.textContaining('Delivery KES 0'), findsOneWidget);
        },
        () => MockClient((request) async {
          if (request.url.path == '/api/v1/markets') {
            return http.Response(
              '[{"countryCode":"KE","name":"Kenya","currency":"KES"}]',
              200,
            );
          }
          expect(request.headers['Authorization'], 'Bearer owner');
          if (request.method == 'GET') {
            return http.Response(
              jsonEncode({
                'items': [if (saved.isNotEmpty) saved],
                'nextCursor': null,
              }),
              200,
            );
          }
          writes.add(request.url);
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          expect(body, {
            'name': 'Corner kitchen',
            'area': 'District 1',
            'deliveryFee': '0',
            'market': 'KE',
            'open': true,
          });
          saved.addAll({
            ...body,
            'marketCode': 'KE',
            'currency': 'KES',
            'clientKey': request.url.pathSegments.last,
          });
          if (writes.length == 1) throw http.ClientException('Lost response');
          return http.Response(jsonEncode(saved), 200);
        }),
      );
    },
  );
}
