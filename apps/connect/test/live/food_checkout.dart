import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:jaytrix_connect/account_api.dart';
import 'package:jaytrix_connect/assets_api.dart' show newClientKey;
import 'package:jaytrix_connect/main.dart';

class _LiveApiBinding extends LiveTestWidgetsFlutterBinding {
  @override
  bool get overrideHttpClient => false;
}

void main() {
  _LiveApiBinding();
  testWidgets(
    'buyer orders a dish and confirms its sandbox payment through the API',
    (tester) async {
      final run = newClientKey();
      Future<String> member(String role) async {
        final token = await authenticate(
          '$role-$run@example.test',
          'Test-$run!',
          name: role,
        );
        await openProfile(token, name: role);
        return token;
      }

      final seller = await member('seller');
      final buyer = await member('buyer');
      const restaurants = '$apiOrigin/api/v1/me/food/restaurants';
      final headers = {
        'Authorization': 'Bearer $seller',
        'Content-Type': 'application/json',
      };
      Future<void> save(String uri, Map<String, dynamic> body) async {
        final response = await http.put(
          Uri.parse(uri),
          headers: headers,
          body: jsonEncode(body),
        );
        expect(response.statusCode, 200);
      }

      final area = 'Checkout $run';
      Future<void> tap(Finder target) async {
        await tester.ensureVisible(target);
        await tester.tap(target);
        await tester.pumpAndSettle();
      }

      Future<void> waitFor(Finder target) async {
        final deadline = DateTime.now().add(const Duration(seconds: 15));
        while (target.evaluate().isEmpty && DateTime.now().isBefore(deadline)) {
          await tester.pump(const Duration(milliseconds: 100));
        }
        expect(target, findsOneWidget);
      }

      Future<void> enter(String label, String value) async {
        final field = find.widgetWithText(TextFormField, label);
        await tester.ensureVisible(field);
        await tester.enterText(field, value);
        await tester.pumpAndSettle();
      }

      await tester.pumpWidget(
        MaterialApp(
          key: UniqueKey(),
          home: HomePage(name: 'Seller', token: seller),
        ),
      );
      await tap(find.text('My restaurants'));
      await waitFor(find.text('You have no restaurants yet.'));
      await tap(find.text('Add restaurant'));
      await waitFor(find.text('Delivery fee (TZS)'));
      await enter('Restaurant name', 'Test kitchen');
      await enter('Delivery area', area);
      await enter('Delivery fee (TZS)', '1000');
      await tap(find.text('Save restaurant'));
      await waitFor(find.text('Test kitchen'));
      final mine = await http.get(Uri.parse(restaurants), headers: headers);
      final store =
          "$restaurants/${jsonDecode(mine.body)['items'].single['clientKey']}";
      addTearDown(() async {
        await http.delete(Uri.parse(store), headers: headers);
      });
      await tap(find.byTooltip('Edit Test kitchen'));
      await enter('Delivery fee (TZS)', '1250');
      await tap(find.text('Save restaurant'));
      await waitFor(find.textContaining('Delivery TZS 1,250'));
      await tap(find.text('Test kitchen'));
      await waitFor(find.text('Your menu is empty.'));
      await tap(find.text('Add dish'));
      await enter('Dish name', 'Pilau');
      await enter('Menu section', 'Lunch');
      await enter('Description', 'Rice');
      await enter('Price (TZS)', '2500');
      await tap(find.text('Available to order'));
      await tap(find.text('Save dish'));
      await waitFor(find.textContaining('Sold out'));
      await tap(find.text('Pilau'));
      await enter('Price (TZS)', '3000');
      await tap(find.text('Available to order'));
      await tap(find.text('Save dish'));
      await waitFor(find.textContaining('Available'));
      final menu = await http.get(Uri.parse('$store/menu'), headers: headers);
      final dish =
          "$store/menu/${jsonDecode(menu.body)['items'].single['clientKey']}";
      await tester.pumpWidget(
        MaterialApp(
          home: HomePage(name: 'Buyer', token: buyer),
        ),
      );
      await tap(find.text('Food'));
      await waitFor(find.text('Tanzania'));
      await tap(find.text('Tanzania'));
      await tester.enterText(find.byType(TextFormField), area);
      await tap(find.byTooltip('Find restaurants'));
      await waitFor(find.text('Test kitchen'));
      await tap(find.text('Test kitchen'));
      await waitFor(find.byTooltip('Add one Pilau'));
      await tap(find.byTooltip('Add one Pilau'));
      await tap(find.byTooltip('Add one Pilau'));
      await tap(find.text('Review basket (2)'));
      await waitFor(find.text('TZS 7,250'));
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Delivery address'),
        'Garden Road',
      );
      await tap(find.text('Place order'));
      await waitFor(find.text('Start sandbox payment'));
      await tap(find.text('Start sandbox payment'));
      await waitFor(find.text('Confirm sandbox payment'));
      await tap(find.text('Confirm sandbox payment'));
      await waitFor(find.text('Sandbox payment: CONFIRMED'));
      final placed = await http.get(
        Uri.parse('$apiOrigin/api/v1/me/food/orders'),
        headers: {'Authorization': 'Bearer $buyer'},
      );
      final orders = jsonDecode(placed.body)['items'] as List;
      expect(orders, hasLength(1));
      expect(orders.single['total'], '7250');
      expect(orders.single['status'], 'PLACED');
      final id = orders.single['id'];
      await tap(find.text('Track order'));
      await waitFor(find.text('Order placed'));
      await tap(find.byTooltip('Order messages'));
      await waitFor(find.text('No messages yet.'));
      await tester.enterText(
        find.widgetWithText(TextField, 'Message'),
        'Please ring the bell.',
      );
      await tester.pumpAndSettle();
      await tap(find.byTooltip('Send message'));
      await waitFor(find.text('Please ring the bell.'));
      await tester.pageBack();
      await tester.pumpAndSettle();
      await save('$apiOrigin/api/v1/me/food/incoming-orders/$id/status', {
        'status': 'CONFIRMED',
      });
      await tap(find.byTooltip('Refresh tracking'));
      await waitFor(find.text('Confirmed by restaurant'));
      expect(find.text('Order placed'), findsOneWidget);
      Navigator.of(
        tester.element(find.text('Order tracking')),
      ).popUntil((route) => route.isFirst);
      await tester.pumpAndSettle();
      await tap(find.text('My food orders'));
      await tap(find.text('Active orders'));
      await waitFor(find.text('Test kitchen'));
      expect(find.textContaining('Confirmed by restaurant'), findsOneWidget);
      await tap(find.text('Test kitchen'));
      await waitFor(find.text('Order tracking'));
      expect(find.text('Confirmed by restaurant'), findsOneWidget);
      await tester.pumpWidget(
        MaterialApp(
          key: UniqueKey(),
          home: HomePage(name: 'Seller', token: seller),
        ),
      );
      await tester.pumpAndSettle();
      Future<void> openMessageAlert(String body) async {
        await tap(find.byTooltip('Notifications'));
        final deadline = DateTime.now().add(const Duration(seconds: 20));
        final alert = find.text('New food order message');
        while (alert.evaluate().isEmpty && DateTime.now().isBefore(deadline)) {
          await tester.pump(const Duration(milliseconds: 300));
          await tap(find.byTooltip('Refresh notifications'));
        }
        await tap(alert);
        await waitFor(find.text('Selected message'));
        expect(find.text(body), findsOneWidget);
      }

      await openMessageAlert('Please ring the bell.');
      await tap(find.text('Reply'));
      await waitFor(find.text('Please ring the bell.'));
      await tester.enterText(
        find.widgetWithText(TextField, 'Message'),
        'We will ring on arrival.',
      );
      await tester.pumpAndSettle();
      await tap(find.byTooltip('View order'));
      await waitFor(find.text('Start preparing'));
      expect(find.text('Deliver to Garden Road'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('We will ring on arrival.'), findsOneWidget);
      await tap(find.byTooltip('Send message'));
      await waitFor(find.text('We will ring on arrival.'));
      Navigator.of(
        tester.element(find.text('We will ring on arrival.')),
      ).popUntil((route) => route.isFirst);
      await tester.pumpAndSettle();
      await tap(find.text('Restaurant orders'));
      await tap(find.text('Kitchen queue'));
      await waitFor(find.text('2 × Pilau'));
      await waitFor(find.text('Test kitchen'));
      await tap(find.text('Test kitchen'));
      await waitFor(find.text('2 × Pilau'));
      expect(find.text('Deliver to Garden Road'), findsOneWidget);
      await tap(find.text('Start preparing'));
      await waitFor(find.text('Mark out for delivery'));
      await tap(find.text('Mark out for delivery'));
      await waitFor(find.text('Mark as delivered'));
      await tester.pageBack();
      await tester.pumpAndSettle();
      await waitFor(find.text('No orders to prepare.'));
      await tap(find.text('Deliveries'));
      await waitFor(find.text(area));
      await waitFor(find.text('Test kitchen'));
      await tap(find.text('Test kitchen'));
      await waitFor(find.text('Mark as delivered'));
      expect(find.text('Deliver to Garden Road'), findsOneWidget);
      await tap(find.text('Mark as delivered'));
      await waitFor(find.text('Delivered'));
      await tester.pageBack();
      await tester.pumpAndSettle();
      await waitFor(find.text('No orders out for delivery.'));
      await tap(find.text('All orders'));
      await waitFor(find.textContaining('Order #$id · Delivered'));
      await tester.pumpWidget(
        MaterialApp(
          key: UniqueKey(),
          home: HomePage(name: 'Buyer', token: buyer),
        ),
      );
      await tester.pumpAndSettle();
      await openMessageAlert('We will ring on arrival.');
      await tap(find.byTooltip('View order'));
      await waitFor(find.text('Delivered'));
      await tester.pageBack();
      await tester.pumpAndSettle();
      Navigator.of(
        tester.element(find.text('Selected message')),
      ).popUntil((route) => route.isFirst);
      await tester.pumpAndSettle();
      await tap(find.text('My food orders'));
      await tap(find.text('Active orders'));
      await waitFor(find.text('No active orders.'));
      await tap(find.text('All orders'));
      await waitFor(find.textContaining('Order #$id · Delivered'));
      await save(dish, {
        'name': 'Pilau',
        'section': 'Lunch',
        'description': 'Rice',
        'price': '3500',
        'available': true,
      });
      await tap(find.text('Order again'));
      await waitFor(find.text('TZS 8,250'));
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Delivery address'),
        'Market Street',
      );
      await tap(find.text('Place order'));
      await waitFor(find.text('Market Street'));
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tap(find.text('Active orders'));
      await waitFor(find.text('TZS 8,250'));
      expect(find.textContaining('Order placed'), findsOneWidget);
      final tracked = await http.get(
        Uri.parse('$apiOrigin/api/v1/me/food/orders/$id/tracking'),
        headers: {'Authorization': 'Bearer $buyer'},
      );
      expect(tracked.statusCode, 200);
      expect(jsonDecode(tracked.body)['status'], 'DELIVERED');
    },
  );
}
