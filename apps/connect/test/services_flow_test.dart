import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:jaytrix_connect/services_page.dart';

void main() {
  testWidgets(
    'a priced service is reviewed again after a change and retries reuse the request',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 800);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      var detailReads = 0;
      final writes = <http.Request>[];
      const provider = {
        'id': 7,
        'name': 'River Plumbing',
        'category': 'PLUMBER',
        'marketCode': 'TZ',
        'currency': 'TZS',
      };
      Future<void> tap(String label) async {
        final target = find.text(label);
        await tester.ensureVisible(target);
        await tester.pumpAndSettle();
        await tester.tap(target);
        await tester.pumpAndSettle();
      }

      Future<void> fill() async {
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Job title'),
          'Leaking tap',
        );
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Job description'),
          'Replace tap seal',
        );
      }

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
          await tap('All categories');
          await tap('Plumber');
          await tap('Find providers');
          await tap('River Plumbing');
          tester.view.physicalSize = const Size(1280, 800);
          await tester.pumpAndSettle();
          expect(
            tester.getCenter(find.text('River Plumbing')).dx,
            lessThan(tester.getCenter(find.text('Choose a service')).dx),
          );
          expect(find.text('Central'), findsOneWidget);
          expect(detailReads, 1);
          await tap('Tap repair');
          expect(
            tester.getCenter(find.text('Selected service')).dx,
            lessThan(tester.getCenter(find.text('Job details')).dx),
          );
          await fill();
          await tester.enterText(
            find.widgetWithText(TextFormField, 'Preferred time (optional)'),
            'Friday morning',
          );
          tester.view.physicalSize = const Size(390, 800);
          await tester.pumpAndSettle();
          expect(find.text('Leaking tap'), findsOneWidget);
          expect(find.text('Replace tap seal'), findsOneWidget);
          await tap('Send request');
          await tap('Review provider');
          expect(find.text('From TZS 4,500'), findsOneWidget);
          await tap('Tap repair');
          expect(find.text('Leaking tap'), findsOneWidget);
          await tap('Send request');
          await tester.pageBack();
          await tester.pumpAndSettle();
          await tap('Tap repair');
          await tap('Retry request');
          expect(find.text('Request #19'), findsOneWidget);
          expect(find.text('Friday morning'), findsOneWidget);
          expect(find.text('TZS 4,500'), findsOneWidget);
          await tap('Back to provider');
          await tap('Tap repair');
          expect(find.text('Leaking tap'), findsNothing);
          expect(writes.length, 3);
          expect(writes[1].url, writes[2].url);
          expect(writes[1].body, writes[2].body);
        },
        () => MockClient((req) async {
          if (req.url.path.endsWith('/providers')) {
            expect(req.url.queryParameters, {
              'market': 'TZ',
              'area': 'Central',
              'category': 'PLUMBER',
            });
            return http.Response(
              jsonEncode({
                'items': [
                  {...provider, 'startingPrice': '4000'},
                ],
                'nextCursor': null,
              }),
              200,
            );
          }
          if (req.url.path.endsWith('/providers/7')) {
            expect(req.url.queryParameters, {
              'market': 'TZ',
              'area': 'Central',
            });
            detailReads++;
            return http.Response(
              jsonEncode({
                ...provider,
                'description': 'Repairs',
                'areas': [
                  {'name': 'Central'},
                ],
                'services': [
                  {
                    'key': 'service-key',
                    'name': 'Tap repair',
                    'startingPrice': detailReads == 1 ? '4000' : '4500',
                  },
                ],
              }),
              200,
            );
          }
          expect(req.method, 'PUT');
          expect(req.headers['Authorization'], 'Bearer customer');
          final body = jsonDecode(req.body);
          expect(body['description'], 'Replace tap seal');
          expect(body['title'], 'Leaking tap');
          writes.add(req);
          expect(
            body['expectedStartingPrice'],
            writes.length == 1 ? '4000' : '4500',
          );
          expect(body.containsKey('budget'), false);
          if (writes.length == 1) {
            return http.Response(
              '{"message":"Review the current service options and starting price."}',
              409,
            );
          }
          if (writes.length == 2) throw http.ClientException('Response lost');
          return http.Response(
            jsonEncode({
              ...body,
              'id': 19,
              'providerName': 'River Plumbing',
              'serviceName': 'Tap repair',
              'startingPrice': '4500',
            }),
            200,
          );
        }),
      );
    },
  );

  testWidgets(
    'public reviews keep overall counts and retry the filtered page',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1280, 800);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final pages = <Map<String, String>>[];
      const summary = {
        'average': 4.3,
        'count': 3,
        'distribution': [0, 0, 0, 2, 1],
      };
      const provider = {
        'id': 7,
        'name': 'River Plumbing',
        'category': 'PLUMBER',
        'marketCode': 'TZ',
        'currency': 'TZS',
        'ratings': summary,
      };
      Future<void> tap(Finder target) async {
        await tester.ensureVisible(target);
        await tester.pumpAndSettle();
        await tester.tap(target);
        await tester.pumpAndSettle();
      }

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
          await tap(find.text('Find providers'));
          expect(find.text('4.3 / 5 · 3 reviews'), findsOneWidget);
          await tap(find.text('River Plumbing'));
          await tap(find.text('Customer reviews'));
          expect(find.text('First reviewer'), findsOneWidget);
          expect(
            tester.getCenter(find.text('Ratings')).dx,
            lessThan(tester.getCenter(find.text('First reviewer')).dx),
          );
          await tap(find.byTooltip('1 star'));
          expect(find.text('No reviews with this rating.'), findsOneWidget);
          await tap(find.byTooltip('4 stars'));
          tester.view.physicalSize = const Size(390, 800);
          await tester.pumpAndSettle();
          expect(
            tester
                .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, '4 ★ (2)'))
                .selected,
            isTrue,
          );
          expect(find.text('Second reviewer'), findsOneWidget);
          expect(find.text('First reviewer'), findsNothing);
          expect(find.text('4.3 / 5 · 3 reviews'), findsOneWidget);
          await tap(find.text('More reviews'));
          expect(find.text('Second reviewer'), findsOneWidget);
          await tap(find.text('Try again'));
          expect(find.text('Third reviewer'), findsOneWidget);
          expect(find.text('More reviews'), findsNothing);
          expect(pages, [
            {},
            {'rating': '1'},
            {'rating': '4'},
            {'rating': '4', 'before': '31'},
            {'rating': '4', 'before': '31'},
          ]);
        },
        () => MockClient((req) async {
          expect(req.headers.containsKey('Authorization'), false);
          final query = Map.of(req.url.queryParameters);
          expect(query.remove('area'), 'Central');
          expect(query.remove('market'), 'TZ');
          const root = '/api/v1/services/providers';
          if (req.url.path == root) {
            return http.Response(
              jsonEncode({
                'items': [
                  {...provider, 'startingPrice': '4000'},
                ],
                'nextCursor': null,
              }),
              200,
            );
          }
          if (req.url.path == '$root/7') {
            return http.Response(
              jsonEncode({
                ...provider,
                'description': 'Pipe repairs',
                'services': [],
                'areas': [
                  {'name': 'Central'},
                ],
              }),
              200,
            );
          }
          expect(req.url.path, '$root/7/reviews');
          pages.add(query);
          final older = query.containsKey('before');
          if (older && pages.length == 4) return http.Response('{}', 503);
          final four = query['rating'] == '4';
          return http.Response(
            jsonEncode({
              'ratings': summary,
              'nextCursor': four && !older ? 31 : null,
              'items': [
                if (query['rating'] != '1')
                  {
                    'authorName': older
                        ? 'Third reviewer'
                        : four
                        ? 'Second reviewer'
                        : 'First reviewer',
                    'rating': four ? 4 : 5,
                    'serviceName': 'Tap repair',
                    'createdAt': '2026-12-02T12:00:00Z',
                    'comment': older ? 'Great work' : null,
                  },
              ],
            }),
            200,
          );
        }),
      );
    },
  );
}
