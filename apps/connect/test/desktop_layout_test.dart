import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:jaytrix_connect/main.dart';

void main() {
  testWidgets(
    'a desktop category opens the selected market with the matching filter',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      Map<String, String>? filters;
      await http.runWithClient(
        () async {
          await tester.pumpWidget(const ConnectApp());
          await tester.pumpAndSettle();
          expect(
            tester.getCenter(find.text('Homes')).dy,
            tester.getCenter(find.text('Cars')).dy,
          );
          await tester.tap(find.text('Rooms'));
          await tester.pumpAndSettle();
          await tester.tap(find.text('Tanzania'));
          await tester.pumpAndSettle();
          expect(filters, {'market': 'TZ', 'category': 'ROOM'});
          expect(
            tester
                .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'Rooms'))
                .selected,
            isTrue,
          );
          expect(
            tester.getCenter(find.text('Filters')).dx,
            lessThan(tester.getCenter(find.text('Listings')).dx),
          );
        },
        () => MockClient((request) async {
          if (request.url.path.endsWith('/markets')) {
            return http.Response(
              '[{"countryCode":"TZ","name":"Tanzania","currency":"TZS"}]',
              200,
            );
          }
          filters = request.url.queryParameters;
          return http.Response('{"items":[],"nextCursor":null}', 200);
        }),
      );
    },
  );

  testWidgets(
    'welcome adapts to a phone and sign-in keeps input when resized',
    (tester) async {
      tester.view.physicalSize = const Size(390, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(const ConnectApp());
      await tester.pumpAndSettle();
      expect(find.text('Browse by category'), findsNothing);
      await tester.tap(find.text('Sign in'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Email'),
        'alex@example.test',
      );
      tester.view.physicalSize = const Size(1280, 800);
      await tester.pumpAndSettle();
      expect(find.text('alex@example.test'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('desktop Home opens a marketplace destination and an activity', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await http.runWithClient(
      () async {
        await tester.pumpWidget(
          const MaterialApp(
            home: HomePage(name: 'Alex', token: 'test'),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          tester.getCenter(find.text('My activity')).dx,
          lessThan(tester.getCenter(find.text('Food')).dx),
        );
        await tester.tap(find.text('Food'));
        await tester.pumpAndSettle();
        expect(find.text('Choose a market'), findsOneWidget);
        await tester.pageBack();
        await tester.pumpAndSettle();
        await tester.tap(find.text('My listings'));
        await tester.pumpAndSettle();
        expect(find.text('New listing'), findsOneWidget);
      },
      () => MockClient(
        (request) async => http.Response(
          request.url.path.endsWith('/markets')
              ? '[]'
              : '{"items":[],"unreadThreads":0,"unreadCount":0}',
          200,
        ),
      ),
    );
  });
}
