import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:jaytrix_connect/service_requests_page.dart';

void main() {
  testWidgets(
    'request status applies to both folders and survives a page retry',
    (tester) async {
      final queries = <Uri>[];
      var attempts = 0;
      await http.runWithClient(
        () async {
          await tester.pumpWidget(
            const MaterialApp(home: ServiceRequestsPage(token: 'customer')),
          );
          await tester.pumpAndSettle();
          await tester.tap(find.byTooltip('Filter by status'));
          await tester.pumpAndSettle();
          await tester.tap(
            find.widgetWithText(CheckedPopupMenuItem<String>, 'Completed'),
          );
          await tester.pumpAndSettle();
          expect(find.text('No requests with this status.'), findsOneWidget);
          await tester.tap(find.text('Incoming'));
          await tester.pumpAndSettle();
          await tester.tap(find.text('More requests'));
          await tester.pumpAndSettle();
          expect(find.text('Sink repair'), findsOneWidget);
          await tester.tap(find.text('Try again'));
          await tester.pumpAndSettle();
          expect(find.text('Drain repair'), findsOneWidget);
          expect(queries.map((url) => url.pathSegments.last), [
            'requests',
            'requests',
            'incoming-requests',
            'incoming-requests',
            'incoming-requests',
          ]);
          expect(queries.map((url) => url.queryParameters), [
            {},
            {'status': 'COMPLETED'},
            {'status': 'COMPLETED'},
            {'status': 'COMPLETED', 'before': '12'},
            {'status': 'COMPLETED', 'before': '12'},
          ]);
        },
        () => MockClient((req) async {
          queries.add(req.url);
          final incoming = req.url.path.endsWith('/incoming-requests');
          final older = req.url.queryParameters.containsKey('before');
          if (older && ++attempts == 1) return http.Response('{}', 503);
          return http.Response(
            jsonEncode({
              'items': [
                if (incoming)
                  {
                    'id': older ? 9 : 12,
                    'status': 'COMPLETED',
                    'title': older ? 'Drain repair' : 'Sink repair',
                    'serviceName': 'Plumbing',
                    'area': 'Central',
                    'startingPrice': '4000',
                    'currency': 'TZS',
                  },
              ],
              'nextCursor': incoming && !older ? 12 : null,
            }),
            200,
          );
        }),
      );
    },
  );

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
          expect(find.text('Time proposed by provider'), findsOneWidget);
          expect(
            tester.getTopLeft(find.text('Sink repair')).dx,
            lessThan(tester.getTopLeft(find.text('Service visit')).dx),
          );
          tester.view.devicePixelRatio = 1;
          tester.view.physicalSize = const Size(390, 844);
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          await tester.pumpAndSettle();
          expect(
            tester.getTopLeft(find.text('Sink repair')).dy,
            lessThan(tester.getTopLeft(find.text('Service visit')).dy),
          );
          await tester.ensureVisible(find.text('Confirm visit'));
          await tester.pumpAndSettle();
          await tester.tap(find.text('Confirm visit'));
          await tester.pumpAndSettle();
          expect(find.text('The proposal changed.'), findsOneWidget);
          expect(find.textContaining('11:00'), findsOneWidget);
          await tester.ensureVisible(find.text('Confirm visit'));
          await tester.pumpAndSettle();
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
    'a provider can choose a service zone for the first proposal and sends its canonical time',
    (tester) async {
      const job = {
        'id': 15,
        'marketCode': 'KE',
        'providerName': 'Pipe Shop',
        'serviceName': 'Inspection',
        'title': 'Leaking pipe',
        'area': 'Westlands',
        'currency': 'KES',
        'startingPrice': '2000',
        'description': 'Inspect the pipe.',
      };
      Map<String, dynamic>? sent;
      await http.runWithClient(
        () async {
          await tester.pumpWidget(
            const MaterialApp(home: ServiceRequestsPage(token: 'provider')),
          );
          await tester.pumpAndSettle();
          Future<void> tap(String text) async {
            final target = find.text(text);
            await tester.ensureVisible(target);
            await tester.pumpAndSettle();
            await tester.tap(target);
            await tester.pumpAndSettle();
          }

          await tap('Incoming');
          await tap('Leaking pipe');
          await tap('Propose a visit');
          expect(find.text('UTC'), findsOneWidget);
          await tap('Service time zone');
          await tester.enterText(find.byType(TextField), 'dar es salaam');
          await tester.pumpAndSettle();
          await tap('Africa/Dar_es_Salaam');
          await tester.enterText(
            find.widgetWithText(TextField, 'Visit note (optional)'),
            '  Use the side door.  ',
          );
          await tap('Send proposal');
          expect(sent!['timeZone'], 'Africa/Dar_es_Salaam');
          expect(DateTime.parse(sent!['startsAt']).toUtc().hour, 6);
          expect(sent!['note'], 'Use the side door.');
          await tap('Suggest another time');
          expect(find.text('Current proposal'), findsOneWidget);
          expect(
            tester
                .widget<ListTile>(
                  find.widgetWithText(ListTile, 'Service time zone'),
                )
                .onTap,
            isNull,
          );
        },
        () => MockClient((req) async {
          final status = sent == null ? 'RECEIVED' : 'AWAITING_CUSTOMER';
          if (req.url.path.endsWith('/requests') ||
              req.url.path.endsWith('/incoming-requests')) {
            return http.Response(
              jsonEncode({
                'items': [
                  if (req.url.path.endsWith('/incoming-requests'))
                    {...job, 'status': status},
                ],
              }),
              200,
            );
          }
          if (req.method == 'PUT') {
            expect(
              req.url.path,
              endsWith('/conversations/15/visit-proposals/1'),
            );
            sent = jsonDecode(req.body);
            return http.Response('{}', 200);
          }
          return http.Response(
            jsonEncode({
              'viewerRole': 'PROVIDER',
              'request': {
                ...job,
                'status': status,
                'visitProposals': [
                  if (sent != null)
                    {...sent!, 'revision': 1, 'proposedBy': 'PROVIDER'},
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
    'provider completes the selected visit after resizing the report',
    (tester) async {
      const job = {
        'id': 18,
        'title': 'Sink repair',
        'serviceName': 'Plumbing',
        'providerName': 'River Repairs',
        'description': 'Fix the tap.',
        'area': 'Central',
        'marketCode': 'TZ',
        'startingPrice': '4000',
        'currency': 'TZS',
      };
      String? saved;
      await http.runWithClient(
        () async {
          await tester.pumpWidget(
            const MaterialApp(home: ServiceRequestsPage(token: 'provider')),
          );
          await tester.pumpAndSettle();
          Future<void> tap(String text) async {
            final target = find.text(text);
            await tester.ensureVisible(target);
            await tester.pumpAndSettle();
            await tester.tap(target);
            await tester.pumpAndSettle();
          }

          await tap('Incoming');
          await tap('Sink repair');
          await tap('Complete visit');
          expect(find.text('Request #18'), findsOneWidget);
          await tap('Save completion');
          expect(find.text('Describe the work you completed.'), findsOneWidget);
          expect(saved, isNull);
          await tester.enterText(
            find.widgetWithText(TextFormField, 'Work summary'),
            '  Replaced the washer.  ',
          );
          tester.view.devicePixelRatio = 1;
          tester.view.physicalSize = const Size(390, 844);
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          await tester.pumpAndSettle();
          await tap('Save completion');
          expect(saved, 'Replaced the washer.');
          expect(find.text('Completed'), findsOneWidget);
          expect(find.text(saved!), findsOneWidget);
        },
        () => MockClient((req) async {
          final status = saved == null ? 'VISIT_CONFIRMED' : 'COMPLETED';
          if (req.url.path.endsWith('/requests') ||
              req.url.path.endsWith('/incoming-requests')) {
            return http.Response(
              jsonEncode({
                'items': [
                  if (req.url.path.endsWith('/incoming-requests'))
                    {...job, 'status': status},
                ],
              }),
              200,
            );
          }
          if (req.method == 'PUT') {
            expect(req.url.path, endsWith('/incoming-requests/18/completion'));
            saved = jsonDecode(req.body)['workSummary'];
            return http.Response('{}', 200);
          }
          return http.Response(
            jsonEncode({
              'viewerRole': 'PROVIDER',
              'request': {
                ...job,
                'status': status,
                'workSummary': saved,
                'visitProposals': [
                  {
                    'revision': 1,
                    'startsAt': '2020-01-08T07:00:00Z',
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
          expect(find.text('Request #17'), findsOneWidget);
          expect(find.text('Replaced the washer.'), findsOneWidget);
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
