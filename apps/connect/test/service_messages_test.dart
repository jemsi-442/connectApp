import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:jaytrix_connect/service_requests_page.dart';

import 'text_field_finders.dart';

void main() {
  testWidgets(
    'reply drafts belong to one session and conversation and survive a late send response',
    (tester) async {
      final delivery = Completer<http.Response>();
      final sent = <String>[];
      final field = textFieldWithHint('Type a message...');
      String draft() => tester.widget<TextField>(field).controller!.text;
      Future<void> open(String label) async {
        await tester.tap(find.text(label));
        await tester.pumpAndSettle();
      }

      Future<void> back() async {
        await tester.pageBack();
        await tester.pumpAndSettle();
      }

      await http.runWithClient(
        () async {
          await tester.pumpWidget(
            MaterialApp(
              home: Builder(
                builder: (context) => Scaffold(
                  body: Column(
                    children: [
                      for (final (token, order) in [
                        ('buyer', 1),
                        ('buyer', 2),
                        ('seller', 1),
                      ])
                        TextButton(
                          onPressed: () => openFoodOrderMessages(
                            context,
                            token: token,
                            orderId: order,
                          ),
                          child: Text('$token $order'),
                        ),
                      TextButton(
                        onPressed: () => clearConversationDrafts(
                          Navigator.of(context),
                          'buyer',
                        ),
                        child: const Text('End session'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
          await open('buyer 1');
          await tester.enterText(field, '  My first reply  ');
          await back();
          await open('buyer 2');
          expect(draft(), isEmpty);
          await back();
          await open('seller 1');
          expect(draft(), isEmpty);
          await tester.enterText(field, 'Seller reply');
          await back();
          await open('buyer 1');
          expect(draft(), '  My first reply  ');
          await tester.tap(find.byTooltip('Send message'));
          await tester.pump();
          await back();
          await open('buyer 1');
          await tester.enterText(field, 'Next reply');
          delivery.complete(http.Response('{}', 200));
          await tester.pumpAndSettle();
          expect(draft(), 'Next reply');
          expect(sent, ['My first reply']);
          await back();
          await open('End session');
          await open('buyer 1');
          expect(draft(), isEmpty);
          await back();
          await open('seller 1');
          expect(draft(), 'Seller reply');
        },
        () => MockClient((req) async {
          if (req.method == 'PUT') {
            sent.add(jsonDecode(req.body)['text'] as String);
            return delivery.future;
          }
          return http.Response('{"items":[],"viewerRole":"BUYER"}', 200);
        }),
      );
    },
  );

  testWidgets(
    'visible chat polls after its newest message without replacing the draft or a manual refresh',
    (tester) async {
      final latePage = Completer<http.Response>();
      final cursors = <String>[];
      final reads = <String>[];
      var loads = 0;
      Map<String, dynamic> message(int id, String text) => {
        'id': id,
        'text': text,
        'sentByMe': false,
        'createdAt': '2026-12-04T12:00:00Z',
      };
      http.Response page(List items) => http.Response(
        jsonEncode({'viewerRole': 'BUYER', 'items': items}),
        200,
      );
      Future<void> tick() async {
        await tester.pump(const Duration(seconds: 5));
        await tester.pumpAndSettle();
      }

      await http.runWithClient(
        () async {
          await tester.pumpWidget(
            MaterialApp(
              home: Builder(
                builder: (context) => TextButton(
                  onPressed: () => openFoodOrderMessages(
                    context,
                    token: 'buyer',
                    orderId: 1,
                  ),
                  child: const Text('Open chat'),
                ),
              ),
            ),
          );
          await tester.tap(find.text('Open chat'));
          await tester.pumpAndSettle();
          final field = textFieldWithHint('Type a message...');
          await tester.enterText(field, 'My draft');
          await tick();
          expect(find.text('Preparing the order.'), findsOneWidget);
          expect(find.text('Delivery today.'), findsOneWidget);
          expect(reads, ['2']);
          tester.binding.handleAppLifecycleStateChanged(
            AppLifecycleState.inactive,
          );
          await tick();
          expect(cursors, ['0']);
          tester.binding.handleAppLifecycleStateChanged(
            AppLifecycleState.resumed,
          );
          await tick();
          expect(cursors, ['0', '2']);
          await tester.tap(find.byTooltip('Refresh messages'));
          await tester.pumpAndSettle();
          latePage.complete(page([message(3, 'Old response')]));
          await tester.pumpAndSettle();
          expect(find.text('Old response'), findsNothing);
          expect(find.text('Out for delivery.'), findsOneWidget);
          expect(tester.widget<TextField>(field).controller!.text, 'My draft');
          expect(reads, ['2', '4']);
          await tester.pageBack();
          await tester.pumpAndSettle();
          await tick();
          expect(cursors, ['0', '2']);
        },
        () => MockClient((req) async {
          if (req.method == 'PUT') {
            reads.add(req.url.pathSegments.last);
            return http.Response('', 204);
          }
          final after = req.url.queryParameters['after'];
          if (after == null) {
            return page(++loads == 1 ? [] : [message(4, 'Out for delivery.')]);
          }
          cursors.add(after);
          if (after == '0') {
            return page([
              message(1, 'Preparing the order.'),
              message(2, 'Delivery today.'),
            ]);
          }
          return latePage.future;
        }),
      );
    },
  );

  testWidgets(
    'message history survives retry and a lost send response reuses its key',
    (tester) async {
      const job = {
        'id': 7,
        'title': 'Kitchen tap',
        'description': 'Please inspect it.',
        'serviceName': 'Repairs',
        'providerName': 'Pipe Shop',
        'area': 'Central',
        'currency': 'TZS',
        'startingPrice': '4000',
        'status': 'RECEIVED',
        'visitProposals': [],
      };
      final writes = <String>[];
      final reads = <String>[];
      var olderCalls = 0;
      var delivered = false;
      Map<String, dynamic> msg(int id, String text, String role) => {
        'id': id,
        'text': text,
        'senderRole': role,
        'createdAt': '2026-12-04T08:15:00Z',
      };
      Future<void> tap(Finder target) async {
        await tester.ensureVisible(target);
        await tester.tap(target);
        await tester.pumpAndSettle();
      }

      http.Response ok(Object data) => http.Response(jsonEncode(data), 200);

      await http.runWithClient(
        () async {
          await tester.pumpWidget(
            const MaterialApp(home: ServiceRequestsPage(token: 'customer')),
          );
          await tester.pumpAndSettle();
          await tap(find.text('Kitchen tap'));
          await tap(find.text('Messages'));
          expect(find.text('Bring a wrench.'), findsOneWidget);
          expect(reads, ['9']);
          await tap(find.text('Older messages'));
          expect(find.text('Bring a wrench.'), findsOneWidget);
          await tap(find.text('Try again'));
          expect(find.text('First contact'), findsOneWidget);
          await tester.enterText(
            textFieldWithHint('Type a message...'),
            'Understood',
          );
          await tester.pumpAndSettle();
          await tap(find.byTooltip('Send message'));
          expect(
            find.text('Could not reach the service. Please try again.'),
            findsOneWidget,
          );
          expect(find.text('Understood'), findsOneWidget);
          await tester.pageBack();
          await tester.pumpAndSettle();
          await tap(find.text('Messages'));
          expect(
            tester
                .widget<TextField>(textFieldWithHint('Type a message...'))
                .controller!
                .text,
            'Understood',
          );
          await tap(find.text('Older messages'));
          await tap(find.byTooltip('Send message'));
          expect(writes, hasLength(2));
          expect(writes.last, writes.first);
          expect(reads, ['9', '9']);
          expect(find.text('Understood'), findsOneWidget);
          expect(find.text('First contact'), findsOneWidget);
          expect(
            tester
                .widget<TextField>(textFieldWithHint('Type a message...'))
                .controller!
                .text,
            isEmpty,
          );
        },
        () => MockClient((req) async {
          expect(req.headers['Authorization'], 'Bearer customer');
          if (req.url.path.endsWith('/requests')) {
            return ok({
              'items': [job],
              'nextCursor': null,
            });
          }
          if (req.url.queryParameters['limit'] == '1') {
            return ok({'request': job, 'viewerRole': 'CUSTOMER'});
          }
          if (req.url.path.contains('/read/')) {
            reads.add(req.url.pathSegments.last);
            return http.Response('', 204);
          }
          if (req.method == 'PUT') {
            expect(jsonDecode(req.body), {'text': 'Understood'});
            writes.add(req.url.path);
            delivered = true;
            if (writes.length == 1) {
              throw http.ClientException('Connection lost');
            }
            return ok(msg(10, 'Understood', 'CUSTOMER'));
          }
          if (req.url.queryParameters['before'] == '9') {
            if (++olderCalls == 1) {
              return http.Response('{"message":"Try later."}', 503);
            }
            return ok({
              'viewerRole': 'CUSTOMER',
              'items': [msg(8, 'First contact', 'CUSTOMER')],
              'nextCursor': null,
            });
          }
          return ok({
            'viewerRole': 'CUSTOMER',
            'items': [
              if (delivered) msg(10, 'Understood', 'CUSTOMER'),
              msg(9, 'Bring a wrench.', 'PROVIDER'),
            ],
            'nextCursor': 9,
          });
        }),
      );
    },
  );
  testWidgets(
    'provider opens the linked request after a receipt retry and returns to the draft reply',
    (tester) async {
      var receiptReads = 0;
      const receipt = {
        'id': 31,
        'marketCode': 'TZ',
        'area': 'Central',
        'currency': 'TZS',
        'startingPrice': '6500',
      };
      const job = {
        'id': 31,
        'title': 'Inspect kitchen tap',
        'description': 'Please find the leak.',
        'providerName': 'Pipe Shop',
        'serviceName': 'Inspection',
        'status': 'RECEIVED',
        'visitProposals': [],
      };
      await http.runWithClient(
        () async {
          await tester.pumpWidget(
            const MaterialApp(
              home: ConversationInboxPage.services(token: 'provider'),
            ),
          );
          await tester.pumpAndSettle();
          await tester.tap(find.text('Customer Jules'));
          await tester.pumpAndSettle();
          final field = textFieldWithHint('Type a message...');
          await tester.enterText(field, 'I can visit on Friday.');
          await tester.tap(find.text('View request'));
          await tester.pumpAndSettle();
          expect(find.text('Request temporarily unavailable.'), findsOneWidget);
          await tester.tap(find.text('Try again'));
          await tester.pumpAndSettle();
          expect(find.text('Request #31'), findsOneWidget);
          expect(find.text('Inspect kitchen tap'), findsOneWidget);
          expect(find.text('Starting price · TZS 6,500'), findsOneWidget);
          expect(find.text('Propose a visit'), findsOneWidget);
          await tester.pageBack();
          await tester.pumpAndSettle();
          expect(
            tester.widget<TextField>(field).controller!.text,
            'I can visit on Friday.',
          );
          expect(receiptReads, 2);
        },
        () => MockClient((req) async {
          expect(req.headers['Authorization'], 'Bearer provider');
          expect(req.method, 'GET');
          if (req.url.path.endsWith('/me/messages')) {
            return http.Response(
              jsonEncode({
                'items': [
                  {
                    'requestId': 31,
                    'serviceName': 'Inspection',
                    'member': {'displayName': 'Customer Jules'},
                    'latestMessage': {
                      'id': 91,
                      'sentByMe': true,
                      'text': 'Checking the schedule.',
                    },
                    'unreadCount': 0,
                  },
                ],
                'nextCursor': null,
              }),
              200,
            );
          }
          if (req.url.path.endsWith('/incoming-requests/31')) {
            if (++receiptReads == 1) {
              return http.Response(
                '{"message":"Request temporarily unavailable."}',
                503,
              );
            }
            return http.Response(jsonEncode(receipt), 200);
          }
          expect(req.url.path, '/api/v1/me/services/conversations/31');
          return http.Response(
            jsonEncode({
              'request': job,
              'viewerRole': 'PROVIDER',
              'items': [],
              'nextCursor': null,
            }),
            200,
          );
        }),
      );
    },
  );
}
