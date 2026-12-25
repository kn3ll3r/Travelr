/// Extras only a stand-in backend offers. Screens show them when they are
/// there, so a real server never has to provide them.
abstract interface class DemoTools {
  /// Tells the tester which SMS code to type.
  String get codeHint;

  /// Adds a made-up member with votes of their own.
  Future<void> addDemoMember(String groupId);
}
