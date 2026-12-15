import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:jaytrix_connect/main.dart';
import 'package:jaytrix_connect/desktop_layout.dart';
import 'package:jaytrix_connect/food_page.dart';
import 'package:jaytrix_connect/services_page.dart';

void main() {
  testWidgets(
    'desktop welcome shows the next section before scrolling to services',
    (tester) async {
      await tester.runAsync(() async {
        final font = FontLoader('Roboto Home');
        for (final weight in ['Medium', 'Bold', 'Black']) {
          font.addFont(rootBundle.load('assets/fonts/Roboto-$weight.ttf'));
        }
        await font.load();
      });
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      for (final size in [const Size(1672, 941), const Size(1024, 768)]) {
        tester.view.physicalSize = size;
        await tester.pumpWidget(const ConnectApp());
        await tester.pumpAndSettle();
        final heroArt = find.bySemanticsLabel(
          'A professional using a laptop by the Dar es Salaam waterfront',
        );
        expect(tester.getBottomLeft(heroArt).dy, closeTo(size.height - 112, 1));
        for (final label in [
          'Find a pro',
          'Marketplace',
          'Food orders',
          'Inbox',
        ]) {
          final shortcut = find.widgetWithText(TextButton, label).hitTestable();
          expect(shortcut, findsOneWidget);
          expect(
            tester.getBottomLeft(shortcut).dy,
            lessThanOrEqualTo(size.height),
          );
        }
        await tester.tap(find.text('Find a pro'));
        await tester.pumpAndSettle();
        expect(
          find.text('Find a local professional').hitTestable(),
          findsOneWidget,
        );
        await tester.tap(find.byTooltip('Return to homepage top'));
        await tester.pumpAndSettle();
        expect(find.text('Explore services').hitTestable(), findsOneWidget);
        await tester.tap(find.text('Explore services'));
        await tester.pumpAndSettle();
        expect(find.text('Our Services').hitTestable(), findsOneWidget);
        expect(find.byTooltip('Search listings').hitTestable(), findsOneWidget);
        if (size.width == 1024) {
          await tester.tap(find.byTooltip('More navigation'));
          await tester.pumpAndSettle();
          await tester.tap(
            find.widgetWithText(PopupMenuItem<VoidCallback>, 'About'),
          );
          await tester.pumpAndSettle();
          expect(
            find.text('Why choose JAYTRIX Connect?').hitTestable(),
            findsOneWidget,
          );
        }
        await tester.scrollUntilVisible(
          find.text('© JAYTRIX Connect'),
          300,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        expect(
          find.byTooltip('Marketplace categories').hitTestable(),
          findsOneWidget,
        );
        await tester.tap(find.text('My orders').hitTestable());
        await tester.pumpAndSettle();
        expect(find.text('Welcome back'), findsOneWidget);
        await tester.pageBack();
        await tester.pumpAndSettle();
        await tester.tap(find.text('Back to top').hitTestable());
        await tester.pumpAndSettle();
        expect(find.text('Get Started').hitTestable(), findsOneWidget);
        expect(tester.takeException(), isNull);
      }
    },
  );

  testWidgets(
    'a desktop category opens Assets directly with the matching filters',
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
          await tester.tap(find.byTooltip('Marketplace categories'));
          await tester.pumpAndSettle();
          await tester.tap(find.text('Rooms'));
          await tester.pumpAndSettle();
          expect(find.text('Featured Assets'), findsOneWidget);
          expect(find.text('Real Estate'), findsOneWidget);
          expect(filters, {
            'market': 'TZ',
            'category': 'ROOM',
            'area': 'Dar es Salaam',
          });
          await tester.tap(find.text('Clear filters'));
          await tester.pumpAndSettle();
          expect(filters, {'market': 'TZ'});
        },
        () => MockClient((request) async {
          if (request.url.path.endsWith('/markets')) {
            return http.Response(
              '[{"countryCode":"TZ","name":"Tanzania","currency":"TZS"},'
              '{"countryCode":"KE","name":"Kenya","currency":"KES"}]',
              200,
            );
          }
          filters = request.url.queryParameters;
          return http.Response('{"items":[],"nextCursor":null}', 200);
        }),
      );
    },
  );

  testWidgets('welcome search opens Assets directly with the typed query', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(900, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final searches = <Map<String, String>>[];
    await http.runWithClient(
      () async {
        await tester.pumpWidget(const ConnectApp());
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextField), '  studio  ');
        await tester.testTextInput.receiveAction(TextInputAction.search);
        await tester.pumpAndSettle();
        expect(find.text('Featured Assets'), findsOneWidget);
        expect(searches, [
          {'market': 'TZ', 'q': 'studio', 'area': 'Dar es Salaam'},
        ]);
        expect(find.text('studio'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
      () => MockClient((request) async {
        if (request.url.path.endsWith('/markets')) {
          return http.Response(
            '[{"countryCode":"TZ","name":"Tanzania","currency":"TZS"}]',
            200,
          );
        }
        searches.add(request.url.queryParameters);
        return http.Response('{"items":[],"nextCursor":null}', 200);
      }),
    );
  });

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

  testWidgets(
    'public food entry continues through sign-in and back to the dashboard',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await http.runWithClient(
        () async {
          await tester.pumpWidget(const ConnectApp());
          await tester.pumpAndSettle();
          await tester.tap(
            find.widgetWithText(TextButton, 'Food delivery').first,
          );
          await tester.pumpAndSettle();
          await tester.enterText(
            find.widgetWithText(TextFormField, 'Email'),
            'alex@example.test',
          );
          await tester.enterText(
            find.widgetWithText(TextFormField, 'Password'),
            'example123',
          );
          await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
          await tester.pumpAndSettle();
          await tester.tap(find.text('Tanzania'));
          await tester.pumpAndSettle();
          expect(find.byType(FoodPage), findsOneWidget);
          await tester.pageBack();
          await tester.pumpAndSettle();
          await tester.pageBack();
          await tester.pumpAndSettle();
          expect(find.text('Recent activity'), findsOneWidget);
        },
        () => MockClient((request) async {
          final path = request.url.path;
          if (path.endsWith('signInWithPassword')) {
            return http.Response(
              '{"idToken":"test","refreshToken":"refresh"}',
              200,
            );
          }
          if (path.endsWith('/me')) {
            return http.Response(
              '{"displayName":"Alex","memberId":"alex"}',
              200,
            );
          }
          if (path.endsWith('/markets')) {
            return http.Response(
              '[{"countryCode":"TZ","name":"Tanzania","currency":"TZS"}]',
              200,
            );
          }
          return http.Response(
            '{"items":[],"unreadThreads":0,"unreadCount":0}',
            200,
          );
        }),
      );
    },
  );

  testWidgets(
    'a homepage trade is preserved through sign-in, market selection and provider search',
    (tester) async {
      tester.view.physicalSize = const Size(1024, 768);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      Map<String, String>? query;
      await http.runWithClient(
        () async {
          await tester.pumpWidget(const ConnectApp());
          await tester.pumpAndSettle();
          await tester.tap(find.byTooltip('Browse services'));
          await tester.pumpAndSettle();
          await tester.tap(find.text('Local professionals'));
          await tester.pumpAndSettle();
          await tester.tap(
            find.widgetWithText(ActionChip, 'Electrician').hitTestable(),
          );
          await tester.pumpAndSettle();
          await tester.enterText(
            find.widgetWithText(TextFormField, 'Email'),
            'alex@example.test',
          );
          await tester.enterText(
            find.widgetWithText(TextFormField, 'Password'),
            'example123',
          );
          await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
          await tester.pumpAndSettle();
          await tester.tap(find.text('Tanzania'));
          await tester.pumpAndSettle();
          expect(
            tester
                .state<FormFieldState<String>>(
                  find.byType(DropdownButtonFormField<String>),
                )
                .value,
            'ELECTRICIAN',
          );
          await tester.enterText(
            find.widgetWithText(TextFormField, 'Service area'),
            'Mikocheni',
          );
          await tester.ensureVisible(find.text('Find providers'));
          await tester.pumpAndSettle();
          await tester.tap(find.text('Find providers'));
          await tester.pumpAndSettle();
          expect(query, {
            'market': 'TZ',
            'area': 'Mikocheni',
            'category': 'ELECTRICIAN',
          });
        },
        () => MockClient((request) async {
          final path = request.url.path;
          if (path.endsWith('signInWithPassword')) {
            return http.Response(
              '{"idToken":"test","refreshToken":"refresh"}',
              200,
            );
          }
          if (path.endsWith('/me')) {
            return http.Response(
              '{"displayName":"Alex","memberId":"alex"}',
              200,
            );
          }
          if (path.endsWith('/markets')) {
            return http.Response(
              '[{"countryCode":"TZ","name":"Tanzania","currency":"TZS"}]',
              200,
            );
          }
          if (path.endsWith('/services/providers')) {
            query = request.url.queryParameters;
          }
          return http.Response(
            '{"items":[],"nextCursor":null,"unreadThreads":0,"unreadCount":0}',
            200,
          );
        }),
      );
    },
  );

  testWidgets(
    'password recovery validates the email, retries a failure and returns to sign in',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      var requests = 0;
      await http.runWithClient(
        () async {
          await tester.pumpWidget(const ConnectApp());
          await tester.pumpAndSettle();
          await tester.tap(find.text('Sign in'));
          await tester.pumpAndSettle();
          final email = find.widgetWithText(TextFormField, 'Email');
          await tester.enterText(email, 'mistyped');
          await tester.tap(find.text('Forgot password?'));
          await tester.pumpAndSettle();
          final address = find.widgetWithText(TextFormField, 'Account email');
          expect(
            tester.widget<TextFormField>(address).initialValue,
            'mistyped',
          );
          await tester.tap(find.text('Send reset link'));
          await tester.pumpAndSettle();
          expect(find.text('Enter a valid email address.'), findsOneWidget);
          expect(requests, 0);
          await tester.enterText(address, 'alex@example.test');
          await tester.tap(find.text('Send reset link'));
          await tester.pumpAndSettle();
          expect(
            find.text('Too many requests. Please try again later.'),
            findsOneWidget,
          );
          await tester.tap(find.text('Send reset link'));
          await tester.pumpAndSettle();
          final confirmation = find.text('Check your inbox');
          expect(confirmation, findsOneWidget);
          expect(
            find.textContaining('alex@example.test, follow the link'),
            findsOneWidget,
          );
          await tester.tap(find.text('Change email'));
          await tester.pumpAndSettle();
          expect(
            tester.widget<TextFormField>(address).initialValue,
            'alex@example.test',
          );
          expect(requests, 2);
          await tester.enterText(address, 'alex.corrected@example.test');
          await tester.tap(find.text('Send reset link'));
          await tester.pumpAndSettle();
          expect(confirmation, findsOneWidget);
          await tester.tap(find.text('Back to sign in'));
          await tester.pumpAndSettle();
          expect(find.byType(AlertDialog), findsNothing);
          expect(
            tester.widget<TextFormField>(email).controller!.text,
            'alex.corrected@example.test',
          );
          expect(requests, 3);
          expect(tester.takeException(), isNull);
        },
        () => MockClient((request) async {
          expect(request.method, 'POST');
          expect(request.url.path, endsWith('/v1/accounts:sendOobCode'));
          expect(jsonDecode(request.body), {
            'requestType': 'PASSWORD_RESET',
            'email': requests < 2
                ? 'alex@example.test'
                : 'alex.corrected@example.test',
          });
          return switch (++requests) {
            1 => http.Response(
              '{"error":{"message":"TOO_MANY_ATTEMPTS_TRY_LATER"}}',
              400,
            ),
            2 => http.Response('{"error":{"message":"EMAIL_NOT_FOUND"}}', 400),
            _ => http.Response('{"email":"alex@example.test"}', 200),
          };
        }),
      );
    },
  );

  testWidgets(
    'desktop account tabs preserve email and clear the password when changing mode',
    (tester) async {
      tester.view.physicalSize = const Size(1100, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(const ConnectApp());
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sign in'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Email'),
        'member@example.test',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Password'),
        'example123',
      );
      await tester.tap(find.text('Sign up'));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(TextFormField, 'Full name'), findsOneWidget);
      expect(find.text('member@example.test'), findsOneWidget);
      expect(
        tester
            .widget<TextFormField>(
              find.widgetWithText(TextFormField, 'Password'),
            )
            .controller!
            .text,
        isEmpty,
      );
      await tester.tap(find.text('Sign in'));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(TextFormField, 'Full name'), findsNothing);
      expect(find.text('Welcome back'), findsOneWidget);
    },
  );

  testWidgets(
    'the homepage service cards and guided tour open from the landing page',
    (tester) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(const ConnectApp());
      await tester.pumpAndSettle();
      await tester.tap(find.text('Take a Tour'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();
      expect(find.textContaining('review your basket'), findsOneWidget);
      await tester.tap(find.byTooltip('Close tour'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('IT Support'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('IT Support'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Find a technician'));
      await tester.pumpAndSettle();
      expect(find.text('Welcome back'), findsOneWidget);
    },
  );

  testWidgets(
    'each tour stop opens its destination and dismissal stays on the homepage',
    (tester) async {
      tester.view.physicalSize = const Size(1024, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final opened = <String>[];
      await tester.pumpWidget(
        MaterialApp(
          home: DesktopWelcome(
            onBrowse: (category, query) {
              expect(category, isNull);
              expect(query, isEmpty);
              opened.add('listings');
            },
            onFood: () => opened.add('restaurants'),
            onServices: (category) {
              expect(category, isEmpty);
              opened.add('providers');
            },
            onAccount: (_) {},
            onOrders: () {},
            onMessages: () {},
          ),
        ),
      );
      final actions = ['Browse listings', 'Find restaurants', 'Find providers'];
      for (var step = 0; step < actions.length; step++) {
        await tester.tap(find.text('Take a Tour'));
        await tester.pumpAndSettle();
        for (var advance = 0; advance < step; advance++) {
          await tester.tap(find.text('Next'));
          await tester.pumpAndSettle();
        }
        expect(find.text('Step ${step + 1} of 3'), findsOneWidget);
        if (step == 2) {
          await tester.tap(find.text('Back'));
          await tester.pumpAndSettle();
          expect(find.text('Step 2 of 3'), findsOneWidget);
          await tester.tap(find.text('Next'));
          await tester.pumpAndSettle();
          expect(find.text('Done').hitTestable(), findsOneWidget);
        }
        await tester.tap(find.text(actions[step]).hitTestable());
        await tester.pumpAndSettle();
        expect(find.byType(Dialog), findsNothing);
      }
      await tester.tap(find.text('Take a Tour'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Close tour'));
      await tester.pumpAndSettle();
      expect(opened, ['listings', 'restaurants', 'providers']);
      expect(find.text('Take a Tour').hitTestable(), findsOneWidget);
    },
  );

  testWidgets(
    'header menus open a service and connect a visitor to the marketplace',
    (tester) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await http.runWithClient(() async {
        await tester.pumpWidget(const ConnectApp());
        await tester.pumpAndSettle();
        await tester.tap(find.byTooltip('Browse services'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Web Development').last);
        await tester.pumpAndSettle();
        expect(find.text('Find a technician'), findsOneWidget);
        await tester.tap(find.text('Close'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Contact').first);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Browse listings'));
        await tester.pumpAndSettle();
        expect(find.text('Featured Assets'), findsOneWidget);
        expect(tester.takeException(), isNull);
      }, () => MockClient((request) async => http.Response('[]', 200)));
    },
  );

  testWidgets('desktop Home opens a marketplace destination and an activity', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1672, 941);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    bool hasListing = true;
    Future<void> openPreview(String text) async {
      final target = find.text(text);
      await tester.ensureVisible(target);
      await tester.pumpAndSettle();
      await tester.tap(target);
      await tester.pumpAndSettle();
    }

    Future<void> back() async {
      await tester.pageBack();
      await tester.pumpAndSettle();
    }

    await http.runWithClient(
      () async {
        await tester.pumpWidget(
          const MaterialApp(
            home: HomePage(name: 'Alex', token: 'test'),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          tester.getCenter(find.widgetWithText(ListTile, 'Dashboard')).dx,
          lessThan(tester.getCenter(find.text('Find restaurants')).dx),
        );
        for (final title in [
          'Dashboard',
          'Assets',
          'Food Delivery',
          'Services',
          'Messages',
          'Notifications',
          'Profile',
          'Settings',
          'Help & Support',
          'Logout',
        ]) {
          expect(find.widgetWithText(ListTile, title), findsOneWidget);
        }
        expect(find.widgetWithText(ListTile, 'Service requests'), findsNothing);
        await openPreview('Settings');
        expect(find.text('Change Password'), findsOneWidget);
        expect(tester.takeException(), isNull);
        await back();
        await openPreview('Help & Support');
        expect(find.text('Contact Information'), findsOneWidget);
        expect(tester.takeException(), isNull);
        await openPreview('How do I place an order?');
        await openPreview('Food');
        expect(find.text('Choose a market'), findsOneWidget);
        await back();
        expect(find.text('Contact Information'), findsOneWidget);
        await back();
        expect(find.text('Recent activity'), findsOneWidget);
        expect(find.text('Is this apartment available?'), findsOneWidget);
        expect(find.text('3'), findsOneWidget);
        await openPreview('Is this apartment available?');
        expect(find.text('With Sam'), findsOneWidget);
        await back();
        await openPreview('Lake Café');
        expect(find.text('Order #18'), findsOneWidget);
        await back();
        await openPreview('Garden apartment');
        expect(find.text('Edit listing'), findsOneWidget);
        expect(
          tester
              .widget<TextFormField>(
                find.widgetWithText(TextFormField, 'Title'),
              )
              .controller!
              .text,
          'Garden apartment',
        );
        hasListing = false;
        await back();
        await openPreview('Create listing');
        expect(find.text('New listing'), findsOneWidget);
        await back();
        await tester.ensureVisible(find.text('Find restaurants'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Find restaurants'));
        await tester.pumpAndSettle();
        expect(find.text('Choose a market'), findsOneWidget);
        await tester.pageBack();
        await tester.pumpAndSettle();
        expect(find.widgetWithText(ListTile, 'My listings'), findsNothing);
        await tester.tap(find.widgetWithText(ListTile, 'Profile'));
        await tester.pumpAndSettle();
        await openPreview('My listings');
        expect(find.text('New listing'), findsOneWidget);
        final listingsLink = find.widgetWithText(ListTile, 'Assets');
        expect(tester.widget<ListTile>(listingsLink).selected, isTrue);
        await openPreview('New listing');
        expect(tester.widget<ListTile>(listingsLink).selected, isTrue);
        tester.view.physicalSize = const Size(390, 844);
        await tester.pumpAndSettle();
        expect(find.text('New listing'), findsOneWidget);
        await tester.tap(find.byTooltip('Open menu'));
        await tester.pumpAndSettle();
        expect(tester.widget<ListTile>(listingsLink).selected, isTrue);
        await tester.tap(find.widgetWithText(ListTile, 'Services'));
        await tester.pumpAndSettle();
        expect(find.text('Choose a market'), findsOneWidget);
        tester.view.physicalSize = const Size(1280, 800);
        await tester.pumpAndSettle();
        expect(
          tester
              .widget<ListTile>(find.widgetWithText(ListTile, 'Services'))
              .selected,
          isTrue,
        );
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expect(
          tester
              .widget<ListTile>(find.widgetWithText(ListTile, 'Dashboard'))
              .selected,
          isTrue,
        );
      },
      () => MockClient((request) async {
        final path = request.url.path;
        if (path.endsWith('/markets')) {
          return http.Response(
            '[{"countryCode":"TZ","name":"Tanzania","currency":"TZS"}]',
            200,
          );
        }
        if (path.endsWith('/me/assets')) {
          if (!hasListing) return http.Response('{"items":[]}', 200);
          return http.Response(
            jsonEncode({
              'items': [
                {
                  'id': 7,
                  'title': 'Garden apartment',
                  'description': 'A garden flat.',
                  'area': 'Mikocheni',
                  'marketCode': 'TZ',
                  'category': 'HOME',
                  'terms': 'SALE',
                  'price': '350000',
                  'currency': 'TZS',
                  'status': 'DRAFT',
                  'clientKey': 'draft-one',
                  'owner': {'displayName': 'Alex', 'memberId': 'alex'},
                },
              ],
            }),
            200,
          );
        }
        if (path.endsWith('/me/food/orders')) {
          return http.Response.bytes(
            utf8.encode(
              '{"items":[{"id":18,"restaurantName":"Lake Café","status":"PREPARING"}]}',
            ),
            200,
          );
        }
        if (path.endsWith('/orders/18/tracking')) {
          return http.Response('{"status":"PREPARING","history":[]}', 200);
        }
        if (path.endsWith('/assets/conversations/42')) {
          return http.Response(
            '{"listingId":7,"listingTitle":"Apartment listing","member":{"displayName":"Sam"},"items":[]}',
            200,
          );
        }
        if (path.endsWith('/me/messages')) {
          expect(request.headers['Authorization'], 'Bearer test');
          expect(request.url.queryParameters['kind'], 'MARKETPLACE');
          return http.Response(
            jsonEncode({
              'unreadThreads': 3,
              'items': [
                {
                  'kind': 'ASSET',
                  'listingId': 7,
                  'listingTitle': 'Apartment listing',
                  'conversationId': 42,
                  'unreadCount': 2,
                  'member': {'displayName': 'Sam'},
                  'latestMessage': {'text': 'Is this apartment available?'},
                },
              ],
            }),
            200,
          );
        }
        return http.Response(
          '{"items":[],"unreadThreads":0,"unreadCount":0}',
          200,
        );
      }),
    );
  });

  testWidgets(
    'Help & Support lays out and scrolls at desktop, tablet and phone widths',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);

      for (final size in [
        const Size(1672, 941),
        const Size(800, 900),
        const Size(390, 844),
      ]) {
        tester.view.physicalSize = size;
        await tester.pumpWidget(
          const MaterialApp(
            home: HomePage(
              name: 'Alex',
              token: 'test',
              initialArea: HomeArea.help,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Help & Support').first, findsOneWidget);
        final contactInfo = find.text('Contact Information');
        await tester.ensureVisible(contactInfo);
        await tester.pumpAndSettle();
        expect(contactInfo, findsOneWidget);
        expect(tester.takeException(), isNull);
      }
    },
  );

  testWidgets(
    'desktop delivery search retains loaded pages and basket quantities across resize',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1440, 900);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final visits = <Uri>[];
      const dish = {
        'id': 4,
        'name': 'Pilau',
        'section': 'Lunch',
        'price': '5000',
        'totalWithDelivery': '6000',
      };
      await http.runWithClient(
        () async {
          await tester.pumpWidget(
            const MaterialApp(
              home: FoodPage(
                market: (code: 'TZ', name: 'Tanzania', currency: 'TZS'),
                token: 'buyer',
              ),
            ),
          );
          final orderButton = find.text('Order Now').first;
          await tester.ensureVisible(orderButton);
          await tester.tap(orderButton);
          await tester.pumpAndSettle();
          await tester.enterText(find.byType(TextField), 'Cancelled area');
          await tester.tap(find.text('Cancel'));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          await tester.tap(orderButton);
          await tester.pumpAndSettle();
          await tester.enterText(find.byType(TextField), 'Dismissed area');
          await tester.binding.handlePopRoute();
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          await tester.tap(orderButton);
          await tester.pumpAndSettle();
          await tester.enterText(find.byType(TextField), 'Central');
          await tester.tap(
            find.widgetWithText(FilledButton, 'Find restaurants'),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          await tester.tap(find.text('More restaurants'));
          await tester.pumpAndSettle();
          expect(visits.last.queryParameters, {
            'market': 'TZ',
            'area': 'Central',
            'before': '9',
          });
          expect(
            tester.getCenter(find.text('Kitchen 1')).dy,
            tester.getCenter(find.text('Kitchen 2')).dy,
          );
          tester.view.physicalSize = const Size(390, 800);
          await tester.pumpAndSettle();
          expect(visits.length, 2);
          tester.view.physicalSize = const Size(1440, 900);
          await tester.pumpAndSettle();
          await tester.tap(find.text('Kitchen 2'));
          await tester.pumpAndSettle();
          await tester.tap(find.byTooltip('Add one Pilau'));
          await tester.pumpAndSettle();
          expect(
            tester.getCenter(find.text('Review basket (1)')).dx,
            lessThan(tester.getCenter(find.byTooltip('Add one Pilau')).dx),
          );
          tester.view.physicalSize = const Size(390, 800);
          await tester.pumpAndSettle();
          expect(find.text('Review basket (1)'), findsOneWidget);
          expect(visits.length, 3);
          expect(tester.takeException(), isNull);
        },
        () => MockClient((req) async {
          visits.add(req.url);
          final menu = req.url.path.endsWith('/menu');
          final id = req.url.queryParameters.containsKey('before') ? 2 : 1;
          return http.Response(
            jsonEncode(
              menu
                  ? {
                      'restaurant': {'currency': 'TZS'},
                      'items': [dish],
                    }
                  : {
                      'items': [
                        {
                          'id': id,
                          'name': 'Kitchen $id',
                          'currency': 'TZS',
                          'matchingDish': dish,
                        },
                      ],
                      'nextCursor': id == 1 ? 9 : null,
                    },
            ),
            200,
          );
        }),
      );
    },
  );

  testWidgets('desktop service categories and compact filters share a search', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1280, 800);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final queries = <Map<String, String>>[];
    await http.runWithClient(
      () async {
        await tester.pumpWidget(
          const MaterialApp(
            home: ServicesPage(
              market: (code: 'TZ', name: 'Tanzania', currency: 'TZS'),
              token: 'customer',
            ),
          ),
        );
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Service area'),
          'Central',
        );
        await tester.tap(find.widgetWithText(ChoiceChip, 'Electrician'));
        await tester.tap(find.text('Find providers'));
        await tester.pumpAndSettle();
        expect(queries.single, {
          'market': 'TZ',
          'area': 'Central',
          'category': 'ELECTRICIAN',
        });
        expect(
          find.text('No providers found for this area and category.'),
          findsOneWidget,
        );
        tester.view.physicalSize = const Size(390, 800);
        await tester.pumpAndSettle();
        expect(
          tester
              .widget<DropdownButton<String>>(
                find.byType(DropdownButton<String>),
              )
              .value,
          'ELECTRICIAN',
        );
        expect(find.text('Central'), findsOneWidget);
        expect(queries.length, 1);
        final broaden = find.text('Search all categories');
        await tester.ensureVisible(broaden);
        await tester.tap(broaden);
        await tester.pumpAndSettle();
        expect(queries.last, {'market': 'TZ', 'area': 'Central'});
        expect(find.text('Search all categories'), findsNothing);
        expect(
          tester
              .widget<DropdownButton<String>>(
                find.byType(DropdownButton<String>),
              )
              .value,
          '',
        );
      },
      () => MockClient((req) async {
        queries.add(req.url.queryParameters);
        return http.Response('{"items":[]}', 200);
      }),
    );
  });
}
