import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:travelr/app.dart';
import 'package:travelr/data/backend.dart';
import 'package:travelr/data/stub_backend.dart';
import 'package:travelr/models.dart';
import 'package:travelr/theme_setting.dart';
import 'package:travelr/ui/common.dart';
import 'package:travelr/ui/group_form_screen.dart';

const demo = StubBackend.demoGroupId;
const offline =
    'Could not reach the server. Check your connection and try '
    'again.';

/// A real server's first moments: nothing has arrived yet.
class _Waiting extends StubBackend {
  var waiting = true;
  var checkingSession = false;

  void arrive() {
    waiting = checkingSession = false;
    notifyListeners();
  }

  @override
  AuthStep get authStep => checkingSession ? AuthStep.loading : super.authStep;

  @override
  List<Destination> get destinations => [
    if (!waiting)
      // Equal to the stub's, but not the same object.
      for (final d in super.destinations)
        Destination(d.country, d.airport, d.location),
  ];
}

void main() {
  Future<T> start<T extends StubBackend>(WidgetTester tester, T backend) async {
    await backend.signIn('me@example.com', 'secret1');
    await backend.submitCode(StubBackend.smsCode);
    await tester.pumpWidget(
      TravelrApp(backend: backend, theme: ThemeSetting()),
    );
    return backend;
  }

  Future<void> fail() async => throw const SocketException('offline');
  // Snack bars are dismissible too, but have no such key.
  final card = find.byWidgetPredicate(
    (w) => w is Dismissible && w.key is ValueKey<String>,
  );

  testWidgets('a deck that fails to load can be retried', (tester) async {
    final backend = StubBackend();
    await backend.signIn('me@example.com', 'secret1');
    await backend.submitCode(StubBackend.smsCode);
    backend.network = fail;
    await tester.pumpWidget(
      TravelrApp(backend: backend, theme: ThemeSetting()),
    );
    await tester.pumpAndSettle();
    expect(find.text(offline), findsOneWidget);
    backend.network = null;
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(card, findsOneWidget);
  });

  testWidgets('a vote that fails brings the card back', (tester) async {
    final backend = await start(tester, StubBackend());
    await tester.pumpAndSettle();
    final top = backend.deck(demo).items.first;
    final home = tester.getCenter(card);
    backend.network = fail;
    for (final byHand in [true, false]) {
      byHand
          ? await tester.drag(card, const Offset(600, 0))
          : await tester.tap(find.byTooltip('Yes'));
      await tester.pumpAndSettle();
      expect(find.text(offline), findsOneWidget);
      expect(tester.getCenter(card), home);
      expect(
        find.descendant(of: card, matching: find.text(top.name)),
        findsOneWidget,
      );
      ScaffoldMessenger.of(tester.element(card)).clearSnackBars();
      await tester.pumpAndSettle();
    }
    backend.network = null;
    await tester.tap(find.byTooltip('Yes'));
    await tester.pumpAndSettle();
    expect(backend.deck(demo).items.map((i) => i.id), isNot(contains(top.id)));
  });

  testWidgets('a slow vote does not hold up the next card', (tester) async {
    final backend = await start(tester, StubBackend());
    await tester.pumpAndSettle();
    final [first, second, ...] = backend.deck(demo).items;
    final answer = Completer<void>();
    backend.network = () => answer.future;
    await tester.drag(card, const Offset(600, 0));
    await tester.pumpAndSettle();
    Finder on(Item item) =>
        find.descendant(of: card, matching: find.text(item.name));
    expect(on(first), findsNothing);
    expect(on(second), findsOneWidget);
    answer.complete();
    await tester.pumpAndSettle();
    expect(on(second), findsOneWidget);
  });

  testWidgets('the whole deck can be swiped, batch after batch', (
    tester,
  ) async {
    final backend = await start(tester, StubBackend());
    await tester.pumpAndSettle();
    var swiped = 0;
    while (card.evaluate().isNotEmpty) {
      await tester.tap(find.byTooltip('No'));
      await tester.pumpAndSettle();
      swiped++;
    }
    expect(swiped, 39);
    expect(backend.deck(demo).hasMore, isFalse);
    expect(find.text('No more cards here.'), findsOneWidget);
  });

  testWidgets('the saved session is checked behind a spinner', (tester) async {
    final backend = await start(tester, _Waiting());
    backend
      ..checkingSession = true
      ..notifyListeners();
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.text('Sign in'), findsNothing);
    backend.arrive();
    await tester.pumpAndSettle();
    expect(card, findsOneWidget);
  });

  testWidgets('quick preference taps are all kept', (tester) async {
    final backend = await start(tester, StubBackend());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    backend.network = () => Future.delayed(const Duration(milliseconds: 300));
    for (final option in ['Pool', 'Garden']) {
      await tester.ensureVisible(find.text(option));
      await tester.pump();
      await tester.tap(find.text(option));
      await tester.pump();
    }
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    expect(backend.currentUser!.preferences, {'Pool', 'Garden'});
  });

  testWidgets('matches and plan say so when offline, then recover', (
    tester,
  ) async {
    final backend = await start(tester, StubBackend());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Groups'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Amalfi Crew').last);
    await tester.pumpAndSettle();
    for (final (button, page) in [
      ('Smart Plan', 'Est. total'),
      ('View list ›', 'Azure Cliff Hotel'),
    ]) {
      backend.network = fail;
      await tester.tap(find.text(button).first);
      await tester.pumpAndSettle();
      expect(find.text(offline), findsOneWidget);
      backend.network = null;
      await tester.tap(find.text('Try again'));
      await tester.pumpAndSettle();
      expect(find.text(page), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
    }
  });

  testWidgets('the trip form copes with late destinations and double taps', (
    tester,
  ) async {
    final backend = _Waiting();
    await backend.signIn('me@example.com', 'secret1');
    await backend.submitCode(StubBackend.smsCode);
    final start = DateTime.now().add(const Duration(days: 9));
    final id = await backend.createGroup(
      TripSettings(
        name: 'Mine',
        destination: const Destination('Italy', 'Naples', (lat: 0, lng: 0)),
        start: start,
        end: start,
        priceLimit: 900,
        currency: 'EUR',
      ),
    );
    var calls = 0;
    backend.network = () {
      calls++;
      return Future.delayed(const Duration(milliseconds: 300));
    };

    // A new group before any destination is known.
    await tester.pumpWidget(
      MaterialApp(home: GroupFormScreen(backend: backend)),
    );
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('Choose a destination'), findsOneWidget);

    await tester.pumpWidget(
      MaterialApp(
        home: GroupFormScreen(
          key: UniqueKey(),
          backend: backend,
          group: backend.group(id),
        ),
      ),
    );
    backend.arrive();
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('Save'));
    await tester.pump();
    await tester.tap(find.text('Save'), warnIfMissed: false);
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 1));
    expect(calls, 1);
    expect(backend.group(id)!.settings.currency, 'EUR');
  });

  testWidgets('details show every photo, its author and the source', (
    tester,
  ) async {
    const item = Item(
      id: 'x',
      category: ItemCategory.restaurant,
      name: 'Real place',
      location: (lat: 0, lng: 0),
      photos: [
        ItemPhoto('https://example.com/1.jpg', author: 'Ann'),
        ItemPhoto('https://example.com/2.jpg', author: 'Ben'),
      ],
      source: ItemSource(
        provider: 'Google Maps',
        id: 'p1',
        url: 'javascript:alert(1)',
      ),
    );
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: ItemDetails(item))),
    );
    await tester.pumpAndSettle();
    expect(find.text('Photo: Ann'), findsOneWidget);
    expect(find.text('1 / 2'), findsOneWidget);
    await tester.fling(find.byType(PageView), const Offset(-400, 0), 1000);
    await tester.pumpAndSettle();
    expect(find.text('Photo: Ben'), findsOneWidget);
    // Only web pages may be opened.
    await tester.tap(find.text('View on Google Maps'));
    await tester.pumpAndSettle();
    expect(find.text('Could not open the link.'), findsOneWidget);
  });
}
