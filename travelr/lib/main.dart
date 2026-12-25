import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'data/stub_backend.dart';

void main() {
  // Swap in a Firebase implementation of Backend once the database is running.
  runApp(TravelrApp(backend: StubBackend()));
}
