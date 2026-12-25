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
enum AuthStep { signedOut, verifyEmail, enrollPhone, enterCode, signedIn }

/// Everything the app needs from a server.
///
/// Getters read the locally cached state and listeners are told when it changes,
/// which is how Firestore snapshot listeners behave. Writes are asynchronous and
/// throw [BackendException] when refused.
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
  Future<void> savePreferences(Set<String> preferences);

  List<Destination> get destinations;

  /// What a user can say they like, by the kind of item it describes.
  Map<ItemCategory, List<String>> get preferenceOptions;

  List<Group> get myGroups;

  /// Null if the group is gone or the user is not a member.
  Group? group(String groupId);
  List<AppUser> members(String groupId);

  Future<String> createGroup(TripSettings settings);
  Future<void> updateGroup(String groupId, TripSettings settings);
  Future<void> deleteGroup(String groupId);
  Future<void> exitGroup(String groupId);
  Future<void> transferOwnership(String groupId, String userId);
  Future<void> joinGroup(String inviteCode);
  Future<void> addDemoMember(String groupId);

  /// Items the user has not swiped yet, preferred ones first. No [categories]
  /// means all of them.
  List<Item> deck(String groupId, {Set<ItemCategory> categories = const {}});
  Future<void> swipe(String groupId, String itemId, {required bool liked});
  bool canUndo(String groupId);
  Future<void> undoSwipe(String groupId);

  /// Sorted by yes votes, then rating.
  Future<List<ItemMatch>> matches(
    String groupId, {
    ItemCategory? category,
    int offset = 0,
    int limit = 20,
  });
  ({int count, Item? top}) matchSummary(String groupId, ItemCategory category);

  Future<TripPlan> smartPlan(String groupId);
}
