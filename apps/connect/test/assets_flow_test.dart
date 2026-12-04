import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:jaytrix_connect/assets_page.dart';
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
          expect(find.text('TZS 350,000'), findsOneWidget);
          expect(find.text('A furnished room.'), findsOneWidget);
          expect(find.text('Message owner'), findsNothing);
        },
        () => MockClient((req) async {
          if (req.url.path.endsWith('/assets/1')) return json(example);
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
          },
          () => MockClient((req) async {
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
