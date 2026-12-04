import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:jaytrix_connect/service_requests_page.dart';

void main() {
  testWidgets(
    'a stale confirmation reloads the current revision in the service time zone',
    (tester) async {
      final start = DateTime.utc(DateTime.now().year + 1, 1, 8, 7);
      final written = <String>[];
      const job = {
        'id': 12,
        'marketCode': 'TZ',
        'providerName': 'Repairs',
        'serviceName': 'Plumbing',
        'area': 'Central',
        'currency': 'TZS',
        'startingPrice': '4000',
        'title': 'Sink repair',
        'description': 'Please repair the tap.',
      };
      var revision = 1;
      var confirmed = false;
      await http.runWithClient(
        () async {
          await tester.pumpWidget(
            const MaterialApp(home: ServiceRequestsPage(token: 'customer')),
          );
          await tester.pumpAndSettle();
          await tester.tap(find.text('Sink repair'));
          await tester.pumpAndSettle();
          expect(find.textContaining('10:00'), findsOneWidget);
          await tester.tap(find.text('Confirm visit'));
          await tester.pumpAndSettle();
          expect(find.text('The proposal changed.'), findsOneWidget);
          expect(find.textContaining('11:00'), findsOneWidget);
          await tester.tap(find.text('Confirm visit'));
          await tester.pumpAndSettle();
          expect(find.text('Visit confirmed'), findsOneWidget);
          expect(find.text('Confirm visit'), findsNothing);
          expect(written, ['1/confirmation', '2/confirmation']);
        },
        () => MockClient((req) async {
          const base = '/api/v1/me/services';
          expect(req.headers['Authorization'], 'Bearer customer');
          final status = confirmed ? 'VISIT_CONFIRMED' : 'AWAITING_CUSTOMER';
          if (req.url.path == '$base/requests') {
            return http.Response(
              jsonEncode({
                'items': [
                  {...job, 'status': status},
                ],
                'nextCursor': null,
              }),
              200,
            );
          }
          if (req.method == 'PUT') {
            written.add(req.url.path.split('visit-proposals/').last);
            expect(jsonDecode(req.body), isEmpty);
            if (revision == 1) {
              revision++;
              return http.Response('{"message":"The proposal changed."}', 409);
            }
            confirmed = true;
            return http.Response('{}', 200);
          }
          expect(req.url.path, '$base/conversations/12');
          return http.Response(
            jsonEncode({
              'viewerRole': 'CUSTOMER',
              'request': {
                ...job,
                'status': status,
                'visitProposals': [
                  {
                    'revision': revision,
                    'startsAt': start
                        .add(Duration(hours: revision - 1))
                        .toIso8601String(),
                    'timeZone': 'Africa/Dar_es_Salaam',
                    'proposedBy': 'PROVIDER',
                  },
                ],
              },
            }),
            200,
          );
        }),
      );
    },
  );

  testWidgets(
    'a customer can retry a rating-only review after checking the visit',
    (tester) async {
      const job = {
        'id': 17,
        'marketCode': 'TZ',
        'providerName': 'Repairs',
        'serviceName': 'Plumbing',
        'area': 'Central',
        'currency': 'TZS',
        'startingPrice': '4000',
        'title': 'Sink repair',
        'description': 'Fix the tap.',
        'status': 'COMPLETED',
        'workSummary': 'Replaced the washer.',
        'visitProposals': [],
      };
      final bodies = <String>[];
      Future<void> tap(String label) async {
        final button = find.text(label);
        await tester.ensureVisible(button);
        await tester.tap(button);
        await tester.pumpAndSettle();
      }

      await http.runWithClient(
        () async {
          await tester.pumpWidget(
            const MaterialApp(home: ServiceRequestsPage(token: 'customer')),
          );
          await tester.pumpAndSettle();
          await tap('Sink repair');
          expect(find.text('Replaced the washer.'), findsOneWidget);
          await tap('Review service');
          await tap('Publish review');
          expect(find.text('Choose a rating.'), findsOneWidget);
          expect(bodies, isEmpty);
          await tester.tap(find.byTooltip('5 stars'));
          await tap('Publish review');
          await tap('Review service');
          await tap('Publish review');
          expect(bodies, hasLength(2));
          expect(bodies.first, bodies.last);
          expect(jsonDecode(bodies.last), {'rating': 5});
          expect(find.text('Customer rating · 5/5'), findsOneWidget);
          expect(find.text('Review service'), findsNothing);
        },
        () => MockClient((req) async {
          const root = '/api/v1/me/services';
          expect(req.headers['Authorization'], 'Bearer customer');
          if (req.url.path == '$root/requests') {
            return http.Response(
              jsonEncode({
                'items': [job],
                'nextCursor': null,
              }),
              200,
            );
          }
          if (req.url.path == '$root/requests/17/review') {
            expect(req.method, 'PUT');
            bodies.add(req.body);
            if (bodies.length == 1) {
              throw http.ClientException('Connection lost');
            }
            return http.Response('{"rating":5,"comment":null}', 200);
          }
          expect(req.url.path, '$root/conversations/17');
          return http.Response(
            jsonEncode({
              'viewerRole': 'CUSTOMER',
              'request': {
                ...job,
                'review': bodies.length == 2
                    ? {'rating': 5, 'comment': null}
                    : null,
              },
            }),
            200,
          );
        }),
      );
    },
  );
}
