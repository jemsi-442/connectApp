import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:jaytrix_connect/main.dart';
import 'package:jaytrix_connect/food_page.dart';
import 'package:jaytrix_connect/services_page.dart';

void main() {
  testWidgets(
    'a desktop category opens the selected market with the matching filter',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      Map<String, String>? filters;
      await http.runWithClient(
        () async {
          await tester.pumpWidget(const ConnectApp());
          await tester.pumpAndSettle();
          expect(
            tester.getCenter(find.text('Homes')).dy,
            tester.getCenter(find.text('Cars')).dy,
          );
          await tester.tap(find.text('Rooms'));
          await tester.pumpAndSettle();
          await tester.tap(find.text('Tanzania'));
          await tester.pumpAndSettle();
          expect(filters, {'market': 'TZ', 'category': 'ROOM'});
          expect(
            tester
                .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'Rooms'))
                .selected,
            isTrue,
          );
          expect(
            tester.getCenter(find.text('Filters')).dx,
            lessThan(tester.getCenter(find.text('Listings')).dx),
          );
        },
        () => MockClient((request) async {
          if (request.url.path.endsWith('/markets')) {
            return http.Response(
              '[{"countryCode":"TZ","name":"Tanzania","currency":"TZS"}]',
              200,
            );
          }
          filters = request.url.queryParameters;
          return http.Response('{"items":[],"nextCursor":null}', 200);
        }),
      );
    },
  );

  testWidgets(
    'welcome adapts to a phone and sign-in keeps input when resized',
    (tester) async {
      tester.view.physicalSize = const Size(390, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(const ConnectApp());
      await tester.pumpAndSettle();
      expect(find.text('Browse by category'), findsNothing);
      await tester.tap(find.text('Sign in'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Email'),
        'alex@example.test',
      );
      tester.view.physicalSize = const Size(1280, 800);
      await tester.pumpAndSettle();
      expect(find.text('alex@example.test'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('desktop Home opens a marketplace destination and an activity', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await http.runWithClient(
      () async {
        await tester.pumpWidget(
          const MaterialApp(
            home: HomePage(name: 'Alex', token: 'test'),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          tester.getCenter(find.text('My activity')).dx,
          lessThan(tester.getCenter(find.text('Food')).dx),
        );
        await tester.tap(find.text('Food'));
        await tester.pumpAndSettle();
        expect(find.text('Choose a market'), findsOneWidget);
        await tester.pageBack();
        await tester.pumpAndSettle();
        await tester.tap(find.text('My listings'));
        await tester.pumpAndSettle();
        expect(find.text('New listing'), findsOneWidget);
      },
      () => MockClient(
        (request) async => http.Response(
          request.url.path.endsWith('/markets')
              ? '[]'
              : '{"items":[],"unreadThreads":0,"unreadCount":0}',
          200,
        ),
      ),
    );
  });
  testWidgets(
    'desktop delivery search retains loaded pages and basket quantities across resize',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1440, 900);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final visits = <Uri>[];
      const dish = {
        'id': 4,
        'name': 'Pilau',
        'section': 'Lunch',
        'price': '5000',
        'totalWithDelivery': '6000',
      };
      await http.runWithClient(
        () async {
          await tester.pumpWidget(
            const MaterialApp(
              home: FoodPage(
                market: (code: 'TZ', name: 'Tanzania', currency: 'TZS'),
                token: 'buyer',
              ),
            ),
          );
          await tester.enterText(find.byType(TextFormField), 'Central');
          await tester.tap(find.text('Find restaurants'));
          await tester.pumpAndSettle();
          await tester.tap(find.text('More restaurants'));
          await tester.pumpAndSettle();
          expect(visits.last.queryParameters, {
            'market': 'TZ',
            'area': 'Central',
            'before': '9',
          });
          expect(
            tester.getCenter(find.text('Kitchen 1')).dy,
            tester.getCenter(find.text('Kitchen 2')).dy,
          );
          tester.view.physicalSize = const Size(390, 800);
          await tester.pumpAndSettle();
          expect(visits.length, 2);
          tester.view.physicalSize = const Size(1440, 900);
          await tester.pumpAndSettle();
          await tester.tap(find.text('Kitchen 2'));
          await tester.pumpAndSettle();
          await tester.tap(find.byTooltip('Add one Pilau'));
          await tester.pumpAndSettle();
          expect(
            tester.getCenter(find.text('Review basket (1)')).dx,
            lessThan(tester.getCenter(find.byTooltip('Add one Pilau')).dx),
          );
          tester.view.physicalSize = const Size(390, 800);
          await tester.pumpAndSettle();
          expect(find.text('Review basket (1)'), findsOneWidget);
          expect(visits.length, 3);
          expect(tester.takeException(), isNull);
        },
        () => MockClient((req) async {
          visits.add(req.url);
          final menu = req.url.path.endsWith('/menu');
          final id = req.url.queryParameters.containsKey('before') ? 2 : 1;
          return http.Response(
            jsonEncode(
              menu
                  ? {
                      'restaurant': {'currency': 'TZS'},
                      'items': [dish],
                    }
                  : {
                      'items': [
                        {
                          'id': id,
                          'name': 'Kitchen $id',
                          'currency': 'TZS',
                          'matchingDish': dish,
                        },
                      ],
                      'nextCursor': id == 1 ? 9 : null,
                    },
            ),
            200,
          );
        }),
      );
    },
  );

  testWidgets('desktop service categories and compact filters share a search', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1280, 800);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final queries = <Map<String, String>>[];
    await http.runWithClient(
      () async {
        await tester.pumpWidget(
          const MaterialApp(
            home: ServicesPage(
              market: (code: 'TZ', name: 'Tanzania', currency: 'TZS'),
              token: 'customer',
            ),
          ),
        );
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Service area'),
          'Central',
        );
        await tester.tap(find.widgetWithText(ChoiceChip, 'Electrician'));
        await tester.tap(find.text('Find providers'));
        await tester.pumpAndSettle();
        expect(queries.single, {
          'market': 'TZ',
          'area': 'Central',
          'category': 'ELECTRICIAN',
        });
        expect(
          find.text('No providers found for this area and category.'),
          findsOneWidget,
        );
        tester.view.physicalSize = const Size(390, 800);
        await tester.pumpAndSettle();
        expect(
          tester
              .widget<DropdownButton<String>>(
                find.byType(DropdownButton<String>),
              )
              .value,
          'ELECTRICIAN',
        );
        expect(find.text('Central'), findsOneWidget);
        expect(queries.length, 1);
      },
      () => MockClient((req) async {
        queries.add(req.url.queryParameters);
        return http.Response('{"items":[]}', 200);
      }),
    );
  });
}
