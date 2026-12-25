import 'dart:convert';
import 'dart:math';

import 'package:shared_preferences/shared_preferences.dart';

import '../models.dart';
import '../planner.dart';
import 'backend.dart';
import 'demo_tools.dart';
import 'sample_items.dart';

class _Account {
  _Account(this.user, {this.password, this.verified = false, this.phone});
  AppUser user;
  String? password;
  bool verified;
  String? phone;
  bool sawDemo = false;

  /// Came back from a saved session, which does not hold the password.
  bool restored = false;
}

/// In-memory stand-in for Firebase. Everything is lost on restart, except who
/// is signed in when made with [open].
///
/// The permission checks mirror the access rules the server must enforce.
class StubBackend extends Backend implements DemoTools {
  StubBackend() : _store = null {
    _seed();
  }

  StubBackend._(SharedPreferences store) : _store = store {
    _seed();
    if (store.getString(_sessionKey) case final saved?) {
      _restore(jsonDecode(saved) as Map<String, dynamic>);
    }
  }

  /// Picks up the last session, and remembers the next one, on this device.
  static Future<StubBackend> open() async =>
      StubBackend._(await SharedPreferences.getInstance());

  static const _sessionKey = 'stub_session';
  final SharedPreferences? _store;

  /// Runs before every call. Wait or throw in it to act like a real network.
  Future<void> Function()? network;

  Future<void> _call() async => network?.call();

  static const _batch = 10;
  static const smsCode = '123456';

  @override
  String get codeHint => 'Test mode: no SMS is sent. Use $smsCode.';

  static const demoGroupId = 'demo';

  final _accounts = <String, _Account>{};
  final _groups = <String, Group>{};

  /// Group id → (user id, item id) → liked.
  final _swipes = <String, Map<(String, String), bool>>{};
  final _history = <(String, String), List<String>>{};

  /// (group id, user id) → ids of the items fetched into the deck, in order.
  final _fetched = <(String, String), Set<String>>{};

  _Account? _pending;
  _Account? _session;
  var _nextId = 0;

  String _id(String prefix) => '$prefix${++_nextId}';

  // Auth

  @override
  AuthStep get authStep {
    if (_session != null) return AuthStep.signedIn;
    final account = _pending;
    if (account == null) return AuthStep.signedOut;
    if (!account.verified) return AuthStep.verifyEmail;
    return account.phone == null ? AuthStep.enrollPhone : AuthStep.enterCode;
  }

  @override
  AppUser? get currentUser => _session?.user;

  AppUser get _me =>
      currentUser ?? (throw const BackendException('Please sign in.'));

  _Account _newAccount(
    String name,
    String email, {
    String? password,
    bool verified = false,
    String? phone,
  }) => _accounts[email] = _Account(
    AppUser(id: _id('u'), name: name, email: email),
    password: password,
    verified: verified,
    phone: phone,
  );

  void _restore(Map<String, dynamic> saved) {
    final account = _newAccount(
      saved['name'] as String,
      saved['email'] as String,
      verified: true,
      phone: 'stub',
    )..restored = true;
    account.user = _withPreferences(account.user, {
      ...(saved['preferences'] as List).cast<String>(),
    });
    _session = account;
    _joinDemoGroup();
  }

  /// Never includes the password.
  Future<void> _saveSession() async {
    final me = _me;
    await _store?.setString(
      _sessionKey,
      jsonEncode({
        'name': me.name,
        'email': me.email,
        'preferences': [...me.preferences],
      }),
    );
  }

  AppUser _withPreferences(AppUser user, Set<String> preferences) => AppUser(
    id: user.id,
    name: user.name,
    email: user.email,
    preferences: {...preferences},
  );

  @override
  Future<void> register(String name, String email, String password) async {
    await _call();
    final key = email.trim().toLowerCase();
    if (_accounts.containsKey(key)) {
      throw const BackendException('That email already has an account.');
    }
    _pending = _newAccount(name.trim(), key, password: password);
    notifyListeners();
  }

  @override
  Future<void> signIn(String email, String password) async {
    await _call();
    final key = email.trim().toLowerCase();
    // Stub convenience: an unknown email counts as an already enrolled account.
    final account =
        _accounts[key] ??
        _newAccount(
          key.split('@').first,
          key,
          password: password,
          verified: true,
          phone: 'stub',
        );
    if (account.restored) {
      account
        ..password = password
        ..restored = false;
    }
    if (account.password != password) {
      throw const BackendException('Wrong email or password.');
    }
    _pending = account;
    notifyListeners();
  }

  @override
  Future<void> signInWithProvider(String provider) async {
    await _call();
    final email = '${provider.toLowerCase()}.user@example.com';
    _pending =
        _accounts[email] ??
        _newAccount('$provider user', email, verified: true);
    notifyListeners();
  }

  @override
  Future<void> confirmEmail() async {
    await _call();
    _pending?.verified = true;
    notifyListeners();
  }

  @override
  Future<void> enrollPhone(String phone) async {
    await _call();
    if (authStep != AuthStep.enrollPhone) {
      throw const BackendException('Verify your email first.');
    }
    _pending!.phone = phone;
    notifyListeners();
  }

  @override
  Future<void> submitCode(String code) async {
    await _call();
    if (authStep != AuthStep.enterCode) {
      throw const BackendException('Sign in first.');
    }
    if (code.trim() != smsCode) throw const BackendException('Wrong code.');
    _session = _pending;
    _pending = null;
    _joinDemoGroup();
    notifyListeners();
    await _saveSession();
  }

  @override
  Future<void> signOut() async {
    _session = _pending = null;
    notifyListeners();
    await _store?.remove(_sessionKey);
  }

  @override
  Future<void> deleteAccount() async {
    await _call();
    final me = _me;
    if (myGroups.any((g) => g.ownerId == me.id)) {
      throw const BackendException(
        'Transfer or delete the groups you own first.',
      );
    }
    for (final group in myGroups) {
      _removeMember(group, me.id);
    }
    _accounts.remove(me.email);
    await signOut();
  }

  @override
  Future<void> savePreferences(Set<String> preferences) async {
    await _call();
    final me = _me;
    _session!.user = _withPreferences(me, preferences);
    _fetched.removeWhere((key, _) => key.$2 == me.id);
    notifyListeners();
    await _saveSession();
  }

  // Groups

  @override
  List<Destination> get destinations => sampleDestinations;

  @override
  Map<ItemCategory, List<String>> get preferenceOptions => samplePreferences;

  @override
  List<Group> get myGroups => [
    for (final g in _groups.values)
      if (g.memberIds.contains(currentUser?.id)) g,
  ];

  @override
  Group? group(String groupId) {
    final found = _groups[groupId];
    return found != null && found.memberIds.contains(currentUser?.id)
        ? found
        : null;
  }

  Group _member(String groupId) =>
      group(groupId) ??
      (throw const BackendException('You are not in this group.'));

  Group _owned(String groupId) {
    final found = _member(groupId);
    if (found.ownerId != _me.id) {
      throw const BackendException('Only the owner can do that.');
    }
    return found;
  }

  @override
  List<Member> members(String groupId) {
    final ids = group(groupId)?.memberIds ?? const [];
    final users = {for (final a in _accounts.values) a.user.id: a.user};
    return [for (final id in ids) Member(id: id, name: users[id]!.name)];
  }

  void _put(
    Group group, {
    String? ownerId,
    List<String>? memberIds,
    TripSettings? settings,
  }) {
    _groups[group.id] = Group(
      id: group.id,
      ownerId: ownerId ?? group.ownerId,
      memberIds: memberIds ?? group.memberIds,
      inviteCode: group.inviteCode,
      settings: settings ?? group.settings,
    );
    notifyListeners();
  }

  void _checkSettings(TripSettings s) {
    if (s.name.trim().isEmpty || s.priceLimit <= 0 || s.days < 1) {
      throw const BackendException('Check the name, dates and price limit.');
    }
  }

  @override
  Future<String> createGroup(TripSettings settings) async {
    await _call();
    _checkSettings(settings);
    final id = _id('g');
    final code = List.generate(8, (_) {
      const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
      return chars[Random.secure().nextInt(chars.length)];
    }).join();
    _put(
      Group(
        id: id,
        ownerId: _me.id,
        memberIds: [_me.id],
        inviteCode: code,
        settings: settings,
      ),
    );
    return id;
  }

  @override
  Future<void> updateGroup(String groupId, TripSettings settings) async {
    await _call();
    final found = _owned(groupId);
    _checkSettings(settings);
    _fetched.removeWhere((key, _) => key.$1 == groupId);
    _put(found, settings: settings);
  }

  @override
  Future<void> deleteGroup(String groupId) async {
    await _call();
    _owned(groupId);
    _groups.remove(groupId);
    _swipes.remove(groupId);
    _history.removeWhere((key, _) => key.$1 == groupId);
    notifyListeners();
  }

  void _removeMember(Group group, String userId) {
    _swipes[group.id]?.removeWhere((key, _) => key.$1 == userId);
    _history.remove((group.id, userId));
    _put(group, memberIds: [...group.memberIds]..remove(userId));
  }

  @override
  Future<void> exitGroup(String groupId) async {
    await _call();
    final found = _member(groupId);
    if (found.ownerId == _me.id) {
      throw const BackendException(
        'Transfer ownership or delete the group first.',
      );
    }
    _removeMember(found, _me.id);
  }

  @override
  Future<void> transferOwnership(String groupId, String userId) async {
    await _call();
    final found = _owned(groupId);
    if (!found.memberIds.contains(userId)) {
      throw const BackendException('The new owner must be a member.');
    }
    _put(found, ownerId: userId);
  }

  @override
  Future<void> joinGroup(String inviteCode) async {
    await _call();
    // Accepts a bare code or a whole invite link.
    final code = inviteCode.trim().split('/').last.toUpperCase();
    final found = _groups.values.where((g) => g.inviteCode == code).firstOrNull;
    if (found == null) throw const BackendException('Unknown invite code.');
    if (found.memberIds.contains(_me.id)) return;
    _put(found, memberIds: [...found.memberIds, _me.id]);
  }

  @override
  Future<void> addDemoMember(String groupId) async {
    await _call();
    final found = _member(groupId);
    final n = _nextId + 1;
    final friend = _newAccount('Friend $n', 'friend$n@example.com').user;
    final swipes = _swipes.putIfAbsent(groupId, () => {});
    final items = _itemsFor(found);
    for (var i = 0; i < items.length; i++) {
      swipes[(friend.id, items[i].id)] = (i + n) % 3 == 0;
    }
    _put(found, memberIds: [...found.memberIds, friend.id]);
  }

  // Swiping and matches

  List<Item> _itemsFor(Group group) => [
    for (final item in sampleItems)
      if (item.country == group.settings.destination.country) item,
  ];

  /// Everything left to swipe, in the order a server would send it.
  List<Item> _unswiped(String groupId, Set<ItemCategory> categories) {
    final found = group(groupId);
    if (found == null) return const [];
    final me = _me;
    final swipes = _swipes[groupId] ?? const {};
    int liked(Item i) => i.tags.intersection(me.preferences).length;
    return [
      for (final item in _itemsFor(found))
        if ((categories.isEmpty || categories.contains(item.category)) &&
            !swipes.containsKey((me.id, item.id)))
          item,
    ]..sort((a, b) {
      final byTaste = liked(b).compareTo(liked(a));
      return byTaste != 0 ? byTaste : _byRating(a, b);
    });
  }

  static int _byRating(Item a, Item b) {
    final byRating = (b.rating ?? 0).compareTo(a.rating ?? 0);
    return byRating != 0 ? byRating : a.id.compareTo(b.id);
  }

  @override
  Deck deck(String groupId, {Set<ItemCategory> categories = const {}}) {
    final fetched = _fetched[(groupId, currentUser?.id)] ?? const {};
    final all = {for (final i in _unswiped(groupId, categories)) i.id: i};
    final items = [for (final id in fetched) ?all[id]];
    return Deck(items, hasMore: items.length < all.length);
  }

  @override
  Future<void> loadDeck(
    String groupId, {
    Set<ItemCategory> categories = const {},
  }) async {
    await _call();
    _member(groupId);
    final fetched = _fetched.putIfAbsent((groupId, _me.id), () => {});
    fetched.addAll(
      _unswiped(groupId, categories)
          .map((item) => item.id)
          .where((id) => !fetched.contains(id))
          .take(_batch)
          .toList(),
    );
    notifyListeners();
  }

  @override
  Future<void> swipe(
    String groupId,
    String itemId, {
    required bool liked,
  }) async {
    await _call();
    _member(groupId);
    _swipes.putIfAbsent(groupId, () => {})[(_me.id, itemId)] = liked;
    (_history[(groupId, _me.id)] ??= []).add(itemId);
    notifyListeners();
  }

  @override
  bool canUndo(String groupId) =>
      _history[(groupId, currentUser?.id ?? '')]?.isNotEmpty ?? false;

  @override
  Future<void> undoSwipe(String groupId) async {
    await _call();
    _member(groupId);
    if (!canUndo(groupId)) return;
    final itemId = _history[(groupId, _me.id)]!.removeLast();
    _swipes[groupId]!.remove((_me.id, itemId));
    // First, in case the deck was started over since.
    final fetched = _fetched[(groupId, _me.id)] ?? const {};
    if (!fetched.contains(itemId)) {
      _fetched[(groupId, _me.id)] = {itemId, ...fetched};
    }
    notifyListeners();
  }

  static int _byVotes(ItemMatch a, ItemMatch b) {
    final byVotes = b.yesCount.compareTo(a.yesCount);
    return byVotes != 0 ? byVotes : _byRating(a.item, b.item);
  }

  List<ItemMatch> _matches(String groupId, ItemCategory? category) {
    final found = _member(groupId);
    final yes = <String, int>{};
    for (final MapEntry(:key, :value) in (_swipes[groupId] ?? {}).entries) {
      if (value) yes.update(key.$2, (n) => n + 1, ifAbsent: () => 1);
    }
    return [
      for (final item in _itemsFor(found))
        if (yes.containsKey(item.id) &&
            (category == null || item.category == category))
          ItemMatch(item, yes[item.id]!),
    ]..sort(_byVotes);
  }

  @override
  Future<MatchPage> matches(
    String groupId, {
    ItemCategory? category,
    Object? after,
    int limit = 20,
  }) async {
    await _call();
    final rest = [
      for (final match in _matches(groupId, category))
        if (after is! ItemMatch || _byVotes(after, match) < 0) match,
    ];
    final page = rest.take(limit).toList();
    return MatchPage(page, next: rest.length > limit ? page.last : null);
  }

  @override
  ({int count, Item? top}) matchSummary(String groupId, ItemCategory category) {
    final all = _matches(groupId, category);
    return (count: all.length, top: all.firstOrNull?.item);
  }

  @override
  Future<TripPlan> smartPlan(String groupId) async {
    await _call();
    final found = _member(groupId);
    return planTrip(
      matches: _matches(groupId, null),
      days: found.settings.days,
      members: found.memberIds.length,
      priceLimit: found.settings.priceLimit,
      airport: found.settings.destination.location,
      currency: found.settings.currency,
    );
  }

  // Demo data

  void _seed() {
    final names = ['Maya', 'Noam', 'Lia'];
    final ids = [
      for (final name in names)
        _newAccount(name, '${name.toLowerCase()}@example.com').user.id,
    ];
    final start = DateTime.now().add(const Duration(days: 60));
    _groups[demoGroupId] = Group(
      id: demoGroupId,
      ownerId: ids.first,
      memberIds: ids,
      inviteCode: 'AMALFI24',
      settings: TripSettings(
        name: 'Amalfi Crew',
        destination: sampleDestinations.first,
        start: DateTime(start.year, start.month, start.day),
        end: DateTime(start.year, start.month, start.day + 4),
        priceLimit: 4000,
      ),
    );
    const likes = [
      ['h1', 'a1', 'a2', 'c1', 'r2', 'a6'],
      ['h1', 'h2', 'a1', 'a3', 'c1', 'r1'],
      ['h2', 'a1', 'a4', 'c2', 'r1', 'a17'],
    ];
    _swipes[demoGroupId] = {
      for (var i = 0; i < ids.length; i++)
        for (final item in likes[i]) (ids[i], item): true,
    };
  }

  // Once per account, so leaving the demo group sticks.
  void _joinDemoGroup() {
    final account = _session!;
    final demo = _groups[demoGroupId];
    if (account.sawDemo || demo == null) return;
    account.sawDemo = true;
    if (!demo.memberIds.contains(account.user.id)) {
      _put(demo, memberIds: [...demo.memberIds, account.user.id]);
    }
  }
}
