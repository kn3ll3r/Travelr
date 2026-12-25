import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'data/stub_backend.dart';
import 'theme_setting.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Loaded first, so the app never flashes the wrong theme or the sign-in page.
  final theme = await ThemeSetting.load();
  final backend = await StubBackend.open();
  // Swap in a Firebase implementation of Backend once the database is running.
  runApp(TravelrApp(backend: backend, theme: theme));
}
