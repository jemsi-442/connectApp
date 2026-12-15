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
    'inbox retries at the top and offers updates without moving older conversations',
    (tester) async {
      final delayed = Completer<http.Response>();
      final requests = <Map<String, String>>[];
      http.Response page(
        String preview, {
        String? cursor,
        int id = 7,
        int count = 1,
      }) => http.Response(
        jsonEncode({
          'items': [
            for (var i = 0; i < count; i++)
              {
                'kind': 'ASSET',
                'listingTitle': 'Garden room',
                'conversationId': id + i,
                'member': {'displayName': 'Sam'},
                'unreadCount': 1,
                'latestMessage': {
                  'id': 10,
                  'text': i == 0 ? preview : '$preview $i',
                  'sentByMe': false,
                },
              },
          ],
          'nextCursor': cursor,
        }),
        200,
      );
      Future<void> tick() async {
        await tester.pump(const Duration(seconds: 10));
        await tester.pumpAndSettle();
      }

      await http.runWithClient(
        () async {
          await tester.pumpWidget(
            const MaterialApp(
              home: ConversationInboxPage.marketplace(token: 'buyer'),
            ),
          );
          await tester.pumpAndSettle();
          await tester.tap(find.text('Unread'));
          await tester.pumpAndSettle();
          await tester.enterText(find.byType(TextField), 'garden');
          await tester.pump(const Duration(milliseconds: 400));
          await tester.pumpAndSettle();
          await tick();
          expect(find.text('First preview'), findsOneWidget);
          expect(
            find.text('Could not refresh conversations. Retrying…'),
            findsOneWidget,
          );
          await tick();
          expect(find.text('Updated preview'), findsOneWidget);
          expect(
            find.text('Could not refresh conversations. Retrying…'),
            findsNothing,
          );
          expect(requests.last, {
            'kind': 'MARKETPLACE',
            'folder': 'unread',
            'q': 'garden',
          });
          tester.binding.handleAppLifecycleStateChanged(
            AppLifecycleState.inactive,
          );
          final beforePause = requests.length;
          await tick();
          expect(requests, hasLength(beforePause));
          tester.binding.handleAppLifecycleStateChanged(
            AppLifecycleState.resumed,
          );
          await tick();
          await tester.tap(find.text('More conversations'));
          await tester.pumpAndSettle();
          expect(requests.last['before'], 'older');
          delayed.complete(page('Late preview'));
          await tester.pumpAndSettle();
          await tick();
          expect(find.text('Show updates'), findsNothing);
          expect(find.text('Updated preview'), findsOneWidget);
          expect(find.text('Older conversation'), findsOneWidget);
          expect(find.text('Late preview'), findsNothing);
          final scroll = tester
              .widget<ListView>(find.byType(ListView))
              .controller!;
          scroll.jumpTo(320);
          await tester.pumpAndSettle();
          final readingPosition = scroll.offset;
          expect(readingPosition, greaterThan(0));
          await tick();
          expect(find.text('Show updates'), findsOneWidget);
          expect(scroll.offset, readingPosition);
          expect(find.text('New inquiry'), findsNothing);
          expect(requests.last, {
            'kind': 'MARKETPLACE',
            'folder': 'unread',
            'q': 'garden',
          });
          await tester.tap(find.text('Show updates'));
          await tester.pumpAndSettle();
          expect(scroll.offset, 0);
          expect(find.text('Show updates'), findsNothing);
          expect(find.text('New inquiry'), findsOneWidget);
          expect(find.text('Older conversation'), findsNothing);
        },
        () => MockClient((req) async {
          expect(req.method, 'GET');
          requests.add(req.url.queryParameters);
          if (req.url.queryParameters.containsKey('before')) {
            return page('Older conversation', id: 20, count: 10);
          }
          return switch (requests.length) {
            4 => http.Response('{}', 503),
            5 || 8 => page('Updated preview', cursor: 'older'),
            6 => delayed.future,
            9 => page('New inquiry'),
            _ => page('First preview', cursor: 'older'),
          };
        }),
      );
    },
  );

  testWidgets(
    'returning to an older inquiry refreshes that buyer and preserves pagination',
    (tester) async {
      final scopedQueries = <Map<String, String>>[];
      var read = false;
      const buyer = '0ebf41fd-035a-4372-9497-bae0ef36efb8';
      Map<String, dynamic> inquiry(int id) => {
        'kind': 'ASSET',
        'listingId': 3,
        'conversationId': id,
        'listingTitle': 'Garden room',
        'member': {
          'memberId': id == 4 ? buyer : 'member-$id',
          'displayName': 'Buyer $id',
        },
        'unreadCount': 1,
        'latestMessage': {
          'id': id,
          'text': 'Garden inquiry $id',
          'sentByMe': false,
        },
      };
      http.Response page(List<int> ids, [String? cursor]) => http.Response(
        jsonEncode({'items': ids.map(inquiry).toList(), 'nextCursor': cursor}),
        200,
      );
      await http.runWithClient(
        () async {
          await tester.pumpWidget(
            const MaterialApp(
              home: ConversationInboxPage.marketplace(token: 'owner'),
            ),
          );
          await tester.pumpAndSettle();
          await tester.tap(find.text('Unread'));
          await tester.enterText(find.byType(TextField), 'Garden');
          await tester.pump(const Duration(milliseconds: 400));
          await tester.pumpAndSettle();
          await tester.tap(find.text('More conversations'));
          await tester.pumpAndSettle();
          final scroll = tester
              .widget<ListView>(find.byType(ListView))
              .controller!;
          await tester.scrollUntilVisible(
            find.text('Buyer 4'),
            120,
            scrollable: find.descendant(
              of: find.byType(ListView),
              matching: find.byType(Scrollable),
            ),
          );
          final position = scroll.offset;
          expect(position, greaterThan(0));
          await tester.tap(find.text('Buyer 4'));
          await tester.pumpAndSettle();
          expect(read, isTrue);
          await tester.pageBack();
          await tester.pumpAndSettle();
          expect(scroll.offset, position);
          await tester.tap(find.text('Retry'));
          await tester.pumpAndSettle();
          expect(scroll.offset, position);
          expect(find.text('Buyer 4'), findsNothing);
          expect(find.text('Buyer 5'), findsOneWidget);
          expect(
            scopedQueries,
            List.filled(2, {
              'kind': 'ASSET',
              'listingId': '3',
              'memberId': buyer,
              'folder': 'unread',
              'q': 'Garden',
            }),
          );
          scroll.jumpTo(scroll.position.maxScrollExtent);
          await tester.pumpAndSettle();
          await tester.tap(find.text('More conversations'));
          await tester.pumpAndSettle();
          expect(find.text('Buyer 11'), findsOneWidget);
        },
        () => MockClient((req) async {
          if (req.url.path.endsWith('/assets/conversations/4')) {
            return http.Response(
              jsonEncode({
                'items': [
                  {
                    ...inquiry(4)['latestMessage'],
                    'createdAt': '2026-12-04T12:00:00Z',
                  },
                ],
              }),
              200,
            );
          }
          if (req.url.path.endsWith('/assets/conversations/4/read/4')) {
            expect(req.method, 'PUT');
            read = true;
            return http.Response('', 204);
          }
          expect(req.url.path, '/api/v1/me/messages');
          final q = req.url.queryParameters;
          if (q.containsKey('memberId')) {
            scopedQueries.add(q);
            return scopedQueries.length == 1
                ? http.Response('{}', 503)
                : page(read ? [] : [4]);
          }
          return switch (q['before']) {
            'older' => page(List.generate(9, (i) => i + 2), 'last'),
            'last' => page([11]),
            _ => page([1], 'older'),
          };
        }),
      );
    },
  );

  testWidgets(
    'switching conversation type preserves search and folder and discards the previous page cursor',
    (tester) async {
      final requests = <Map<String, String>>[];
      final olderListings = Completer<http.Response>();
      http.Response page({String? name, String? cursor}) => http.Response(
        jsonEncode({
          'items': [
            if (name != null)
              {
                'kind': 'ASSET',
                'listingTitle': name,
                'conversationId': 7,
                'member': {'displayName': 'Sam'},
                'unreadCount': 1,
                'latestMessage': {
                  'id': 8,
                  'text': 'Available Friday',
                  'sentByMe': false,
                },
              },
          ],
          'nextCursor': cursor,
        }),
        200,
      );
      Future<void> choose(String label) async {
        await tester.tap(find.byTooltip('Conversation type'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));
        await tester.tap(
          find.widgetWithText(CheckedPopupMenuItem<String>, label),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));
      }

      await http.runWithClient(
        () async {
          await tester.pumpWidget(
            const MaterialApp(
              home: ConversationInboxPage.marketplace(token: 'member'),
            ),
          );
          await tester.pumpAndSettle();
          await tester.tap(find.text('Unread'));
          await tester.pumpAndSettle();
          await tester.enterText(find.byType(TextField), 'Friday');
          await tester.pump(const Duration(milliseconds: 400));
          await choose('Listings');
          await tester.pumpAndSettle();
          expect(requests.last, {
            'kind': 'ASSET',
            'folder': 'unread',
            'q': 'Friday',
          });
          expect(find.text('Sam'), findsOneWidget);
          await tester.tap(find.text('More conversations'));
          await tester.pump();
          expect(requests.last, {
            'kind': 'ASSET',
            'folder': 'unread',
            'q': 'Friday',
            'before': 'listing-cursor',
          });
          await choose('Food orders');
          olderListings.complete(page(name: 'Older room'));
          await tester.pumpAndSettle();
          expect(find.text('Older room'), findsNothing);
          expect(find.text('Sam'), findsNothing);
          expect(find.text('More conversations'), findsNothing);
          for (final (label, kind) in [
            ('Food orders', 'FOOD'),
            ('Services', 'SERVICE'),
            ('All types', 'MARKETPLACE'),
          ]) {
            if (kind != 'FOOD') await choose(label);
            expect(requests.last, {
              'kind': kind,
              'folder': 'unread',
              'q': 'Friday',
            });
          }
          tester.view.devicePixelRatio = 1;
          tester.view.physicalSize = const Size(1200, 800);
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          await tester.pumpAndSettle();
          expect(
            tester
                .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'Unread'))
                .selected,
            isTrue,
          );
          expect(
            tester
                .widget<TextField>(textFieldWithHint('Search conversations...'))
                .controller!
                .text,
            'Friday',
          );
          await tester.tap(find.byTooltip('Clear search'));
          await tester.pumpAndSettle();
          expect(requests.last, {'kind': 'MARKETPLACE', 'folder': 'unread'});
          await tester.tap(find.text('All conversations'));
          await tester.pumpAndSettle();
          expect(requests.last, {'kind': 'MARKETPLACE', 'folder': 'all'});
        },
        () => MockClient((req) async {
          final q = req.url.queryParameters;
          requests.add(q);
          if (q.containsKey('before')) return olderListings.future;
          if (q['kind'] == 'ASSET') {
            return page(name: 'Balcony room', cursor: 'listing-cursor');
          }
          return page();
        }),
      );
    },
  );

  testWidgets(
    'marketplace inbox searches and opens mixed conversations with overlapping message IDs',
    (tester) async {
      // Keep the first page visible so archive exercises the full-folder refresh.
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(800, 900);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      const rows = [
        {'kind': 'FOOD', 'orderId': 4, 'restaurantName': 'Lake Cafe'},
        {'kind': 'ASSET', 'conversationId': 6, 'listingTitle': 'Garden room'},
        {'kind': 'SERVICE', 'requestId': 7, 'serviceName': 'Tap repair'},
      ];
      final histories = <String>[];
      final archives = <String>[];
      final queries = <Map<String, String>>[];
      await http.runWithClient(
        () async {
          await tester.pumpWidget(
            const MaterialApp(
              home: ConversationInboxPage.marketplace(token: 'member'),
            ),
          );
          await tester.pumpAndSettle();
          await tester.tap(find.text('Unread'));
          await tester.pumpAndSettle();
          final search = textFieldWithHint('Search conversations...');
          await tester.enterText(search, 'Friday');
          await tester.pump(const Duration(milliseconds: 400));
          await tester.pumpAndSettle();
          for (final (member, title) in [
            ('Food customer', 'Lake Cafe · Order #4'),
            ('Asset customer', 'Garden room'),
            ('Service customer', 'Tap repair · Request #7'),
          ]) {
            await tester.ensureVisible(find.text(member));
            await tester.tap(find.text(member));
            await tester.pumpAndSettle();
            expect(find.text('Matching messages'), findsOneWidget);
            expect(find.text(title), findsOneWidget);
            expect(find.text('Friday works'), findsOneWidget);
            if (title.contains('Order')) {
              expect(find.byTooltip('View order'), findsOneWidget);
            }
            await tester.pageBack();
            await tester.pumpAndSettle();
            final tile = find.ancestor(
              of: find.text(member),
              matching: find.byType(InkWell),
            );
            final archive = find.descendant(
              of: tile,
              matching: find.byTooltip('Archive conversation'),
            );
            await tester.ensureVisible(archive);
            await tester.tap(archive);
            await tester.pumpAndSettle();
          }
          expect(queries.last, {
            'kind': 'MARKETPLACE',
            'folder': 'unread',
            'q': 'Friday',
          });
          expect(histories, [
            '/api/v1/me/food/conversations/4',
            '/api/v1/me/assets/conversations/6',
            '/api/v1/me/services/conversations/7',
          ]);
          expect(archives, [
            for (final kind in ['food', 'asset', 'service'])
              '/api/v1/me/messages/$kind/10/archive',
          ]);
        },
        () => MockClient((req) async {
          final path = req.url.path;
          final q = req.url.queryParameters;
          if (path == '/api/v1/me/messages') {
            queries.add(q);
            expect(q['kind'], 'MARKETPLACE');
            return http.Response(
              jsonEncode({
                'items': [
                  for (final row in rows)
                    {
                      ...row,
                      'member': {
                        'displayName': switch (row['kind']) {
                          'FOOD' => 'Food customer',
                          'ASSET' => 'Asset customer',
                          _ => 'Service customer',
                        },
                      },
                      'unreadCount': 1,
                      if (q.containsKey('q')) 'matchedMessageId': 10,
                      'latestMessage': {
                        'id': 10,
                        'text': 'Friday works',
                        'sentByMe': false,
                      },
                    },
                ],
              }),
              200,
            );
          }
          if (req.method == 'PUT') {
            archives.add(path);
            expect(jsonDecode(req.body), {'archived': true});
            return http.Response('', 204);
          }
          histories.add(path);
          expect(q, {'q': 'Friday'});
          return http.Response(
            jsonEncode({
              if (path.contains('/assets/')) ...{
                'listingTitle': 'Garden room',
                'member': {'displayName': 'Pat'},
              } else
                'viewerRole': path.contains('/food/') ? 'BUYER' : 'CUSTOMER',
              'items': [
                {
                  'id': 10,
                  'text': 'Friday works',
                  'sentByMe': false,
                  'createdAt': '2026-12-04T12:00:00Z',
                },
              ],
            }),
            200,
          );
        }),
      );
    },
  );

  testWidgets(
    'listing folders keep the listing filter and archive the displayed asset message',
    (tester) async {
      var archived = false;
      final writes = <bool>[];
      await http.runWithClient(
        () async {
          await tester.pumpWidget(
            const MaterialApp(
              home: ConversationInboxPage.listing(
                token: 'owner',
                listingId: 4,
                listingTitle: 'Garden room',
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(find.text('Garden room'), findsOneWidget);
          expect(find.text('Kai'), findsOneWidget);
          await tester.tap(find.byTooltip('Archive conversation'));
          await tester.pumpAndSettle();
          expect(
            find.text('No inquiries for this listing yet.'),
            findsOneWidget,
          );
          await tester.tap(find.text('Undo archive'));
          await tester.pumpAndSettle();
          expect(find.text('Try again shortly.'), findsOneWidget);
          await tester.pump(const Duration(seconds: 5));
          await tester.pumpAndSettle();
          await tester.tap(find.text('Undo archive'));
          await tester.pumpAndSettle();
          expect(find.text('Kai'), findsOneWidget);
          await tester.tap(find.byTooltip('Archive conversation'));
          await tester.pumpAndSettle();
          await tester.tap(find.text('Archived'));
          await tester.pumpAndSettle();
          expect(find.text('Undo archive'), findsNothing);
          expect(find.text('Kai'), findsOneWidget);
          await tester.tap(find.byTooltip('Restore conversation'));
          await tester.pumpAndSettle();
          expect(find.text('No archived inquiries.'), findsOneWidget);
          await tester.tap(find.byTooltip('Dismiss undo'));
          await tester.pumpAndSettle();
          expect(find.text('Undo restore'), findsNothing);
          expect(writes, [true, false, false, true, false]);
        },
        () => MockClient((req) async {
          expect(req.headers['Authorization'], 'Bearer owner');
          if (req.method == 'PUT') {
            expect(req.url.path, '/api/v1/me/messages/asset/12/archive');
            writes.add(jsonDecode(req.body)['archived'] as bool);
            if (writes.length == 2) {
              return http.Response('{"message":"Try again shortly."}', 503);
            }
            archived = writes.last;
            return http.Response('', 204);
          }
          expect(req.url.path, '/api/v1/me/messages');
          final q = req.url.queryParameters;
          expect(q['kind'], 'ASSET');
          expect(q['listingId'], '4');
          return http.Response(
            jsonEncode({
              'items': [
                if ((q['folder'] == 'archive') == archived)
                  {
                    'listingId': 4,
                    'listingTitle': 'Garden room',
                    'conversationId': 7,
                    'member': {'displayName': 'Kai'},
                    'latestMessage': {
                      'id': 12,
                      'sentByMe': false,
                      'text': 'Can I visit?',
                    },
                    'unreadCount': 1,
                  },
              ],
            }),
            200,
          );
        }),
      );
    },
  );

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
        'latestMessage': {
          'id': id + 10,
          'sentByMe': false,
          'text': 'Repair $id',
        },
        'unreadCount': count,
      };
      http.Response page(List items, [String? next]) => http.Response(
        jsonEncode({'items': items, 'nextCursor': next, 'unreadThreads': 5}),
        200,
      );

      await http.runWithClient(
        () async {
          await tester.pumpWidget(
            const MaterialApp(
              home: ConversationInboxPage.services(token: 'member'),
            ),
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
  for (final restore in [false, true]) {
    final action = restore ? 'Restore conversation' : 'Archive conversation';
    testWidgets(
      '$action keeps the reading position and an in-flight older page',
      (tester) async {
        final write = Completer<http.Response>();
        final lastPage = Completer<http.Response>();
        final writes = <String>[];
        final reads = <Map<String, String>>[];
        http.Response page(
          List<int> ids, {
          String? cursor,
          bool newReply = false,
        }) => http.Response(
          jsonEncode({
            'items': [
              for (final id in ids)
                {
                  'kind': 'SERVICE',
                  'requestId': id,
                  'serviceName': 'Tap repair',
                  'member': {'displayName': 'Provider $id'},
                  'unreadCount': 0,
                  'latestMessage': {
                    'id': newReply ? 24 : id,
                    'text': newReply ? 'New reply' : 'Repair $id',
                    'sentByMe': false,
                  },
                },
            ],
            'nextCursor': cursor,
          }),
          200,
        );
        await http.runWithClient(
          () async {
            await tester.pumpWidget(
              const MaterialApp(
                home: ConversationInboxPage.services(token: 'member'),
              ),
            );
            await tester.pumpAndSettle();
            if (restore) await tester.tap(find.text('Archived'));
            await tester.enterText(find.byType(TextField), 'repair');
            await tester.pump(const Duration(milliseconds: 400));
            await tester.pumpAndSettle();
            await tester.tap(find.text('More conversations'));
            await tester.pumpAndSettle();
            final scroll = tester
                .widget<ListView>(find.byType(ListView))
                .controller!;
            final tile = find.widgetWithText(ListTile, 'Provider 4');
            await tester.ensureVisible(tile);
            final position = scroll.offset;
            expect(position, greaterThan(0));
            await tester.tap(
              find.descendant(of: tile, matching: find.byTooltip(action)),
            );
            await tester.pump();
            scroll.jumpTo(scroll.position.maxScrollExtent);
            await tester.pump();
            await tester.tap(find.text('More conversations'));
            await tester.pump();
            scroll.jumpTo(position);
            await tester.pump();
            write.complete(http.Response('', 204));
            await tester.pump();
            final expectedQuery = {
              'kind': 'SERVICE',
              'folder': restore ? 'archive' : 'all',
              'q': 'repair',
            };
            expect(reads.last, {...expectedQuery, 'requestId': '4'});
            lastPage.complete(page([11]));
            await tester.pumpAndSettle();
            expect(scroll.offset, position);
            expect(find.text('Repair 4'), findsNothing);
            expect(
              find.text('New reply'),
              restore ? findsNothing : findsOneWidget,
            );
            expect(find.text('Provider 5'), findsOneWidget);
            expect(writes, ['/api/v1/me/messages/service/4/archive']);
            final undo = find.text(restore ? 'Undo restore' : 'Undo archive');
            await tester.tap(undo);
            await tester.pumpAndSettle();
            expect(undo, findsNothing);
            expect(
              writes,
              List.filled(2, '/api/v1/me/messages/service/4/archive'),
            );
            expect(
              find.text(restore ? 'Repair 4' : 'New reply'),
              findsOneWidget,
            );
            expect(scroll.offset, position);
            expect(reads.last, {...expectedQuery, 'requestId': '4'});
            scroll.jumpTo(scroll.position.maxScrollExtent);
            await tester.pumpAndSettle();
            expect(find.text('Repair 11'), findsOneWidget);
          },
          () => MockClient((req) async {
            if (req.method == 'PUT') {
              writes.add(req.url.path);
              expect(jsonDecode(req.body), {
                'archived': writes.length == 1 ? !restore : restore,
              });
              return write.future;
            }
            final q = req.url.queryParameters;
            reads.add(q);
            if (q.containsKey('requestId')) {
              return page(
                restore && writes.length == 1 ? [] : [4],
                newReply: !restore,
              );
            }
            return switch (q['before']) {
              'older' => page(List.generate(9, (i) => i + 2), cursor: 'last'),
              'last' => lastPage.future,
              _ => page([1], cursor: 'older'),
            };
          }),
        );
      },
    );
  }

  testWidgets(
    'archive retries target the displayed message and keep a newer reply in the inbox',
    (tester) async {
      var latest = 21;
      final writes = <String>[];
      await http.runWithClient(
        () async {
          await tester.pumpWidget(
            const MaterialApp(
              home: ConversationInboxPage.services(token: 'member'),
            ),
          );
          await tester.pumpAndSettle();
          await tester.tap(find.byTooltip('Archive conversation'));
          await tester.pumpAndSettle();
          expect(find.text('Try archiving again.'), findsOneWidget);
          expect(find.text('Message 21'), findsOneWidget);
          await tester.tap(find.byTooltip('Archive conversation'));
          await tester.pumpAndSettle();
          expect(
            writes,
            List.filled(2, '/api/v1/me/messages/service/21/archive'),
          );
          expect(find.text('Message 22'), findsOneWidget);
          expect(find.text('1 unread'), findsOneWidget);
          latest = 23;
          await tester.pump(const Duration(seconds: 10));
          await tester.pumpAndSettle();
          expect(find.text('Message 23'), findsOneWidget);
          await tester.tap(find.text('Undo archive'));
          await tester.pumpAndSettle();
          expect(
            writes,
            List.filled(3, '/api/v1/me/messages/service/21/archive'),
          );
          expect(find.text('Message 23'), findsOneWidget);
          expect(find.text('Undo archive'), findsNothing);
        },
        () => MockClient((req) async {
          expect(req.headers['Authorization'], 'Bearer member');
          if (req.method == 'PUT') {
            writes.add(req.url.path);
            expect(jsonDecode(req.body), {'archived': writes.length < 3});
            if (writes.length == 1) {
              return http.Response('{"message":"Try archiving again."}', 503);
            }
            if (writes.length == 2) latest = 22;
            return http.Response('', 204);
          }
          expect(req.url.queryParameters, {'kind': 'SERVICE', 'folder': 'all'});
          return http.Response(
            jsonEncode({
              'items': [
                {
                  'requestId': 7,
                  'serviceName': 'Tap repair',
                  'member': {'displayName': 'Sam'},
                  'latestMessage': {
                    'id': latest,
                    'sentByMe': false,
                    'text': 'Message $latest',
                  },
                  'unreadCount': 1,
                },
              ],
              'nextCursor': null,
            }),
            200,
          );
        }),
      );
    },
  );
  testWidgets(
    'a newer search wins, paging and folder changes preserve the term, and clearing resets the cursor',
    (tester) async {
      final slow = Completer<http.Response>();
      final requests = <Map<String, String>>[];
      http.Response page(String name, [String? cursor]) => http.Response(
        jsonEncode({
          'items': [
            {
              'requestId': 7,
              'serviceName': 'Plumbing',
              'member': {'displayName': name},
              'latestMessage': {
                'id': 12,
                'sentByMe': false,
                'text': 'Available',
              },
              'unreadCount': 0,
            },
          ],
          'nextCursor': cursor,
        }),
        200,
      );

      await http.runWithClient(
        () async {
          await tester.pumpWidget(
            const MaterialApp(
              home: ConversationInboxPage.services(token: 'member'),
            ),
          );
          await tester.pumpAndSettle();
          final field = textFieldWithHint('Search conversations...');
          await tester.enterText(field, 'old');
          await tester.pump(const Duration(milliseconds: 400));
          await tester.enterText(field, '  tap & seal  ');
          await tester.pump(const Duration(milliseconds: 400));
          await tester.pumpAndSettle();
          slow.complete(page('Stale result'));
          await tester.pumpAndSettle();
          expect(find.text('Stale result'), findsNothing);
          expect(find.text('First result'), findsOneWidget);
          await tester.tap(find.text('More conversations'));
          await tester.pumpAndSettle();
          expect(requests.last, {
            'kind': 'SERVICE',
            'folder': 'all',
            'q': 'tap & seal',
            'before': 'cursor1',
          });
          await tester.tap(find.text('Archived'));
          await tester.pumpAndSettle();
          expect(requests.last, {
            'kind': 'SERVICE',
            'folder': 'archive',
            'q': 'tap & seal',
          });
          expect(
            find.text('No matching conversations in this folder.'),
            findsOneWidget,
          );
          await tester.tap(find.byTooltip('Clear search'));
          await tester.pumpAndSettle();
          expect(requests.last, {'kind': 'SERVICE', 'folder': 'archive'});
          expect(
            find.text('No archived service conversations.'),
            findsOneWidget,
          );
        },
        () => MockClient((req) async {
          final q = req.url.queryParameters;
          requests.add(q);
          if (q['q'] == 'old') return slow.future;
          if (q['folder'] == 'archive' || q['q'] == null) {
            return http.Response('{"items":[],"nextCursor":null}', 200);
          }
          if (q.containsKey('before')) return page('Second result');
          return page('First result', 'cursor1');
        }),
      );
    },
  );
}
