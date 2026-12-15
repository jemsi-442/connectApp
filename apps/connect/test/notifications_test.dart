import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:jaytrix_connect/service_requests_page.dart';
import 'package:jaytrix_connect/main.dart' show HomePage;

import 'text_field_finders.dart';

void main() {
  testWidgets(
    'notification paging and read retries preserve the selected service message',
    (tester) async {
      final pages = <Map<String, String>>[];
      final writes = <String>[];
      final eventDay = DateTime(2020, 5, 3, 12, 30);
      Map<String, dynamic> alert(int id, String type) => {
        'id': id,
        'type': type,
        'readAt': null,
        'createdAt': eventDay.toUtc().toIso8601String(),
        'requestId': 4,
        if (type == 'SERVICE_MESSAGE_RECEIVED') 'messageId': 67,
      };
      Future<void> tap(Finder finder) async {
        await tester.ensureVisible(finder);
        await tester.tap(finder);
        await tester.pumpAndSettle();
      }

      await http.runWithClient(
        () async {
          await tester.pumpWidget(
            const MaterialApp(home: NotificationsPage(token: 'member')),
          );
          await tester.pumpAndSettle();
          await tap(find.text('Unread (2)'));
          tester.view.devicePixelRatio = 1;
          tester.view.physicalSize = const Size(1280, 800);
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          await tester.pumpAndSettle();
          await tap(find.text('Older notifications'));
          final context = tester.element(find.byType(NotificationsPage));
          expect(
            find.text(
              MaterialLocalizations.of(context).formatFullDate(eventDay),
            ),
            findsOneWidget,
          );
          expect(
            find.textContaining(
              TimeOfDay.fromDateTime(eventDay).format(context),
            ),
            findsNWidgets(2),
          );
          expect(find.text('View request'), findsOneWidget);
          await tap(find.text('View message'));
          expect(find.text('Please try again.'), findsOneWidget);
          expect(find.text('Unread (2)'), findsOneWidget);
          await tap(find.text('New service message'));
          expect(find.text('Call at the gate.'), findsOneWidget);
          expect(find.text('Selected message'), findsOneWidget);
          expect(writes, [
            '/api/v1/me/notifications/7/read',
            '/api/v1/me/notifications/7/read',
          ]);
          await tester.pageBack();
          await tester.pumpAndSettle();
          expect(find.text('New service message'), findsNothing);
          expect(find.text('Unread (1)'), findsOneWidget);
          expect(find.text('Visit proposed'), findsOneWidget);
          expect(pages, [
            {},
            {'unread': 'true'},
            {'unread': 'true', 'before': '9'},
          ]);
        },
        () => MockClient((req) async {
          expect(req.headers['Authorization'], 'Bearer member');
          if (req.method == 'PUT') {
            writes.add(req.url.path);
            if (writes.length == 1) {
              return http.Response('{"message":"Please try again."}', 503);
            }
            return http.Response('', 204);
          }
          final q = req.url.queryParameters;
          if (req.url.path.endsWith('/me/notifications')) {
            pages.add(q);
            final more = q.containsKey('before');
            return http.Response(
              jsonEncode({
                'items': [
                  more
                      ? alert(7, 'SERVICE_MESSAGE_RECEIVED')
                      : alert(9, 'SERVICE_VISIT_PROPOSED'),
                ],
                'unreadCount': 2,
                'nextCursor': more ? null : 9,
              }),
              200,
            );
          }
          expect(req.url.path, '/api/v1/me/services/conversations/4');
          expect(q.values.single, '67');
          return http.Response(
            jsonEncode({
              'viewerRole': 'CUSTOMER',
              'nextCursor': null,
              'items': q.containsKey('before')
                  ? []
                  : [
                      {
                        'id': 67,
                        'senderRole': 'PROVIDER',
                        'createdAt': '2026-12-04T12:00:00Z',
                        'text': 'Call at the gate.',
                      },
                    ],
            }),
            200,
          );
        }),
      );
    },
  );
  testWidgets('food alert opens its message and replies in the same order', (
    tester,
  ) async {
    const conversation = '/api/v1/me/food/conversations/4';
    final writes = <String>[];
    final contextQueries = <Map<String, String>>[];
    final messages = [
      for (final (id, mine, text) in [
        (7, false, 'Dinner is ready.'),
        (9, true, 'On my way.'),
      ])
        {
          'id': id,
          'sentByMe': mine,
          'text': text,
          'createdAt': '2026-12-04T12:00:00Z',
        },
    ];
    await http.runWithClient(
      () async {
        await tester.pumpWidget(
          const MaterialApp(home: NotificationsPage(token: 'buyer')),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('New food order message'));
        await tester.pumpAndSettle();
        expect(
          contextQueries,
          containsAll([
            {'before': '7'},
            {'from': '7'},
          ]),
        );
        expect(find.text('Selected message'), findsOneWidget);
        expect(find.text('Dinner is ready.'), findsOneWidget);
        expect(find.textContaining('Restaurant ·'), findsOneWidget);
        expect(find.textContaining('You ·'), findsOneWidget);
        await tester.tap(find.byTooltip('View order'));
        await tester.pumpAndSettle();
        expect(find.text('Order tracking'), findsOneWidget);
        expect(find.byTooltip('Order messages'), findsNothing);
        await tester.pageBack();
        await tester.pumpAndSettle();
        expect(find.text('Selected message'), findsOneWidget);
        await tester.tap(find.text('Reply'));
        await tester.pumpAndSettle();
        expect(find.text('Order #4'), findsOneWidget);
        final incoming = find.text('Dinner is ready.');
        final outgoing = find.text('On my way.');
        final day = DateTime.parse(
          messages.first['createdAt'] as String,
        ).toLocal();
        final formatter = MaterialLocalizations.of(tester.element(incoming));
        expect(find.text(formatter.formatFullDate(day)), findsOneWidget);
        expect(
          tester.getCenter(incoming).dx,
          lessThan(tester.getCenter(outgoing).dx),
        );
        await tester.enterText(
          textFieldWithHint('Type a message...'),
          'Thanks.',
        );
        await tester.pump();
        await tester.tap(find.byTooltip('Send message'));
        await tester.pumpAndSettle();
        expect(find.text('Thanks.'), findsOneWidget);
        expect(writes, [
          '/api/v1/me/notifications/19/read',
          '$conversation/read/7',
          startsWith('$conversation/messages/'),
        ]);
      },
      () => MockClient((req) async {
        expect(req.headers['Authorization'], 'Bearer buyer');
        final path = req.url.path;
        if (path == '/api/v1/me/food/orders/4/tracking') {
          return http.Response('{"status":"PLACED","history":[]}', 200);
        }
        if (path == '/api/v1/me/notifications') {
          return http.Response(
            jsonEncode({
              'items': [
                {
                  'id': 19,
                  'type': 'FOOD_MESSAGE_RECEIVED',
                  'orderId': 4,
                  'messageId': 7,
                  'readAt': null,
                  'createdAt': '2026-12-04T12:00:00Z',
                },
              ],
              'unreadCount': 1,
            }),
            200,
          );
        }
        if (req.method == 'PUT') {
          writes.add(path);
          if (path.startsWith('$conversation/messages/')) {
            expect(jsonDecode(req.body), {'text': 'Thanks.'});
            messages.add({...messages.last, 'id': 10, 'text': 'Thanks.'});
            return http.Response('{}', 200);
          }
          return http.Response('', 204);
        }
        expect(path, conversation);
        final q = req.url.queryParameters;
        if (q.isNotEmpty) contextQueries.add(q);
        return http.Response(
          jsonEncode({
            'viewerRole': 'BUYER',
            'items': q.containsKey('before')
                ? []
                : q.containsKey('from')
                ? messages
                : messages.reversed.toList(),
          }),
          200,
        );
      }),
    );
  });

  testWidgets(
    'the Home bell and inbox use the delivery snapshot even after paging and a failed bulk write',
    (tester) async {
      final writes = <String>[];
      var homeReads = 0;
      final initialCount = Completer<http.Response>();
      var applied = false;
      Map<String, dynamic> alert(int id) => {
        'id': id,
        'type': 'FRIENDS_MESSAGE_RECEIVED',
        'readAt': null,
        'createdAt': '2026-12-04T12:00:00Z',
      };
      await http.runWithClient(
        () async {
          await tester.pumpWidget(
            const MaterialApp(
              home: HomePage(name: 'Sam', token: 'member'),
            ),
          );
          await tester.tap(find.byTooltip('Notifications'));
          await tester.pumpAndSettle();
          expect(find.text('Unread (2)'), findsOneWidget);
          // The initial bell request returns after the inbox has shown its own count.
          initialCount.complete(http.Response('{"unreadCount":8}', 200));
          await tester.pumpAndSettle();
          await tester.tap(find.text('Unread (2)'));
          await tester.pumpAndSettle();
          await tester.tap(find.text('Older notifications'));
          await tester.pumpAndSettle();
          await tester.tap(find.text('Mark all as read'));
          await tester.pumpAndSettle();
          expect(find.text('Retry this update.'), findsOneWidget);
          await tester.tap(find.text('Mark all as read'));
          await tester.pumpAndSettle();
          expect(
            writes,
            List.filled(2, '/api/v1/me/notifications/6/read-through'),
          );
          expect(find.text('Unread (1)'), findsOneWidget);
          expect(find.text('New friend message'), findsOneWidget);
          await tester.pageBack();
          await tester.pumpAndSettle();
          expect(
            find.descendant(
              of: find.byTooltip('Notifications'),
              matching: find.text('1'),
            ),
            findsOneWidget,
          );
          expect(homeReads, 2);
          expect(
            find.descendant(
              of: find.widgetWithText(ListTile, 'Messages'),
              matching: find.text('3'),
            ),
            findsOneWidget,
          );
        },
        () => MockClient((req) async {
          expect(req.headers['Authorization'], 'Bearer member');
          if (req.url.path.endsWith('/messages/marketplace/unread-count')) {
            return http.Response('{"unreadThreads":3}', 200);
          }
          if (req.method == 'PUT') {
            writes.add(req.url.path);
            if (writes.length == 1) {
              return http.Response('{"message":"Retry this update."}', 503);
            }
            applied = true;
            return http.Response('', 204);
          }
          final q = req.url.queryParameters;
          if (q['limit'] == '1') {
            if (++homeReads == 1) return initialCount.future;
            // An offline badge refresh keeps the latest count reported by the open inbox.
            return http.Response('{}', 503);
          }
          final more = q.containsKey('before');
          return http.Response(
            jsonEncode({
              'unreadCount': applied
                  ? 1
                  : more
                  ? 3
                  : 2,
              'readThroughId': applied || more ? 4 : 6,
              'items': [
                alert(
                  applied
                      ? 4
                      : more
                      ? 6
                      : 12,
                ),
              ],
              'nextCursor': more || applied ? null : 12,
            }),
            200,
          );
        }),
      );
    },
  );
}
