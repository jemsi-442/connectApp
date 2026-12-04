import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:jaytrix_connect/account_api.dart';
import 'package:jaytrix_connect/assets_api.dart' show newClientKey;
import 'package:jaytrix_connect/main.dart';

class _LiveBinding extends LiveTestWidgetsFlutterBinding {
  @override
  bool get overrideHttpClient => false;
}

void main() {
  _LiveBinding();
  testWidgets(
    'a customer finds a provider and submits a request the provider can read',
    (tester) async {
      final run = newClientKey();
      Future<String> member(String name) async {
        final token = await authenticate(
          '$name-$run@example.test',
          'Test-$run!',
          name: name,
        );
        await openProfile(token, name: name);
        return token;
      }

      final owner = await member('provider');
      final customer = await member('customer');
      final area = 'District $run';
      final headers = {
        'Authorization': 'Bearer $owner',
        'Content-Type': 'application/json',
      };
      Future<void> tap(String label) async {
        final target = find.text(label);
        final deadline = DateTime.now().add(const Duration(seconds: 15));
        while (target.evaluate().isEmpty && DateTime.now().isBefore(deadline)) {
          await tester.pump(const Duration(milliseconds: 100));
        }
        expect(target, findsOneWidget);
        await tester.ensureVisible(target);
        await tester.pumpAndSettle();
        await tester.tap(target);
        await tester.pumpAndSettle();
      }

      Future<void> openProvider(String token) async {
        await tester.pumpWidget(
          MaterialApp(
            key: UniqueKey(),
            home: HomePage(name: 'Customer', token: token),
          ),
        );
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(
          find.text('Services').hitTestable(),
          160,
        );
        await tester.pumpAndSettle();
        await tap('Services');
        await tap('Tanzania');
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Service area'),
          area,
        );
        await tap('Find providers');
        await tap('City Repairs');
      }

      await tester.pumpWidget(
        MaterialApp(
          home: HomePage(name: 'Provider', token: owner),
        ),
      );
      await tester.scrollUntilVisible(
        find.text('My provider profile').hitTestable(),
        160,
      );
      await tap('My provider profile');
      await tap('Category');
      await tap('Plumber');
      Future<void> enter(String label, String value) async {
        final field = find.widgetWithText(TextFormField, label);
        await tester.ensureVisible(field);
        await tester.enterText(field, value);
        await tester.pumpAndSettle();
      }

      await enter('Business name', 'City Repairs');
      await enter('Description', 'Tap and pipe repairs');
      await enter('Area name', area);
      await enter('Service name', 'Tap repair');
      await enter('Starting price', '4500');
      await tap('Save profile');
      final profile = await http.get(
        Uri.parse('$apiOrigin/api/v1/me/services/provider'),
        headers: headers,
      );
      expect(profile.statusCode, 200);
      await openProvider(customer);
      await tap('Tap repair');
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Job title'),
        'Leaking tap',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Job description'),
        'Please replace the seal.',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Preferred time (optional)'),
        'Saturday morning',
      );
      await tap('Send request');
      expect(find.text('Request received'), findsOneWidget);
      final result = await http.get(
        Uri.parse('$apiOrigin/api/v1/me/services/incoming-requests'),
        headers: headers,
      );
      expect(result.statusCode, 200);
      final incoming = jsonDecode(result.body)['items'].single;
      expect(find.text("Request #${incoming['id']}"), findsOneWidget);
      expect(incoming['title'], 'Leaking tap');
      expect(incoming['preferredTime'], 'Saturday morning');
      expect(incoming['status'], 'RECEIVED');

      Future<void> openRequests(
        String token, {
        required bool provider,
        String title = 'Leaking tap',
      }) async {
        await tester.pumpWidget(
          MaterialApp(
            key: UniqueKey(),
            home: HomePage(
              name: provider ? 'Provider' : 'Customer',
              token: token,
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(
          find.text('Service requests').hitTestable(),
          160,
        );
        await tester.pumpAndSettle();
        await tap('Service requests');
        if (provider) await tap('Incoming');
        await tap(title);
      }

      await openRequests(customer, provider: false);
      await tap('Messages');
      expect(find.text('No messages yet.'), findsOneWidget);
      await tester.enterText(
        find.widgetWithText(TextField, 'Message'),
        'Which tap needs clearing?',
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Send message'));
      await tester.pumpAndSettle();
      expect(find.text('Which tap needs clearing?'), findsOneWidget);
      await openRequests(owner, provider: true);
      expect(find.text('Preferred time · Saturday morning'), findsOneWidget);
      await tap('Messages');
      expect(find.text('Which tap needs clearing?'), findsOneWidget);
      await tester.enterText(
        find.widgetWithText(TextField, 'Message'),
        'Please clear the work area.',
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Send message'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextField, 'Message'),
        'The kitchen tap.',
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Send message'));
      await tester.pumpAndSettle();
      expect(find.text('The kitchen tap.'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tap('Propose a visit');
      expect(find.text('Africa/Dar_es_Salaam'), findsOneWidget);
      await tester.enterText(
        find.widgetWithText(TextField, 'Visit note (optional)'),
        'Please clear the sink.',
      );
      await tap('Send proposal');
      expect(find.text('Awaiting customer'), findsOneWidget);
      expect(find.text('Confirm visit'), findsNothing);
      await tester.pumpWidget(
        MaterialApp(
          key: UniqueKey(),
          home: HomePage(name: 'Customer', token: customer),
        ),
      );
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Service inbox').hitTestable(),
        160,
      );
      await tap('Service inbox');
      await tap('Unread');
      await tap('2 unread');
      final firstReply = find.widgetWithText(
        Card,
        'Please clear the work area.',
      );
      expect(
        find.descendant(
          of: firstReply,
          matching: find.text('First unread message'),
        ),
        findsOneWidget,
      );
      await tester.tap(
        find.descendant(
          of: firstReply,
          matching: find.text('Mark read through here'),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: firstReply,
          matching: find.text('Read through here'),
        ),
        findsOneWidget,
      );
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tap('1 unread');
      expect(
        find.descendant(
          of: find.widgetWithText(Card, 'The kitchen tap.'),
          matching: find.text('First unread message'),
        ),
        findsOneWidget,
      );
      await tap('View request');
      expect(find.textContaining('Please clear the sink.'), findsOneWidget);
      await tap('Confirm visit');
      expect(find.text('Visit confirmed'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('First unread message'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('1 unread'), findsOneWidget);
      await tap('The kitchen tap.');
      expect(find.text('The kitchen tap.'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('No unread service messages.'), findsOneWidget);
      await tap('All conversations');
      expect(find.text('The kitchen tap.'), findsOneWidget);
      expect(find.text('1 unread'), findsNothing);
      await tester.tap(find.byTooltip('Archive conversation'));
      await tester.pumpAndSettle();
      expect(find.text('The kitchen tap.'), findsNothing);
      await tap('Archived');
      expect(find.text('The kitchen tap.'), findsOneWidget);
      await tester.enterText(
        find.widgetWithText(TextField, 'Search conversations'),
        'needs clearing',
      );
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();
      await tap('The kitchen tap.');
      expect(find.text('Matching messages'), findsOneWidget);
      expect(find.text('Which tap needs clearing?'), findsOneWidget);
      expect(find.text('The kitchen tap.'), findsNothing);
      await tap('View in conversation');
      expect(find.text('Selected message'), findsOneWidget);
      expect(find.text('Which tap needs clearing?'), findsOneWidget);
      expect(find.text('The kitchen tap.'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('Matching messages'), findsOneWidget);
      await tap('Open full conversation');
      expect(find.text('The kitchen tap.'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Clear search'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Restore conversation'));
      await tester.pumpAndSettle();
      expect(find.text('No archived service conversations.'), findsOneWidget);
      await tap('All conversations');
      expect(find.text('The kitchen tap.'), findsOneWidget);
      await tester.pumpWidget(
        MaterialApp(
          key: UniqueKey(),
          home: HomePage(name: 'Provider', token: owner),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Notifications'));
      await tester.pumpAndSettle();
      final deadline = DateTime.now().add(const Duration(seconds: 20));
      while (find.text('Visit confirmed').evaluate().isEmpty &&
          DateTime.now().isBefore(deadline)) {
        await tester.pump(const Duration(milliseconds: 300));
        await tester.tap(find.byTooltip('Refresh notifications'));
        await tester.pumpAndSettle();
      }
      await tap('Visit confirmed');
      expect(find.text('Leaking tap'), findsOneWidget);
      expect(find.text('Visit confirmed'), findsOneWidget);
      expect(find.text('Suggest another time'), findsNothing);

      expect(find.text('Complete visit'), findsNothing);
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tap('Mark all as read');
      expect(find.text('Unread (0)'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<Badge>(
              find.descendant(
                of: find.byTooltip('Notifications'),
                matching: find.byType(Badge),
              ),
            )
            .isLabelVisible,
        isFalse,
      );
      // Use a second near-term appointment so the UI can exercise completion on a real server clock.
      final catalog = jsonDecode(profile.body);
      final jobTitle = 'Replace washer';
      final buyerHeaders = {
        'Authorization': 'Bearer $customer',
        'Content-Type': 'application/json',
      };
      final created = await http.put(
        Uri.parse('$apiOrigin/api/v1/me/services/requests/${newClientKey()}'),
        headers: buyerHeaders,
        body: jsonEncode({
          'providerId': catalog['id'],
          'serviceKey': catalog['services'].single['key'],
          'market': 'TZ',
          'area': area,
          'currency': 'TZS',
          'expectedStartingPrice': '4500',
          'title': jobTitle,
          'description': 'Repair the sink.',
        }),
      );
      expect(created.statusCode, 200);
      final id = jsonDecode(created.body)['id'];
      final visit =
          '$apiOrigin/api/v1/me/services/conversations/$id/visit-proposals/1';
      final start = DateTime.fromMillisecondsSinceEpoch(
        DateTime.now().millisecondsSinceEpoch + 8000,
        isUtc: true,
      );
      final proposed = await http.put(
        Uri.parse(visit),
        headers: headers,
        body: jsonEncode({
          'startsAt': start.toIso8601String(),
          'timeZone': 'Africa/Dar_es_Salaam',
        }),
      );
      expect(proposed.statusCode, 200);
      final approved = await http.put(
        Uri.parse('$visit/confirmation'),
        headers: buyerHeaders,
        body: '{}',
      );
      expect(approved.statusCode, 200);
      await openRequests(owner, provider: true, title: jobTitle);
      await tap('Complete visit');
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Work summary'),
        'Replaced the washer and checked for leaks.',
      );
      await tap('Save completion');
      expect(find.text('Completed'), findsOneWidget);
      expect(find.text('Review service'), findsNothing);
      await openRequests(customer, provider: false, title: jobTitle);
      expect(
        find.text('Replaced the washer and checked for leaks.'),
        findsOneWidget,
      );
      await tap('Review service');
      await tester.tap(find.byTooltip('4 stars'));
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Comment (optional)'),
        'The tap works well.',
      );
      await tap('Publish review');
      expect(find.text('Customer rating · 4/5'), findsOneWidget);
      expect(find.text('Review service'), findsNothing);
      await openRequests(owner, provider: true, title: jobTitle);
      expect(find.text('The tap works well.'), findsOneWidget);
      final published = await http.get(
        Uri.parse(
          "$apiOrigin/api/v1/services/providers/${catalog['id']}/reviews",
        ).replace(queryParameters: {'market': 'TZ', 'area': area}),
      );
      expect(published.statusCode, 200);
      final review = jsonDecode(published.body)['items'].single;
      expect(review['rating'], 4);
      expect(review['comment'], 'The tap works well.');
      expect(review.containsKey('workSummary'), false);
      await openProvider(await member('reader'));
      await tap('Customer reviews');
      expect(find.text('The tap works well.'), findsOneWidget);
      expect(find.text('customer'), findsOneWidget);
      expect(
        find.text('Replaced the washer and checked for leaks.'),
        findsNothing,
      );
    },
  );
}
