import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:jaytrix_connect/main.dart';

void main() {
  testWidgets('browse food by market and area, then open the restaurant menu', (
    tester,
  ) async {
    final visits = <Uri>[];
    await http.runWithClient(
      () async {
        await tester.pumpWidget(
          const MaterialApp(
            home: HomePage(name: 'Customer', token: 'test'),
          ),
        );
        await tester.tap(find.text('Food'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Tanzania'));
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextFormField), '  Test area  ');
        await tester.tap(find.byTooltip('Find restaurants'));
        await tester.pumpAndSettle();
        expect(find.text('Restaurants serving Test area'), findsOneWidget);
        await tester.tap(find.text('Lunch Kitchen'));
        await tester.pumpAndSettle();
        expect(find.text('Pilau'), findsOneWidget);
        expect(find.textContaining('TZS 4,250.25 delivered'), findsOneWidget);
        expect(visits.last.path, '/api/v1/food/restaurants/9/menu');
        for (final uri in visits.skip(1)) {
          expect(uri.queryParameters, {'market': 'TZ', 'area': 'Test area'});
        }
      },
      () => MockClient((request) async {
        visits.add(request.url);
        final dish = {
          'name': 'Pilau',
          'price': '3000.25',
          'totalWithDelivery': '4250.25',
          'section': 'Lunch',
        };
        final Object result = switch (request.url.path) {
          '/api/v1/markets' => [
            {'countryCode': 'TZ', 'name': 'Tanzania', 'currency': 'TZS'},
          ],
          '/api/v1/food/restaurants' => {
            'items': [
              {
                'id': 9,
                'name': 'Lunch Kitchen',
                'currency': 'TZS',
                'matchingDish': dish,
              },
            ],
            'nextCursor': null,
          },
          '/api/v1/food/restaurants/9/menu' => {
            'restaurant': {'currency': 'TZS'},
            'items': [dish],
            'nextCursor': null,
          },
          _ => throw StateError(request.url.toString()),
        };
        return http.Response(jsonEncode(result), 200);
      }),
    );
  });
}
