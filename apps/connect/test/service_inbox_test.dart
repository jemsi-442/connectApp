import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:jaytrix_connect/service_requests_page.dart';

void main() {
  testWidgets(
    'only the current folder updates the inbox and a page retry keeps the cursor',
    (tester) async {
      final initial = Completer<http.Response>();
      var pageRequests = 0;
      const cursor = '2026-12-04T08:15:00.000Z~SERVICE~15';
      Map<String, dynamic> thread(int id, {int count = 0}) => {
        'requestId': id,
        'serviceName': 'Plumbing',
        'member': {'displayName': 'Provider $id'},
        'latestMessage': {'sentByMe': false, 'text': 'Repair $id'},
        'unreadCount': count,
      };
      http.Response page(List items, [String? next]) => http.Response(
        jsonEncode({'items': items, 'nextCursor': next, 'unreadThreads': 5}),
        200,
      );

      await http.runWithClient(
        () async {
          await tester.pumpWidget(
            const MaterialApp(home: ServiceInboxPage(token: 'member')),
          );
          await tester.tap(find.text('Unread'));
          await tester.pumpAndSettle();
          initial.complete(page([thread(3)]));
          await tester.pumpAndSettle();
          expect(find.text('Provider 3'), findsNothing);
          expect(find.text('2 unread'), findsOneWidget);
          await tester.tap(find.text('More conversations'));
          await tester.pumpAndSettle();
          expect(find.text('Repair 8'), findsOneWidget);
          await tester.tap(find.text('Try again'));
          await tester.pumpAndSettle();
          expect(find.text('Repair 8'), findsOneWidget);
          expect(find.text('Repair 4'), findsOneWidget);
          expect(find.text('More conversations'), findsNothing);
          expect(pageRequests, 2);
        },
        () => MockClient((req) async {
          expect(req.url.path, '/api/v1/me/messages');
          expect(req.headers['Authorization'], 'Bearer member');
          expect(req.url.queryParameters['kind'], 'SERVICE');
          if (req.url.queryParameters['folder'] == 'all') return initial.future;
          expect(req.url.queryParameters['folder'], 'unread');
          if (req.url.queryParameters.containsKey('before')) {
            expect(req.url.queryParameters['before'], cursor);
            if (++pageRequests == 1) {
              return http.Response('{"message":"Please retry."}', 503);
            }
            return page([thread(4, count: 1)]);
          }
          return page([thread(8, count: 2)], cursor);
        }),
      );
    },
  );
}
