import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:jaytrix_connect/service_requests_page.dart';

void main() {
  testWidgets(
    'open a specific match and page both ways without changing read state',
    (tester) async {
      var attempts = 0;
      final historyQueries = <Map<String, String>>[];
      Map<String, dynamic> message(int id, String text) => {
        'id': id,
        'senderRole': 'PROVIDER',
        'text': text,
        'createdAt': '2026-12-04T12:00:00Z',
      };
      http.Response page(List<Map<String, dynamic>> items, [int? next]) =>
          http.Response(
            jsonEncode({
              'items': items,
              'nextCursor': next,
              'viewerRole': 'CUSTOMER',
            }),
            200,
          );
      Future<void> tap(Finder target) async {
        await tester.ensureVisible(target);
        await tester.pumpAndSettle();
        await tester.tap(target);
        await tester.pumpAndSettle();
      }

      await http.runWithClient(
        () async {
          await tester.pumpWidget(
            const MaterialApp(home: ServiceInboxPage(token: 'member')),
          );
          await tester.pumpAndSettle();
          await tester.enterText(
            find.widgetWithText(TextField, 'Search conversations'),
            'tap',
          );
          await tester.pump(const Duration(milliseconds: 400));
          await tester.pumpAndSettle();
          await tap(find.text('Provider Sam'));
          await tap(
            find.descendant(
              of: find.widgetWithText(Card, 'First tap question'),
              matching: find.text('View in conversation'),
            ),
          );
          expect(find.text('Selected message').hitTestable(), findsOneWidget);
          expect(find.text('First tap question').hitTestable(), findsOneWidget);
          expect(find.text('Intervening reply'), findsOneWidget);
          await tap(find.text('Later messages'));
          expect(find.text('First tap question'), findsOneWidget);
          await tap(find.text('Try again'));
          expect(find.text('Latest reply'), findsOneWidget);
          await tester.drag(
            find.byType(CustomScrollView),
            const Offset(0, 400),
          );
          await tester.pumpAndSettle();
          await tap(find.text('Earlier messages'));
          expect(find.text('Before the question'), findsOneWidget);
          expect(historyQueries, [
            {'q': 'tap'},
            {'before': '10'},
            {'from': '10'},
            {'after': '12'},
            {'after': '12'},
            {'before': '6'},
          ]);
          await tester.pageBack();
          await tester.pumpAndSettle();
          expect(find.text('Matching messages'), findsOneWidget);
          expect(find.text('Second tap question'), findsOneWidget);
        },
        () => MockClient((req) async {
          expect(req.method, 'GET');
          expect(req.headers['Authorization'], 'Bearer member');
          final q = req.url.queryParameters;
          if (req.url.path.endsWith('/me/messages')) {
            return http.Response(
              jsonEncode({
                'items': q['q'] == null
                    ? []
                    : [
                        {
                          'requestId': 7,
                          'serviceName': 'Plumbing',
                          'member': {'displayName': 'Provider Sam'},
                          'latestMessage': {
                            'id': 30,
                            'sentByMe': false,
                            'text': 'Latest reply',
                          },
                          'matchedMessageId': 19,
                          'unreadCount': 2,
                        },
                      ],
                'nextCursor': null,
              }),
              200,
            );
          }
          expect(req.url.path, '/api/v1/me/services/conversations/7');
          historyQueries.add(q);
          if (q['q'] == 'tap') {
            return page([
              message(19, 'Second tap question'),
              message(10, 'First tap question'),
            ]);
          }
          if (q['from'] == '10') {
            return page([
              message(10, 'First tap question'),
              message(12, 'Intervening reply'),
            ], 12);
          }
          if (q['after'] == '12') {
            if (++attempts == 1) {
              return http.Response(
                '{"message":"Temporarily unavailable."}',
                503,
              );
            }
            return page([
              message(19, 'Second tap question'),
              message(30, 'Latest reply'),
            ]);
          }
          if (q['before'] == '10') {
            return page([message(6, 'Initial request')], 6);
          }
          expect(q, {'before': '6'});
          return page([message(2, 'Before the question')]);
        }),
      );
    },
  );
}
