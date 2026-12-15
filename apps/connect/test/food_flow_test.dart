import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:jaytrix_connect/main.dart';
import 'package:jaytrix_connect/food_checkout.dart';
import 'package:jaytrix_connect/food_orders_page.dart';

void main() {
  testWidgets(
    'review a revised basket and retry the same order after a lost response',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(760, 800);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final visits = <Uri>[];
      final checkoutPaths = <String>[];
      final sent = <Map<String, dynamic>>[];
      final quote = {
        'restaurantId': 9,
        'currency': 'TZS',
        'subtotal': '6000.5',
        'deliveryFee': '1250',
        'total': '7250.5',
        'items': [
          {
            'itemId': 42,
            'name': 'Pilau',
            'quantity': 2,
            'unitPrice': '3000.25',
            'lineTotal': '6000.5',
          },
        ],
      };
      final revised = {...quote, 'deliveryFee': '1500', 'total': '7500.5'};
      Future<void> tap(Finder finder) async {
        await tester.ensureVisible(finder);
        await tester.pumpAndSettle();
        await tester.tap(finder);
        await tester.pumpAndSettle();
      }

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
          await tap(find.byTooltip('Add one Pilau'));
          await tap(find.byTooltip('Add one Pilau'));
          await tap(find.text('Review basket (2)'));
          expect(find.text('TZS 7,250.5'), findsOneWidget);
          await tester.enterText(
            find.widgetWithText(TextFormField, 'Delivery address'),
            'Garden Road',
          );
          tester.view.physicalSize = const Size(1280, 800);
          await tester.pumpAndSettle();
          expect(
            tester.getCenter(find.text('Order summary')).dx,
            lessThan(tester.getCenter(find.text('Pilau')).dx),
          );
          expect(find.text('Lunch Kitchen'), findsOneWidget);
          expect(find.text('Garden Road'), findsOneWidget);
          await tap(find.text('Place order'));
          expect(find.textContaining('The price changed'), findsOneWidget);
          expect(find.text('TZS 7,500.5'), findsOneWidget);
          await tap(find.text('Place order'));
          tester.view.physicalSize = const Size(390, 800);
          await tester.pumpAndSettle();
          expect(find.text('Order summary'), findsNothing);
          expect(
            tester.widget<TextField>(find.byType(TextField)).readOnly,
            isTrue,
          );
          await tap(find.text('Retry order'));
          tester.view.physicalSize = const Size(1280, 800);
          await tester.pumpAndSettle();
          expect(find.text('Track order'), findsOneWidget);
          expect(
            visits.where((url) => url.path.endsWith('/quote')),
            hasLength(1),
          );
          expect(checkoutPaths.toSet().length, 1);
          expect(sent[1], sent[2]);
          expect(sent.map((body) => body['expectedTotal']), [
            '7250.5',
            '7500.5',
            '7500.5',
          ]);
          expect(find.text('Order #18 placed'), findsOneWidget);
          final clipboardWrites = <String>[];
          final messenger = tester.binding.defaultBinaryMessenger;
          messenger.setMockMethodCallHandler(SystemChannels.platform, (
            call,
          ) async {
            if (call.method == 'Clipboard.setData') {
              clipboardWrites.add(call.arguments['text'] as String);
            }
            return null;
          });
          addTearDown(
            () => messenger.setMockMethodCallHandler(
              SystemChannels.platform,
              null,
            ),
          );
          await tap(find.byTooltip('Copy order number'));
          expect(clipboardWrites, ['18']);
          expect(find.text('Copied to clipboard.'), findsOneWidget);
          if (foodPaymentSandbox) {
            await tap(find.text('Start sandbox payment'));
            await tap(find.text('Confirm sandbox payment'));
            expect(find.text('Sandbox payment: CONFIRMED'), findsOneWidget);
            await tap(find.byTooltip('Copy payment reference'));
            expect(clipboardWrites, ['18', 'sandbox-ref']);
          } else {
            expect(find.text('Start sandbox payment'), findsNothing);
          }
        },
        () => MockClient((request) async {
          final path = request.url.path;
          if (path == '/api/v1/me/messages/marketplace/unread-count') {
            return http.Response('{"unreadThreads":0}', 200);
          }
          if (path == '/api/v1/me/notifications') {
            return http.Response(
              '{"unreadCount":0,"items":[],"nextCursor":null,"readThroughId":null}',
              200,
            );
          }
          visits.add(request.url);
          if (path.endsWith('/quote')) {
            expect(jsonDecode(request.body)['items'], [
              {'itemId': 42, 'quantity': 2},
            ]);
            return http.Response(jsonEncode(quote), 200);
          }
          if (path.contains('/me/food/orders/')) {
            expect(request.headers['Authorization'], 'Bearer test');
            expect(request.method, 'PUT');
            if (path.contains('/sandbox-payment')) {
              return http.Response(
                jsonEncode({
                  'status': path.endsWith('/confirmation')
                      ? 'CONFIRMED'
                      : 'PENDING',
                  'reference': 'sandbox-ref',
                }),
                200,
              );
            }
            checkoutPaths.add(path);
            sent.add(jsonDecode(request.body));
            if (sent.length == 1) {
              return http.Response(
                jsonEncode({
                  'code': 'BASKET_PRICE_CHANGED',
                  'currentQuote': revised,
                }),
                409,
              );
            }
            if (sent.length == 2) throw http.ClientException('Connection lost');
            return http.Response(
              jsonEncode({
                ...revised,
                'id': 18,
                'deliveryAddress': 'Garden Road',
              }),
              200,
            );
          }
          final dish = {
            'id': 42,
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
    },
  );

  testWidgets(
    'reordering reviews available dishes and resumes an unconfirmed submission',
    (tester) async {
      final paths = <String>[];
      final bodies = <String>[];
      var quotes = 0;
      final available = {
        'items': [
          {
            'itemId': 42,
            'name': 'Pilau',
            'quantity': 1,
            'unitPrice': '3500',
            'lineTotal': '3500',
          },
        ],
        'currency': 'TZS',
        'subtotal': '3500',
        'deliveryFee': '1000',
        'total': '4500',
      };
      Future<void> tap(String text) async {
        final button = find.text(text);
        await tester.ensureVisible(button);
        await tester.pumpAndSettle();
        await tester.tap(button);
        await tester.pumpAndSettle();
      }

      await http.runWithClient(
        () async {
          await tester.pumpWidget(
            const MaterialApp(home: FoodOrdersPage(token: 'buyer')),
          );
          await tester.pumpAndSettle();
          await tap('Order again');
          expect(
            find.textContaining('Some dishes are unavailable'),
            findsOneWidget,
          );
          expect(find.text('TZS 4,500'), findsOneWidget);
          expect(paths, isEmpty);
          await tester.enterText(find.byType(TextFormField), 'New address');
          await tap('Place order');
          expect(find.text('Retry order'), findsOneWidget);
          await tester.pageBack();
          await tester.pumpAndSettle();
          await tap('Order again');
          await tap('Retry order');
          expect(find.text('Order #12 placed'), findsOneWidget);
          expect(quotes, 1);
          expect(paths, hasLength(2));
          expect(paths.toSet(), hasLength(1));
          expect(bodies.first, bodies.last);
        },
        () => MockClient((request) async {
          const base = '/api/v1/me/food/orders';
          expect(request.headers['Authorization'], 'Bearer buyer');
          if (request.url.path == base) {
            return http.Response(
              jsonEncode({
                'items': [
                  {
                    'id': 8,
                    'status': 'DELIVERED',
                    'restaurantId': 4,
                    'marketCode': 'TZ',
                    'area': 'Central',
                    'restaurantName': 'Kitchen',
                    'currency': 'TZS',
                    'total': '8000',
                  },
                ],
                'nextCursor': null,
              }),
              200,
            );
          }
          if (request.url.path == '$base/8/reorder-quote') {
            quotes++;
            expect(request.method, 'POST');
            expect(jsonDecode(request.body), {
              'market': 'TZ',
              'area': 'Central',
            });
            return http.Response(
              jsonEncode({
                'code': 'DISHES_UNAVAILABLE',
                'availableItemsQuote': available,
              }),
              409,
            );
          }
          expect(request.method, 'PUT');
          paths.add(request.url.path);
          bodies.add(request.body);
          expect(jsonDecode(request.body), {
            'market': 'TZ',
            'area': 'Central',
            'restaurantId': 4,
            'deliveryAddress': 'New address',
            'currency': 'TZS',
            'expectedTotal': '4500',
            'items': [
              {'itemId': 42, 'quantity': 1},
            ],
          });
          if (paths.length == 1) throw http.ClientException('Connection lost');
          return http.Response(
            jsonEncode({
              ...available,
              'id': 12,
              'deliveryAddress': 'New address',
            }),
            200,
          );
        }),
      );
    },
  );
}
