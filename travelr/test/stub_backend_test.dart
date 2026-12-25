import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:travelr/data/backend.dart';
import 'package:travelr/data/sample_items.dart';
import 'package:travelr/data/stub_backend.dart';
import 'package:travelr/models.dart';

const demo = StubBackend.demoGroupId;
final refused = throwsA(isA<BackendException>());

Future<StubBackend> signedIn([String email = 'me@example.com']) async {
  final backend = StubBackend();
  await backend.signIn(email, 'secret1');
  await backend.submitCode(StubBackend.smsCode);
  return backend;
}

void main() {
  test('nothing is readable before the SMS code', () async {
    final backend = StubBackend();
    await backend.register('Me', 'me@example.com', 'secret1');
    expect(backend.authStep, AuthStep.verifyEmail);
    await expectLater(backend.enrollPhone('+1 555 0100'), refused);
    await backend.confirmEmail();
    await backend.enrollPhone('+1 555 0100');
    await expectLater(backend.submitCode('000000'), refused);
    expect(backend.currentUser, isNull);
    expect(backend.myGroups, isEmpty);
    await backend.submitCode(StubBackend.smsCode);
    expect(backend.currentUser!.name, 'Me');
  });

  test('matches sort by votes then rating and page by 20', () async {
    final backend = await signedIn();
    for (final item in backend.deck(demo)) {
      await backend.swipe(demo, item.id, liked: true);
    }
    const see = ItemCategory.attraction;
    final first = await backend.matches(demo, category: see);
    final second = await backend.matches(demo, category: see, offset: 20);
    expect(first, hasLength(20));
    expect(second, hasLength(3));
    expect(first.first.item.id, 'a1');
    final all = [...first, ...second];
    for (var i = 1; i < all.length; i++) {
      final (a, b) = (all[i - 1], all[i]);
      expect(a.yesCount, greaterThanOrEqualTo(b.yesCount));
      if (a.yesCount == b.yesCount) {
        expect(a.item.rating, greaterThanOrEqualTo(b.item.rating));
      }
    }
  });

  test('preferences reorder the deck without changing it', () async {
    final backend = await signedIn();
    final before = backend.deck(demo).map((i) => i.id).toList();
    await backend.savePreferences({'Museums'});
    final after = backend.deck(demo);
    expect(after.first.tags, contains('Museums'));
    expect(after.map((i) => i.id), unorderedEquals(before));
  });

  test('every sample item has a photo, and every option matches one', () {
    for (final item in sampleItems) {
      expect(File(item.image!).existsSync(), isTrue, reason: item.image);
    }
    for (final MapEntry(key: category, value: options)
        in samplePreferences.entries) {
      final tags = {
        for (final item in sampleItems)
          if (item.category == category) ...item.tags,
      };
      expect(options, unorderedEquals(tags), reason: category.label);
    }
    final all = [for (final options in samplePreferences.values) ...options];
    expect(all.toSet().length, all.length);
  });

  test('a session outlives the app until sign-out', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    final first = await StubBackend.open();
    await first.signIn('me@example.com', 'secret1');
    // The password alone is not enough to be remembered.
    expect((await StubBackend.open()).authStep, AuthStep.signedOut);
    await first.submitCode(StubBackend.smsCode);
    await first.savePreferences({'Pool'});

    final store = await SharedPreferences.getInstance();
    for (final key in store.getKeys()) {
      expect('${store.get(key)}', isNot(contains('secret1')));
    }

    final second = await StubBackend.open();
    expect(second.authStep, AuthStep.signedIn);
    expect(second.currentUser!.email, 'me@example.com');
    expect(second.currentUser!.preferences, {'Pool'});
    expect(second.deck(demo), isNotEmpty);

    await second.signOut();
    expect((await StubBackend.open()).authStep, AuthStep.signedOut);
    // Signing back in works although the password was never saved.
    await second.signIn('me@example.com', 'secret1');
    await second.submitCode(StubBackend.smsCode);
    expect(second.authStep, AuthStep.signedIn);
  });

  test('undo restores the card', () async {
    final backend = await signedIn();
    final top = backend.deck(demo).first;
    await backend.swipe(demo, top.id, liked: true);
    await backend.undoSwipe(demo);
    expect(backend.deck(demo).first.id, top.id);
    expect(backend.canUndo(demo), isFalse);
  });

  test('exit removes swipes, and only the owner can delete', () async {
    final backend = await signedIn();
    int votes() => backend.members(demo).length;
    await expectLater(backend.deleteGroup(demo), refused);
    await backend.swipe(demo, 'h3', liked: true);
    expect(votes(), 4);
    await backend.exitGroup(demo);
    expect(backend.group(demo), isNull);
    await backend.joinGroup('https://travelr.example/join/AMALFI24');
    final hotels = await backend.matches(demo, category: ItemCategory.hotel);
    expect(hotels.map((m) => m.item.id), isNot(contains('h3')));
  });

  test('an owner transfers before exiting or deleting the account', () async {
    final backend = await signedIn();
    final start = DateTime(2027, 6, 1);
    final id = await backend.createGroup(
      TripSettings(
        name: 'Mine',
        destination: backend.destinations.first,
        start: start,
        end: start.add(const Duration(days: 2)),
        priceLimit: 1000,
      ),
    );
    await expectLater(backend.exitGroup(id), refused);
    await expectLater(backend.deleteAccount(), refused);
    await backend.addDemoMember(id);
    final friend = backend.members(id).last;
    await backend.transferOwnership(id, friend.id);
    await backend.deleteAccount();
    expect(backend.authStep, AuthStep.signedOut);
  });
}
