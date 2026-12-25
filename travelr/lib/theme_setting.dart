import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Whether to use dark mode, remembered on this device.
class ThemeSetting extends ValueNotifier<ThemeMode> {
  /// Follows the device unless told otherwise.
  ThemeSetting([super.mode = ThemeMode.system]);

  static const _key = 'theme_mode';

  static Future<ThemeSetting> load() async {
    final saved = (await SharedPreferences.getInstance()).getString(_key);
    return ThemeSetting(
      ThemeMode.values.asNameMap()[saved] ?? ThemeMode.system,
    );
  }

  Future<void> choose(ThemeMode mode) async {
    value = mode;
    await (await SharedPreferences.getInstance()).setString(_key, mode.name);
  }
}
