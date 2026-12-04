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
          await tap('Tap repair');
          await fill();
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
}
