import 'package:material_ui/material_ui.dart';

import '../models.dart';

/// Fixed colors. Those that depend on light or dark mode come from
/// [ThemeColors], including the red.
abstract final class AppColors {
  static const coral = Color(0xFFF95F62);

  /// Coral for dark mode, where the full one glares.
  static const mutedCoral = Color(0xFFBF6A6B);
  static const teal = Color(0xFF26A095);

  static const like = Color(0xFF2EB19C);

  /// Swipe tints.
  static const swipeYes = Color(0xFF12A150);
  static const slate = Color(0xFF6F7F9B);
  static const amber = Color(0xFFE09A3A);
}

extension ThemeColors on BuildContext {
  /// The roles [buildTheme] fills in: `surface` is the page and
  /// `surfaceContainerLow` a card, `onSurfaceVariant` is quiet text,
  /// `outlineVariant` a divider, and `primaryContainer` a soft accent fill.
  ColorScheme get colors => Theme.of(this).colorScheme;

  bool get isDark => Theme.of(this).brightness == Brightness.dark;

  LinearGradient get accentGradient => LinearGradient(
    colors: isDark
        ? const [Color(0xFFBC636B), Color(0xFFBE7B67)]
        : const [Color(0xFFFB606F), Color(0xFFF98363)],
  );

  /// The tint for a "no" swipe.
  Color get swipeNo => Color(isDark ? 0xFFA8484C : 0xFFE02F35);

  Color categoryColor(ItemCategory category) => switch (category) {
    ItemCategory.hotel => colors.primary,
    ItemCategory.attraction => AppColors.teal,
    ItemCategory.restaurant => AppColors.amber,
    ItemCategory.car => AppColors.slate,
  };
}

ColorScheme _scheme(Brightness brightness, Color accent, Color onAccent) {
  final dark = brightness == Brightness.dark;
  Color pick(int light, int night) => Color(dark ? night : light);
  return ColorScheme.fromSeed(
    seedColor: accent,
    brightness: brightness,
    primary: accent,
    onPrimary: onAccent,
    primaryContainer: pick(0xFFFCE5E1, 0xFF3E2C2D),
    secondary: AppColors.teal,
    surface: pick(0xFFF7F7F7, 0xFF121417),
    surfaceContainerLow: pick(0xFFFCFCFC, 0xFF1C1F24),
    surfaceContainerHigh: pick(0xFFEAEBED, 0xFF2A2E34),
    onSurface: pick(0xFF1D1F23, 0xFFECEDEF),
    onSurfaceVariant: pick(0xFF63676E, 0xFFA6ABB3),
    outlineVariant: pick(0xFFE6E7E9, 0xFF30343A),
  );
}

ThemeData buildTheme(Brightness brightness) => _theme(
  _scheme(
    brightness,
    brightness == Brightness.dark ? AppColors.mutedCoral : AppColors.coral,
    Colors.white,
  ),
);

/// Sign-in uses a neutral accent, so nothing there reads as an error or a
/// success.
ThemeData buildSignInTheme(Brightness brightness) => _theme(
  brightness == Brightness.dark
      ? _scheme(brightness, const Color(0xFFDADDE2), const Color(0xFF1D1F23))
      : _scheme(brightness, const Color(0xFF30353D), Colors.white),
);

ThemeData _theme(ColorScheme scheme) {
  const buttonSize = Size(64, 48);
  // Start from the default text styles, which carry the platform's font.
  final text = ThemeData(colorScheme: scheme).textTheme;
  final buttonText = text.labelLarge!.copyWith(
    fontSize: 15,
    fontWeight: FontWeight.w600,
  );
  OutlineInputBorder border(Color color, [double width = 1]) =>
      OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: color, width: width),
      );
  return ThemeData(
    colorScheme: scheme,
    scaffoldBackgroundColor: scheme.surface,
    appBarTheme: AppBarThemeData(
      backgroundColor: scheme.surface,
      surfaceTintColor: Colors.transparent,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: text.titleLarge!.copyWith(
        color: scheme.onSurface,
        fontSize: 20,
        fontWeight: FontWeight.w700,
      ),
    ),
    cardTheme: CardThemeData(
      color: scheme.surfaceContainerLow,
      surfaceTintColor: Colors.transparent,
      elevation: 2,
      shadowColor: Colors.black26,
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: scheme.outlineVariant),
      ),
    ),
    dividerTheme: DividerThemeData(
      color: scheme.outlineVariant,
      thickness: 1,
      space: 1,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: buttonSize,
        textStyle: buttonText,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: buttonSize,
        textStyle: buttonText,
        foregroundColor: scheme.onSurface,
        backgroundColor: scheme.surfaceContainerLow,
        side: BorderSide(color: scheme.outlineVariant),
      ),
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: scheme.primary,
      foregroundColor: Colors.white,
    ),
    chipTheme: ChipThemeData(
      backgroundColor: scheme.surfaceContainerLow,
      selectedColor: scheme.primaryContainer,
      checkmarkColor: scheme.primary,
      side: BorderSide(color: scheme.outlineVariant),
      shape: const StadiumBorder(),
    ),
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: scheme.primary,
      selectionHandleColor: scheme.primary,
      selectionColor: scheme.primary.withValues(alpha: 0.25),
    ),
    inputDecorationTheme: InputDecorationThemeData(
      filled: true,
      fillColor: scheme.surfaceContainerLow,
      border: border(scheme.outlineVariant),
      enabledBorder: border(scheme.outlineVariant),
      focusedBorder: border(scheme.primary, 2),
    ),
  );
}

/// The coral gradient button used for the main action and the selected tab.
class GradientPill extends StatelessWidget {
  const GradientPill({
    super.key,
    required this.label,
    required this.onTap,
    this.icon,
  });

  final String label;
  final IconData? icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      gradient: context.accentGradient,
      borderRadius: BorderRadius.circular(24),
      boxShadow: [
        BoxShadow(
          color: context.colors.primary.withValues(alpha: 0.25),
          blurRadius: 6,
          offset: const Offset(0, 2),
        ),
      ],
    ),
    child: Material(
      type: MaterialType.transparency,
      child: InkWell(
        borderRadius: BorderRadius.circular(24),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 6,
            children: [
              if (icon != null) Icon(icon, size: 16, color: Colors.white),
              Text(
                label,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
