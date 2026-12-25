import 'dart:ui' show Tristate;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:travelr/app.dart';
import 'package:travelr/data/stub_backend.dart';
import 'package:travelr/models.dart';
import 'package:travelr/ui/theme.dart';

void main() {
  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  Future<StubBackend> signIn(WidgetTester tester) async {
    final backend = StubBackend();
    await tester.pumpWidget(TravelrApp(backend: backend));
    Future<void> type(String field, String text) =>
        tester.enterText(find.byKey(ValueKey(field)), text);
    await type('Email', 'me@example.com');
    await type('Password', 'secret1');
    await tap(tester, find.text('Sign in'));
    await type('SMS code', StubBackend.smsCode);
    await tap(tester, find.text('Verify'));
    return backend;
  }

  testWidgets('sign in, swipe, see the match, build a plan', (tester) async {
    final backend = await signIn(tester);

    await tap(tester, find.text('Rental cars'));
    expect(find.text('Fiat 500 Cabrio'), findsWidgets);
    await tap(tester, find.byTooltip('Yes'));
    await tester.drag(find.byType(Dismissible), const Offset(600, 0));
    await tester.pumpAndSettle();
    expect(
      backend.deck(StubBackend.demoGroupId).map((i) => i.id),
      isNot(anyOf(contains('c1'), contains('c3'))),
    );

    await tap(tester, find.text('Groups'));
    await tap(tester, find.text('Amalfi Crew'));
    expect(find.text('Smart Plan'), findsOneWidget);
    await tap(tester, find.text('Smart Plan'));
    expect(find.text('Est. total'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a dragged card tilts, then straightens if let go early', (
    tester,
  ) async {
    final backend = await signIn(tester);
    final before = backend.deck(StubBackend.demoGroupId).length;
    // Sine of the card's rotation: positive leans right.
    double tilt() => tester
        .widget<Transform>(
          find
              .descendant(
                of: find.byType(Dismissible),
                matching: find.byType(Transform),
              )
              .first,
        )
        .transform
        .entry(1, 0);

    expect(tilt(), 0);
    for (final dx in [150.0, -150.0]) {
      final gesture = await tester.startGesture(
        tester.getCenter(find.byType(Dismissible)),
      );
      await gesture.moveBy(Offset(dx / 2, 0));
      await gesture.moveBy(Offset(dx / 2, 0));
      await tester.pump();
      expect(tilt() * dx.sign, inInclusiveRange(0.02, 0.18));
      // Pause first, so letting go is not a fling.
      await tester.pump(const Duration(seconds: 1));
      await gesture.up();
      await tester.pumpAndSettle();
      expect(tilt(), 0);
    }
    expect(backend.deck(StubBackend.demoGroupId).length, before);
  });

  testWidgets('dragging colors the side the card leans to', (tester) async {
    await signIn(tester);
    for (final (dx, color, side) in [
      (250.0, AppColors.swipeYes, Alignment.centerRight),
      (-250.0, AppColors.swipeNo, Alignment.centerLeft),
    ]) {
      final gesture = await tester.startGesture(
        tester.getCenter(find.byType(Dismissible)),
      );
      await gesture.moveBy(Offset(dx / 2, 0));
      await gesture.moveBy(Offset(dx / 2, 0));
      await tester.pump();
      final tints = tester
          .widgetList<DecoratedBox>(
            find.descendant(
              of: find.byType(Dismissible),
              matching: find.byType(DecoratedBox),
            ),
          )
          .map((box) => (box.decoration as BoxDecoration).gradient)
          .whereType<LinearGradient>()
          .where((g) => g.begin == side);
      final tint = tints.single.colors.first;
      expect(tint.withValues(alpha: 1), color);
      // Visible, but the image still shows through.
      expect(tint.a, inInclusiveRange(0.3, 0.56));
      await tester.pump(const Duration(seconds: 1));
      await gesture.up();
      await tester.pumpAndSettle();
    }
  });

  testWidgets('swiping up opens details, tapping does not', (tester) async {
    final backend = await signIn(tester);
    final before = backend.deck(StubBackend.demoGroupId).length;
    final card = find.byType(Dismissible);

    await tap(tester, card);
    expect(find.byType(BottomSheet), findsNothing);
    await tester.timedDrag(
      card,
      const Offset(0, 150),
      const Duration(seconds: 1),
    );
    await tester.pumpAndSettle();
    expect(find.byType(BottomSheet), findsNothing);

    // Slowly from the card, and quickly from on top of a button.
    await tester.timedDrag(
      card,
      const Offset(0, -150),
      const Duration(seconds: 1),
    );
    await tester.pumpAndSettle();
    expect(find.byType(BottomSheet), findsOneWidget);
    await tester.tapAt(const Offset(400, 10));
    await tester.pumpAndSettle();
    expect(find.byType(BottomSheet), findsNothing);
    await tester.fling(find.byTooltip('Yes'), const Offset(0, -150), 900);
    await tester.pumpAndSettle();
    expect(find.byType(BottomSheet), findsOneWidget);
    expect(backend.deck(StubBackend.demoGroupId).length, before);
  });

  testWidgets('the heart and cross sit on the image', (tester) async {
    await signIn(tester);
    final card = tester.getRect(find.byType(Dismissible));
    for (final tip in ['Yes', 'No']) {
      final button = tester.getRect(find.byTooltip(tip));
      expect(card.expandToInclude(button), card);
    }
  });

  testWidgets('categories combine, but All stands alone', (tester) async {
    await signIn(tester);
    final semantics = tester.ensureSemantics();
    List<String> selected() => [
      for (final label in ['All', for (final c in ItemCategory.values) c.label])
        if (tester.getSemantics(find.text(label)).flagsCollection.isSelected ==
            Tristate.isTrue)
          label,
    ];

    expect(selected(), ['All']);
    await tap(tester, find.text('Hotels'));
    expect(selected(), ['Hotels']);
    await tap(tester, find.text('Rental cars'));
    expect(selected(), ['Hotels', 'Rental cars']);
    await tap(tester, find.text('All'));
    expect(selected(), ['All']);

    // Turning the last one off, or all of them on, is the same as All.
    await tap(tester, find.text('Hotels'));
    await tap(tester, find.text('Hotels'));
    expect(selected(), ['All']);
    for (final c in ItemCategory.values) {
      await tap(tester, find.text(c.label));
    }
    expect(selected(), ['All']);
    semantics.dispose();
  });

  testWidgets('a failed sign-in clears the password and stale errors', (
    tester,
  ) async {
    final backend = StubBackend();
    await backend.register('Me', 'me@example.com', 'secret1');
    await backend.signOut();
    await tester.pumpWidget(TravelrApp(backend: backend));
    final email = find.byKey(const ValueKey('Email'));
    final password = find.byKey(const ValueKey('Password'));
    String typed() => tester.widget<TextField>(password).controller!.text;
    const badEmail = 'Enter a valid email address';
    const badPassword = 'Use at least 6 characters';

    await tester.enterText(email, '111');
    await tester.enterText(password, '1');
    await tap(tester, find.text('Sign in'));
    expect(find.text(badEmail), findsOneWidget);
    expect(find.text(badPassword), findsOneWidget);
    expect(typed(), isEmpty);

    // Typing drops only that field's message.
    await tester.enterText(password, 'wrong-one');
    await tester.pump();
    expect(find.text(badPassword), findsNothing);
    expect(find.text(badEmail), findsOneWidget);

    // Valid input that the backend refuses.
    await tester.enterText(email, 'me@example.com');
    await tap(tester, find.text('Sign in'));
    expect(find.text(badEmail), findsNothing);
    expect(find.text('Wrong email or password.'), findsOneWidget);
    expect(typed(), isEmpty);

    // Pressing again replaces the old message.
    await tap(tester, find.text('Sign in'));
    expect(find.text('Wrong email or password.'), findsNothing);
    expect(find.text(badPassword), findsOneWidget);
  });

  testWidgets('profile groups the options by subject', (tester) async {
    final backend = await signIn(tester);
    await tap(tester, find.text('Profile'));
    for (final MapEntry(key: category, value: options)
        in backend.preferenceOptions.entries) {
      final card = find.ancestor(
        of: find.text(category.label),
        matching: find.byType(Card),
      );
      await tester.scrollUntilVisible(
        card,
        200,
        scrollable: find
            .ancestor(of: find.byType(Card), matching: find.byType(Scrollable))
            .first,
      );
      for (final option in options) {
        final chip = find.descendant(of: card, matching: find.text(option));
        expect(chip, findsOneWidget);
        if (option == options.first) await tap(tester, chip);
      }
    }
    expect(backend.currentUser!.preferences, {
      'Pool',
      'Pizza',
      'Nature',
      'Small',
    });
  });

  testWidgets('footer stays while Back walks up the Groups tab', (
    tester,
  ) async {
    await signIn(tester);
    for (final tab in ['Discover', 'Groups', 'Profile']) {
      expect(find.text(tab), findsOneWidget);
    }
    expect(find.text('Saved'), findsNothing);
    expect(find.text('Chat'), findsNothing);

    await tap(tester, find.text('Groups'));
    await tap(tester, find.text('Amalfi Crew'));
    expect(find.text('Profile'), findsOneWidget);
    await tap(tester, find.text('Smart Plan'));
    expect(find.text('Profile'), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Smart Plan'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('New group'), findsOneWidget);

    // Tapping the current tab also returns to the list.
    await tap(tester, find.text('Amalfi Crew'));
    await tap(tester, find.text('Groups'));
    expect(find.text('New group'), findsOneWidget);
  });

  for (final scale in [1.0, 1.3]) {
    testWidgets('fits a 360 dp phone at ${scale}x text', (tester) async {
      tester.view
        ..physicalSize = const Size(360, 780)
        ..devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearAllTestValues);

      // An overflow on any of these pages fails the test.
      await signIn(tester);
      await tester.fling(find.byType(Dismissible), const Offset(0, -200), 900);
      await tester.pumpAndSettle();
      expect(find.byType(BottomSheet), findsOneWidget);
      await tester.tapAt(const Offset(180, 10));
      await tester.pumpAndSettle();
      for (final tab in ['Profile', 'Groups']) {
        await tap(tester, find.text(tab));
      }
      await tap(tester, find.text('Amalfi Crew'));
      await tap(tester, find.byTooltip('Members'));
      expect(find.text('Owner'), findsOneWidget);
      await tester.tapAt(const Offset(180, 10));
      await tester.pumpAndSettle();
      await tap(tester, find.text('Smart Plan'));
      await tester.drag(find.byType(ListView).last, const Offset(0, -600));
      await tester.pumpAndSettle();
    });
  }
}
