import 'package:material_ui/material_ui.dart';

import '../models.dart';

/// Colors sampled from specs/appMainPages.jpeg.
abstract final class AppColors {
  static const page = Color(0xFFF7F7F7);
  static const surface = Color(0xFFFCFCFC);
  static const divider = Color(0xFFE6E7E9);
  static const ink = Color(0xFF1D1F23);
  static const muted = Color(0xFF63676E);
  static const coral = Color(0xFFF95F62);
  static const softCoral = Color(0xFFFCE5E1);
  static const softGrey = Color(0xFFEAEBED);
  static const teal = Color(0xFF26A095);

  /// Neutral sign-in accent, so nothing there reads as an error or a success.
  static const charcoal = Color(0xFF30353D);
  static const like = Color(0xFF2EB19C);

  /// Swipe floods, stronger than the category colors they cover.
  static const swipeYes = Color(0xFF12A150);
  static const swipeNo = Color(0xFFE02F35);
  static const slate = Color(0xFF6F7F9B);
  static const amber = Color(0xFFE09A3A);
  static const gradient = LinearGradient(
    colors: [Color(0xFFFB606F), Color(0xFFF98363)],
  );
}

Color categoryColor(ItemCategory category) => switch (category) {
  ItemCategory.hotel => AppColors.coral,
  ItemCategory.attraction => AppColors.teal,
  ItemCategory.restaurant => AppColors.amber,
  ItemCategory.car => AppColors.slate,
};

ThemeData buildTheme({Color accent = AppColors.coral}) {
  final scheme = ColorScheme.fromSeed(
    seedColor: accent,
    primary: accent,
    onPrimary: Colors.white,
    secondary: AppColors.teal,
    surface: AppColors.page,
    onSurface: AppColors.ink,
    onSurfaceVariant: AppColors.muted,
    outlineVariant: AppColors.divider,
  );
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
    scaffoldBackgroundColor: AppColors.page,
    appBarTheme: AppBarThemeData(
      backgroundColor: AppColors.page,
      surfaceTintColor: Colors.transparent,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: text.titleLarge!.copyWith(
        color: AppColors.ink,
        fontSize: 20,
        fontWeight: FontWeight.w700,
      ),
    ),
    cardTheme: CardThemeData(
      color: AppColors.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 2,
      shadowColor: Colors.black26,
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: AppColors.divider),
      ),
    ),
    dividerTheme: const DividerThemeData(
      color: AppColors.divider,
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
        foregroundColor: AppColors.ink,
        backgroundColor: AppColors.surface,
        side: const BorderSide(color: AppColors.divider),
      ),
    ),
    floatingActionButtonTheme: const FloatingActionButtonThemeData(
      backgroundColor: AppColors.coral,
      foregroundColor: Colors.white,
    ),
    chipTheme: ChipThemeData(
      backgroundColor: AppColors.surface,
      selectedColor: AppColors.softCoral,
      checkmarkColor: AppColors.coral,
      side: const BorderSide(color: AppColors.divider),
      shape: const StadiumBorder(),
    ),
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: accent,
      selectionHandleColor: accent,
      selectionColor: accent.withValues(alpha: 0.25),
    ),
    inputDecorationTheme: InputDecorationThemeData(
      filled: true,
      fillColor: AppColors.surface,
      border: border(AppColors.divider),
      enabledBorder: border(AppColors.divider),
      focusedBorder: border(accent, 2),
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
      gradient: AppColors.gradient,
      borderRadius: BorderRadius.circular(24),
      boxShadow: [
        BoxShadow(
          color: AppColors.coral.withValues(alpha: 0.25),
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
