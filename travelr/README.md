# Travelr

Group trip planning: swipe, match, Smart Plan. See [specs/](specs/initial-design.md).

The app runs on an in-memory stub (`lib/data/stub_backend.dart`), so data is lost on restart,
except who is signed in.

```
flutter run
flutter test
```

Sign in with any email and a password of 6+ characters, then SMS code `123456`.
New accounts join the demo group "Amalfi Crew".
The sample photos in `assets/stub/` are for testing; see [credits](assets/stub/CREDITS.md).

To connect Firebase, implement `Backend` (`lib/data/backend.dart`) and use it in `lib/main.dart`.
