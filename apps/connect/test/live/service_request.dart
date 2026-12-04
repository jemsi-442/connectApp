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
      final profile = await http.put(
        Uri.parse('$apiOrigin/api/v1/me/services/provider'),
        headers: headers,
        body: jsonEncode({
          'market': 'TZ',
          'name': 'City Repairs',
          'description': 'Tap and pipe repairs',
          'category': 'PLUMBER',
          'available': true,
          'areas': [area],
          'services': [
            {
              'key': newClientKey(),
              'name': 'Tap repair',
              'startingPrice': '4500',
            },
          ],
        }),
      );
      expect(profile.statusCode, 200);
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

      await tester.pumpWidget(
        MaterialApp(
          home: HomePage(name: 'Customer', token: customer),
        ),
      );
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(find.text('Services').hitTestable(), 160);
      await tester.pumpAndSettle();
      await tap('Services');
      await tap('Tanzania');
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Service area'),
        area,
      );
      await tap('Find providers');
      await tap('City Repairs');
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

      Future<void> openRequests(String token, {required bool provider}) async {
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
        await tap('Leaking tap');
      }

      await openRequests(owner, provider: true);
      expect(find.text('Preferred time · Saturday morning'), findsOneWidget);
      await tap('Propose a visit');
      expect(find.text('Africa/Dar_es_Salaam'), findsOneWidget);
      await tester.enterText(
        find.widgetWithText(TextField, 'Visit note (optional)'),
        'Please clear the sink.',
      );
      await tap('Send proposal');
      expect(find.text('Awaiting customer'), findsOneWidget);
      expect(find.text('Confirm visit'), findsNothing);
      await openRequests(customer, provider: false);
      expect(find.textContaining('Please clear the sink.'), findsOneWidget);
      await tap('Confirm visit');
      expect(find.text('Visit confirmed'), findsOneWidget);
      await openRequests(owner, provider: true);
      expect(find.text('Visit confirmed'), findsOneWidget);
      expect(find.text('Suggest another time'), findsNothing);
    },
  );
}
