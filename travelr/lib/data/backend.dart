import 'package:flutter/foundation.dart';

import '../models.dart';

/// A refusal the user should see, such as a wrong code or a missing permission.
class BackendException implements Exception {
  const BackendException(this.message);
  final String message;

  @override
  String toString() => message;
}

/// Where the user is in the two-factor sign-in.
///
/// [loading] lasts until the saved session has been checked.
enum AuthStep {
  loading,
  signedOut,
  verifyEmail,
  enrollPhone,
  enterCode,
  signedIn,
}

/// The cards fetched so far.
class Deck {
  const Deck(this.items, {required this.hasMore});
  final List<Item> items;

  /// Whether [Backend.loadDeck] would bring more.
  final bool hasMore;
}

class MatchPage {
  const MatchPage(this.matches, {this.next});
  final List<ItemMatch> matches;

  /// Pass to [Backend.matches] for the page after this one. Null at the end.
  final Object? next;
}

/// Everything the app needs from a server.
///
/// Getters read the locally cached state and listeners are told when it changes,
/// which is how Firestore snapshot listeners behave. A null means it has not
/// arrived yet, unless noted otherwise. Methods are asynchronous and throw
/// [BackendException] when refused; any other exception is shown to the user as
/// a connection problem.
abstract class Backend extends ChangeNotifier {
  AuthStep get authStep;

  /// Null until both factors have passed.
  AppUser? get currentUser;

  Future<void> register(String name, String email, String password);
  Future<void> signIn(String email, String password);
  Future<void> signInWithProvider(String provider);
  Future<void> confirmEmail();
  Future<void> enrollPhone(String phone);
  Future<void> submitCode(String code);
  Future<void> signOut();
  Future<void> deleteAccount();

  /// Starts the deck over, since the order depends on them.
  Future<void> savePreferences(Set<String> preferences);

  /// Empty until it has arrived.
  List<Destination> get destinations;

  /// What a user can say they like, by the kind of item it describes. Matched
  /// against [Item.tags]. Empty until it has arrived.
  Map<ItemCategory, List<String>> get preferenceOptions;

  List<Group>? get myGroups;

  /// Null if the group is gone or the user is not a member.
  Group? group(String groupId);
  List<Member> members(String groupId);

  Future<String> createGroup(TripSettings settings);

  /// Starts the deck over, since prices depend on the dates.
  Future<void> updateGroup(String groupId, TripSettings settings);
  Future<void> deleteGroup(String groupId);
  Future<void> exitGroup(String groupId);
  Future<void> transferOwnership(String groupId, String userId);
  Future<void> joinGroup(String inviteCode);

  /// Fetched items the user has not swiped yet, preferred ones first. New
  /// batches go to the end, so the top card stays put. No [categories] means
  /// all of them.
  Deck deck(String groupId, {Set<ItemCategory> categories = const {}});

  /// Fetches the next batch into [deck].
  Future<void> loadDeck(
    String groupId, {
    Set<ItemCategory> categories = const {},
  });

  /// The item has left [deck] by the time this completes.
  Future<void> swipe(String groupId, String itemId, {required bool liked});
  bool canUndo(String groupId);
  Future<void> undoSwipe(String groupId);

  /// Sorted by yes votes, then rating.
  Future<MatchPage> matches(
    String groupId, {
    ItemCategory? category,
    Object? after,
    int limit = 20,
  });
  ({int count, Item? top})? matchSummary(String groupId, ItemCategory category);

  Future<TripPlan> smartPlan(String groupId);
}
