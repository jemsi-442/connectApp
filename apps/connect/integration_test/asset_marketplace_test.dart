import 'package:file_selector_platform_interface/file_selector_platform_interface.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:jaytrix_connect/listing_cover.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:jaytrix_connect/main.dart' as app;

class _FixturePicker extends FileSelectorPlatform {
  @override
  Future<XFile?> openFile({
    List<XTypeGroup>? acceptedTypeGroups,
    String? initialDirectory,
    String? confirmButtonText,
  }) async {
    final asset = await rootBundle.load(
      'assets/dar-salaam-phone-background.jpg',
    );
    return XFile.fromData(
      asset.buffer.asUint8List(asset.offsetInBytes, asset.lengthInBytes),
      name: 'cover.jpg',
      mimeType: 'image/jpeg',
    );
  }
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('a member publishes a draft and a guest can find it', (
    tester,
  ) async {
    // A unique title also makes the assertions independent of existing listings.
    final run = DateTime.now().microsecondsSinceEpoch;
    final title = 'Garden apartment $run';
    final email = 'assets-$run@example.test';
    final password = 'Test-$run!';
    const description = 'Two bedrooms and a shaded balcony.';

    Future<void> waitFor(Finder finder) async {
      final watch = Stopwatch()..start();
      while (finder.evaluate().isEmpty &&
          watch.elapsed < const Duration(seconds: 20)) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(finder, findsWidgets);
    }

    Future<void> tap(Finder finder) async {
      await waitFor(finder);
      expect(finder, findsOneWidget);
      await tester.ensureVisible(finder);
      await tester.pumpAndSettle();
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    Future<void> enter(String label, String value) async {
      final field = find.widgetWithText(TextFormField, label);
      await waitFor(field);
      await tester.ensureVisible(field);
      await tester.enterText(field, value);
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
    }

    Future<void> search() async {
      final box = find.widgetWithText(TextField, 'Search homes, cars or land');
      await waitFor(box);
      await tester.enterText(box, title);
      FocusManager.instance.primaryFocus?.unfocus();
      await tap(find.byTooltip('Search'));
    }

    final picker = FileSelectorPlatform.instance;
    FileSelectorPlatform.instance = _FixturePicker();
    addTearDown(() => FileSelectorPlatform.instance = picker);
    final decodedCover = find.descendant(
      of: find.byType(ListingCover),
      matching: find.byWidgetPredicate(
        (widget) => widget is RawImage && widget.image != null,
      ),
    );

    app.main();
    await tester.pumpAndSettle();
    await tap(find.widgetWithText(FilledButton, 'Create account'));
    await enter('Full name', 'Asset member');
    await enter('Email', email);
    await enter('Password', password);
    await tap(find.widgetWithText(FilledButton, 'Create account'));
    await waitFor(find.text('Account created. Sign in to continue.'));
    await enter('Password', password);
    await tap(find.widgetWithText(FilledButton, 'Sign in'));
    await tap(find.text('My listings'));
    await tap(find.text('New listing'));
    await tap(find.text('Add cover photo'));
    await enter('Title', title);
    await enter('Area', 'Mikocheni');
    await enter('Price (TZS)', '350000');
    await enter('Description', description);
    await tap(find.text('Save draft'));
    await waitFor(find.widgetWithText(ListTile, title));
    await waitFor(decodedCover);
    expect(find.textContaining('Mikocheni · Draft'), findsOneWidget);

    await tester.pageBack();
    await tap(find.text('Browse assets'));
    await tap(find.text('Tanzania'));
    await search();
    await waitFor(find.text('No listings match this search.'));
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tap(find.text('My listings'));
    await tap(find.widgetWithText(ListTile, title));
    await tap(find.text('Draft · Only you'));
    await tap(find.text('Published · Visible to everyone').last);
    await tap(find.text('Save and publish'));
    await waitFor(find.textContaining('Mikocheni · Published'));
    await tester.pageBack();
    await tap(find.text('Sign out'));
    await tap(find.text('Browse assets by market'));
    await tap(find.text('Tanzania'));
    await search();
    await tap(find.widgetWithText(ListTile, title));
    await waitFor(decodedCover);
    await waitFor(find.text(description));
    expect(find.text('TZS 350,000'), findsOneWidget);
    expect(find.text('Asset member'), findsOneWidget);
  });
}
