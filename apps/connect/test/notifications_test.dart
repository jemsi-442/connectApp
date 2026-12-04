import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:jaytrix_connect/service_requests_page.dart';

void main() {
  testWidgets(
    'notification paging and read retries preserve the selected service message',
    (tester) async {
      final pages = <Map<String, String>>[];
      final writes = <String>[];
      Map<String, dynamic> alert(int id, String type) => {
        'id': id,
        'type': type,
        'readAt': null,
        'createdAt': '2026-12-04T12:00:00Z',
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
          await tap(find.text('Older notifications'));
          await tap(find.text('New service message'));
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
}
