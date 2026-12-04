import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:jaytrix_connect/provider_profile_page.dart';

void main() {
  testWidgets(
    'load errors can be retried and only a missing profile opens market selection',
    (tester) async {
      var reads = 0;
      await http.runWithClient(
        () async {
          await tester.pumpWidget(
            const MaterialApp(home: ProviderProfilePage(token: 'owner')),
          );
          await tester.pumpAndSettle();
          expect(find.text('Business name'), findsNothing);
          await tester.tap(find.text('Retry'));
          await tester.pumpAndSettle();
          await tester.tap(find.text('Market'));
          await tester.pumpAndSettle();
          await tester.tap(find.text('Kenya (KES)'));
          await tester.pumpAndSettle();
          expect(find.text('KES'), findsOneWidget);
        },
        () => MockClient((request) async {
          if (request.url.path.endsWith('/markets')) {
            return http.Response(
              jsonEncode([
                {'countryCode': 'TZ', 'name': 'Tanzania', 'currency': 'TZS'},
                {'countryCode': 'KE', 'name': 'Kenya', 'currency': 'KES'},
              ]),
              200,
            );
          }
          expect(request.headers['Authorization'], 'Bearer owner');
          return http.Response('{}', ++reads == 1 ? 503 : 404);
        }),
      );
    },
  );

  testWidgets(
    'edit keeps service identities on removal and retry, validates areas and saves availability',
    (tester) async {
      const keepKey = '9e66c97f-f0d9-4f0a-b7d9-e43a64d155dd';
      final writes = <String>[];
      Future<void> tap(Finder target) async {
        await tester.ensureVisible(target);
        await tester.tap(target);
        await tester.pumpAndSettle();
      }

      Finder field(String name) => find.widgetWithText(TextFormField, name);
      Future<void> enter(Finder target, String value) async {
        await tester.ensureVisible(target);
        await tester.enterText(target, value);
        await tester.pumpAndSettle();
      }

      await http.runWithClient(
        () async {
          await tester.pumpWidget(
            MaterialApp(
              home: Builder(
                builder: (context) => Scaffold(
                  body: TextButton(
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) =>
                            const ProviderProfilePage(token: 'owner'),
                      ),
                    ),
                    child: const Text('Open'),
                  ),
                ),
              ),
            ),
          );
          await tap(find.text('Open'));
          await tap(find.text('Remove service').first);
          expect(find.text('Pipe repair'), findsOneWidget);
          await enter(field('Starting price'), '6500');
          await tap(find.text('Add service'));
          await enter(field('Service name').last, 'Inspection');
          await enter(field('Starting price').last, '0');
          await tap(find.text('Add area'));
          await enter(field('Area name').last, 'CENTRAL');
          await tap(find.text('Save profile'));
          expect(find.text('This area is already listed.'), findsWidgets);
          expect(writes, isEmpty);
          await enter(field('Area name').last, 'West');
          await tap(find.text('Accept new requests'));
          await tap(find.text('Save profile'));
          expect(find.textContaining('Please try again.'), findsOneWidget);
          await tap(find.text('Save profile'));
          expect(find.text('Open'), findsOneWidget);
          expect(writes, hasLength(2));
          expect(writes.first, writes.last);
          final payload = jsonDecode(writes.last);
          expect(payload['market'], 'TZ');
          expect(payload['available'], false);
          expect(payload['areas'], ['Central', 'West']);
          expect(payload['services'].first, {
            'key': keepKey,
            'name': 'Pipe repair',
            'startingPrice': '6500',
          });
          expect(payload['services'].last['key'], isNot(keepKey));
          expect(payload['services'].last['name'], 'Inspection');
        },
        () => MockClient((request) async {
          expect(request.url.path, '/api/v1/me/services/provider');
          expect(request.headers['Authorization'], 'Bearer owner');
          if (request.method == 'PUT') {
            writes.add(request.body);
            return http.Response('{}', writes.length == 1 ? 503 : 200);
          }
          return http.Response(
            jsonEncode({
              'name': 'City Repairs',
              'description': 'Tap and pipe repairs',
              'category': 'PLUMBER',
              'marketCode': 'TZ',
              'currency': 'TZS',
              'available': true,
              'areas': [
                {'name': 'Central'},
              ],
              'services': [
                {
                  'key': '739d9bee-f0be-48e1-9236-0b42751c413d',
                  'name': 'Tap repair',
                  'startingPrice': '4500',
                },
                {
                  'key': keepKey,
                  'name': 'Pipe repair',
                  'startingPrice': '5500',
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
