import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:jaytrix_connect/assets_page.dart';
import 'package:jaytrix_connect/main.dart' show ConnectApp;
import 'package:jaytrix_connect/service_requests_page.dart'
    show ListingInquiryPage;

http.Response json(Object body, [int status = 200]) =>
    http.Response(jsonEncode(body), status);

final example = {
  'id': 1,
  'marketCode': 'TZ',
  'area': 'Mikocheni',
  'category': 'ROOM',
  'terms': 'MONTHLY_RENT',
  'title': 'Room with a balcony',
  'description': 'A furnished room.',
  'price': '350000',
  'currency': 'TZS',
  'owner': {'displayName': 'Test member'},
};

void main() {
  testWidgets(
    'a late all-assets response cannot replace the selected category',
    (tester) async {
      final slow = Completer<http.Response>();
      var detailReads = 0;
      await http.runWithClient(
        () async {
          await tester.pumpWidget(
            const MaterialApp(
              home: AssetsPage.browse(
                market: (name: 'Tanzania', code: 'TZ', currency: 'TZS'),
              ),
            ),
          );
          await tester.tap(find.text('Rooms'));
          await tester.pump();
          await tester.pump();
          slow.complete(json({'items': [], 'nextCursor': null}));
          await tester.pumpAndSettle();
          expect(find.text('Room with a balcony'), findsOneWidget);
          await tester.tap(find.text('Room with a balcony'));
          await tester.pumpAndSettle();
          await tester.tap(find.text('Try again'));
          await tester.pumpAndSettle();
          expect(find.text('TZS 350,000'), findsOneWidget);
          expect(find.text('A furnished room.'), findsOneWidget);
          expect(find.text('Mikocheni · Tanzania'), findsOneWidget);
          expect(find.byTooltip('Expand photo'), findsNothing);
          expect(find.text('Message owner'), findsNothing);
          expect(find.text('Sign in to message owner'), findsNothing);
        },
        () => MockClient((req) async {
          if (req.url.path.endsWith('/assets/1')) {
            if (++detailReads == 1) return json({}, 503);
            return json(example);
          }
          expect(req.url.queryParameters['market'], 'TZ');
          if (req.url.queryParameters['category'] == 'ROOM') {
            return json({
              'items': [example],
              'nextCursor': null,
            });
          }
          return slow.future;
        }),
      );
    },
  );

  for (final ownListing in [false, true]) {
    testWidgets(
      ownListing
          ? 'signing in as the listing owner keeps the detail open'
          : 'guest can cancel, then sign in and contact the same owner',
      (tester) async {
        final listing = {
          ...example,
          'owner': {'displayName': 'Test member', 'memberId': 'owner'},
        };
        final folders = <String?>[];
        Future<void> tapText(String text) async {
          final target = find.text(text);
          await tester.ensureVisible(target);
          await tester.pumpAndSettle();
          await tester.tap(target);
          await tester.pumpAndSettle();
        }

        Future<void> back() async {
          final button = find.byTooltip('Back');
          if (button.evaluate().isNotEmpty) {
            await tester.tap(button.first);
          } else {
            await tester.binding.handlePopRoute();
          }
          await tester.pumpAndSettle();
        }

        await http.runWithClient(
          () async {
            await tester.pumpWidget(const ConnectApp());
            await tester.pumpAndSettle();
            await tapText('Browse assets by market');
            await tapText('Tanzania');
            await tapText('Rooms');
            await tapText('Room with a balcony');
            await tapText('Sign in to message owner');
            await back();
            expect(find.text('Listing details'), findsOneWidget);
            await tapText('Sign in to message owner');
            await tester.enterText(
              find.byKey(const ValueKey('email')),
              'member@example.test',
            );
            await tester.enterText(
              find.byKey(const ValueKey('password')),
              'test-password',
            );
            await tapText('Sign in');
            if (ownListing) {
              expect(find.text('This is your listing.'), findsOneWidget);
              expect(folders, isEmpty);
            } else {
              expect(find.text('To Test member'), findsOneWidget);
              expect(find.text('Send message'), findsOneWidget);
              expect(folders, ['all', 'archive']);
              await back();
              expect(find.text('Message owner'), findsOneWidget);
            }
            await back();
            expect(
              tester
                  .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'Rooms'))
                  .selected,
              isTrue,
            );
            await tapText('Room with a balcony');
            expect(
              find.text(ownListing ? 'This is your listing.' : 'Message owner'),
              findsOneWidget,
            );
            await back();
            await back();
            expect(find.text('Welcome, Member'), findsOneWidget);
            await tapText('Sign out');
            expect(find.text('Browse assets by market'), findsOneWidget);
          },
          () => MockClient((req) async {
            final path = req.url.path;
            if (path.endsWith('/markets')) {
              return json([
                {'countryCode': 'TZ', 'name': 'Tanzania', 'currency': 'TZS'},
              ]);
            }
            if (path.endsWith('/assets')) {
              return json({
                'items': [listing],
                'nextCursor': null,
              });
            }
            if (path.endsWith('/assets/1')) return json(listing);
            if (path.endsWith(':signInWithPassword')) {
              return json({
                'idToken': 'test-token',
                'refreshToken': 'test-refresh-token',
              });
            }
            expect(req.headers['Authorization'], 'Bearer test-token');
            if (path.endsWith('/me')) {
              return json({
                'displayName': 'Member',
                'memberId': ownListing ? 'owner' : 'buyer',
              });
            }
            expect(req.method, 'GET');
            if (req.url.queryParameters['listingId'] != null) {
              expect(req.url.queryParameters['memberId'], 'owner');
              expect(req.url.queryParameters['listingId'], '1');
              folders.add(req.url.queryParameters['folder']);
            }
            return json({'items': [], 'unreadCount': 0});
          }),
        );
      },
    );
  }

  for (final archived in [false, true]) {
    testWidgets(
      archived
          ? 'contact opens the archived listing conversation'
          : 'retrying an inquiry reuses the original message key',
      (tester) async {
        final writes = <Uri>[];
        final folders = <String?>[];
        await http.runWithClient(
          () async {
            await tester.pumpWidget(
              const MaterialApp(
                home: ListingInquiryPage(
                  token: 'buyer',
                  listingId: 7,
                  title: 'Garden room',
                  ownerId: 'owner',
                ),
              ),
            );
            await tester.pumpAndSettle();
            expect(folders, ['all', 'archive']);
            if (!archived) {
              await tester.enterText(
                find.widgetWithText(TextField, 'Message'),
                'Is it available?',
              );
              await tester.pump();
              await tester.tap(find.text('Send message'));
              await tester.pumpAndSettle();
              expect(find.text('Please retry.'), findsOneWidget);
              await tester.tap(find.text('Send message'));
              await tester.pumpAndSettle();
              expect(writes, hasLength(2));
              expect(writes.first, writes.last);
            } else {
              expect(writes, isEmpty);
            }
            expect(find.text('Messages'), findsOneWidget);
            expect(find.text('Is it available?'), findsOneWidget);
            expect(find.text('With Owner'), findsOneWidget);
            final reply = find.byWidgetPredicate(
              (widget) =>
                  widget is TextField &&
                  widget.decoration?.hintText == 'Type a message...',
            );
            await tester.enterText(reply, 'Can I visit tomorrow?');
            await tester.tap(find.text('View listing'));
            await tester.pumpAndSettle();
            expect(find.text('Listing details'), findsOneWidget);
            if (archived) {
              expect(
                find.text('This listing is no longer available.'),
                findsOneWidget,
              );
            } else {
              expect(find.text('TZS 350,000'), findsOneWidget);
              expect(find.text('Sign in to message owner'), findsNothing);
              expect(find.text('Message owner'), findsNothing);
            }
            await tester.tap(find.byTooltip('Back'));
            await tester.pumpAndSettle();
            expect(
              tester.widget<TextField>(reply).controller!.text,
              'Can I visit tomorrow?',
            );
          },
          () => MockClient((req) async {
            if (req.url.path == '/api/v1/assets/7') {
              expect(req.method, 'GET');
              return archived
                  ? json({}, 404)
                  : json({
                      ...example,
                      'id': 7,
                      'title': 'Garden room',
                      'owner': {'displayName': 'Owner', 'memberId': 'owner'},
                    });
            }
            expect(req.headers['Authorization'], 'Bearer buyer');
            if (req.url.path == '/api/v1/me/messages') {
              final q = req.url.queryParameters;
              expect(q['listingId'], '7');
              expect(q['memberId'], 'owner');
              expect(q['kind'], 'ASSET');
              folders.add(q['folder']);
              return json({
                'items': [
                  if (archived && q['folder'] == 'archive')
                    {'conversationId': 42},
                ],
              });
            }
            if (req.method == 'PUT') {
              expect(
                req.url.path,
                startsWith('/api/v1/me/assets/listings/7/messages/'),
              );
              expect(jsonDecode(req.body), {'text': 'Is it available?'});
              writes.add(req.url);
              return writes.length == 1
                  ? json({'message': 'Please retry.'}, 503)
                  : json({'conversationId': 42});
            }
            expect(req.url.path, '/api/v1/me/assets/conversations/42');
            return json({
              'listingId': 7,
              'listingTitle': 'Garden room',
              'member': {'displayName': 'Owner'},
              'items': [
                {
                  'id': 3,
                  'sentByMe': true,
                  'text': 'Is it available?',
                  'createdAt': '2026-12-04T12:00:00Z',
                },
              ],
            });
          }),
        );
      },
    );
  }

  testWidgets('retrying a draft keeps its key and refreshes the owner list', (
    tester,
  ) async {
    final writes = <Uri>[];
    await http.runWithClient(
      () async {
        await tester.pumpWidget(
          const MaterialApp(home: AssetsPage.mine(token: 'test-token')),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('New listing'));
        await tester.pumpAndSettle();
        for (final (label, value) in [
          ('Title', 'Room with a balcony'),
          ('Area', 'Mikocheni'),
          ('Price (TZS)', '350000'),
          ('Description', 'A furnished room.'),
        ]) {
          final field = find.widgetWithText(TextFormField, label);
          await tester.ensureVisible(field);
          await tester.enterText(field, value);
        }
        // Reflow the editor while the draft is still unsaved.
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        tester.view.devicePixelRatio = 1;
        for (final width in [1280.0, 390.0]) {
          tester.view.physicalSize = Size(width, 844);
          await tester.pumpAndSettle();
          final photo = tester.getTopLeft(find.text('Cover photo'));
          final details = tester.getTopLeft(find.text('Listing details'));
          if (width > 800) {
            expect(photo.dx, greaterThan(details.dx));
          } else {
            expect(photo.dy, lessThan(details.dy));
          }
          expect(
            tester
                .widget<TextFormField>(
                  find.widgetWithText(TextFormField, 'Title'),
                )
                .controller!
                .text,
            'Room with a balcony',
          );
        }
        FocusManager.instance.primaryFocus?.unfocus();
        await tester.pumpAndSettle();
        final save = find.text('Save draft');
        await tester.ensureVisible(save);
        await tester.pumpAndSettle();
        await tester.tap(save);
        await tester.pumpAndSettle();
        expect(writes, hasLength(1));
        await tester.ensureVisible(save);
        await tester.pumpAndSettle();
        await tester.tap(save);
        await tester.pumpAndSettle();
        expect(writes, hasLength(2));
        expect(writes.last, writes.first);
        expect(find.text('Room with a balcony'), findsOneWidget);
      },
      () => MockClient((req) async {
        if (req.url.path.endsWith('/markets')) {
          return json([
            {'countryCode': 'TZ', 'name': 'Tanzania', 'currency': 'TZS'},
          ]);
        }
        expect(req.headers['Authorization'], 'Bearer test-token');
        if (req.method == 'PUT') {
          expect(jsonDecode(req.body)['status'], 'DRAFT');
          writes.add(req.url);
          return writes.length == 1 ? json({}, 503) : json(example);
        }
        return json({
          'items': [
            if (writes.length == 2)
              {
                ...example,
                'status': 'DRAFT',
                'clientKey': writes.first.pathSegments.last,
              },
          ],
          'nextCursor': null,
        });
      }),
    );
  });
}
