import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:jaytrix_connect/account_api.dart';
import 'package:jaytrix_connect/assets_api.dart';
import 'package:jaytrix_connect/main.dart';

class _LiveApiBinding extends LiveTestWidgetsFlutterBinding {
  @override
  bool get overrideHttpClient => false;
}

void main() {
  _LiveApiBinding();
  testWidgets('a buyer contacts a listing owner and returns to their reply', (
    tester,
  ) async {
    final run = newClientKey();
    Future<HomePage> member(String name) async {
      final token = await authenticate(
        '$name-$run@example.test',
        'Test-$run!',
        name: name,
      );
      final profile = await openProfile(token, name: name);
      return HomePage(name: name, token: token, memberId: profile.memberId);
    }

    final buyer = await member('Buyer');
    final seller = await member('Seller');
    final title = 'Balcony room $run';
    await saveListing(seller.token, run, {
      'market': 'TZ',
      'title': title,
      'description': 'A furnished room.',
      'status': 'PUBLISHED',
      'category': 'ROOM',
      'terms': 'MONTHLY_RENT',
      'area': 'Mikocheni',
      'price': '350000',
    });
    addTearDown(() => deleteListing(seller.token, run));
    Future<void> home(HomePage page) async {
      await tester.pumpWidget(MaterialApp(key: UniqueKey(), home: page));
      await tester.pumpAndSettle();
    }

    Future<void> wait(Finder finder) async {
      final end = DateTime.now().add(const Duration(seconds: 20));
      while (finder.evaluate().isEmpty && DateTime.now().isBefore(end)) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(finder, findsOneWidget);
    }

    Future<void> tap(Finder finder) async {
      await wait(finder);
      await tester.ensureVisible(finder);
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    Future<void> openListing() async {
      await tap(find.text('Browse assets'));
      await tap(find.text('Tanzania'));
      await tap(find.text(title));
      await wait(find.text('Listed by'));
    }

    const inquiry = 'When can I view the room?';
    const reply = 'Saturday morning works.';
    await home(buyer);
    await openListing();
    await tap(find.text('Message owner'));
    final field = find.widgetWithText(TextField, 'Message');
    await wait(field);
    await tester.enterText(field, inquiry);
    await tester.pump();
    await tap(find.text('Send message'));
    await wait(find.text('Messages'));
    await wait(find.text(inquiry));
    await home(seller);
    await openListing();
    expect(find.text('Message owner'), findsNothing);
    await home(seller);
    await tap(find.byTooltip('Notifications'));
    final alert = find.text('New listing message');
    final deadline = DateTime.now().add(const Duration(seconds: 20));
    while (alert.evaluate().isEmpty && DateTime.now().isBefore(deadline)) {
      await tester.pump(const Duration(milliseconds: 300));
      await tap(find.byTooltip('Refresh notifications'));
    }
    await tap(alert);
    await wait(find.text('Selected message'));
    expect(find.text(inquiry), findsOneWidget);
    expect(find.text(title), findsOneWidget);
    expect(find.textContaining('Buyer ·'), findsOneWidget);
    await tap(find.text('Reply'));
    await wait(find.text(inquiry));
    await tester.enterText(field, reply);
    await tester.pump();
    await tap(find.byTooltip('Send message'));
    await wait(find.text(reply));
    await home(buyer);
    await openListing();
    await tap(find.text('Message owner'));
    await wait(find.text(reply));
    expect(find.text(inquiry), findsOneWidget);
    expect(find.textContaining('Seller ·'), findsOneWidget);
    const followup = 'Please use the garden entrance.';
    await tester.enterText(field, 'I can come at ten.');
    final headers = {
      'Authorization': 'Bearer ${seller.token}',
      'Content-Type': 'application/json',
    };
    final inbox = await http.get(
      Uri.parse('$apiOrigin/api/v1/me/messages?kind=ASSET'),
      headers: headers,
    );
    expect(inbox.statusCode, 200);
    final threadId =
        (jsonDecode(inbox.body)['items'] as List).single['conversationId'];
    Future<void> sendFromSeller(String text) async {
      final sent = await http.put(
        Uri.parse(
          '$apiOrigin/api/v1/me/assets/conversations/$threadId/messages/${newClientKey()}',
        ),
        headers: headers,
        body: jsonEncode({'text': text}),
      );
      expect(sent.statusCode, 200);
    }

    await sendFromSeller(followup);
    await wait(find.text(followup));
    expect(
      tester.widget<TextField>(field).controller!.text,
      'I can come at ten.',
    );

    await home(buyer);
    await tap(find.text('Messages'));
    await tap(find.text('Unread'));
    await wait(find.text('No unread conversations.'));
    const reminder = 'I will be at the gate.';
    await sendFromSeller(reminder);
    await wait(find.text(reminder));
    expect(find.text('1 unread'), findsOneWidget);
    final unread = await http.get(
      Uri.parse('$apiOrigin/api/v1/me/messages/marketplace/unread-count'),
      headers: {'Authorization': 'Bearer ${buyer.token}'},
    );
    expect(unread.statusCode, 200);
    expect(jsonDecode(unread.body)['unreadThreads'], 1);

    final secondBuyer = await member('Sam');
    await home(secondBuyer);
    await openListing();
    await tap(find.text('Message owner'));
    await wait(field);
    await tester.enterText(field, 'Is parking available?');
    await tester.pump();
    await tap(find.text('Send message'));
    await wait(find.text('Messages'));
    await home(seller);
    await tap(find.text('My listings'));
    await tap(find.text('Buyer inquiries'));
    await wait(find.text('Buyer'));
    await wait(find.text('Sam'));
    await tap(find.text('Unread'));
    await wait(find.text('1 unread'));
    expect(find.text('Buyer'), findsNothing);
    await tap(find.text('Sam'));
    await wait(find.text('Is parking available?'));
    expect(find.text(inquiry), findsNothing);
    await tester.enterText(field, 'One space is included.');
    await tester.pump();
    await tap(find.byTooltip('Send message'));
    await wait(find.text('One space is included.'));
    await tester.pageBack();
    await tester.pumpAndSettle();
    await wait(find.text('No unread inquiries.'));
    await tap(find.text('All conversations'));
    await wait(find.text('You: One space is included.'));
    await tap(find.text('Sam'));
    const draftReply = 'I can show you the parking space.';
    await wait(field);
    await tester.enterText(field, draftReply);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tap(find.text('Sam'));
    await wait(field);
    expect(tester.widget<TextField>(field).controller!.text, draftReply);
    await home(secondBuyer);
    final messageTile = find.widgetWithText(ListTile, 'Messages');
    final badge = find.descendant(of: messageTile, matching: find.text('1'));
    await wait(badge);
    await tap(find.text('Messages'));
    await tap(find.text('Unread'));
    await tap(find.byTooltip('Conversation type'));
    await tap(find.widgetWithText(CheckedPopupMenuItem<String>, 'Food orders'));
    await wait(find.text('No unread conversations.'));
    await tap(find.byTooltip('Conversation type'));
    await tap(find.widgetWithText(CheckedPopupMenuItem<String>, 'Listings'));
    await wait(find.text(title));
    await tap(find.text('Seller'));
    await wait(find.text('One space is included.'));
    expect(find.text(reply), findsNothing);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await wait(find.text('No unread conversations.'));
    expect(find.text('Listings'), findsOneWidget);
    await tap(find.text('All conversations'));
    await tap(find.byTooltip('Archive conversation'));
    await wait(find.text('No conversations yet.'));
    await tap(find.text('Undo archive'));
    await wait(find.text('One space is included.'));
    await tap(find.byTooltip('Archive conversation'));
    await wait(find.text('No conversations yet.'));
    await tap(find.text('Archived'));
    await wait(find.text(title));
    await tap(find.byTooltip('Restore conversation'));
    await wait(find.text('No archived conversations.'));
    await tap(find.text('All conversations'));
    await wait(find.text('One space is included.'));
    await tester.pageBack();
    await tester.pumpAndSettle();
    await wait(messageTile);
    final end = DateTime.now().add(const Duration(seconds: 10));
    while (badge.evaluate().isNotEmpty && DateTime.now().isBefore(end)) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(badge, findsNothing);
  });
}
