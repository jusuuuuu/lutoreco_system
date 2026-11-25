import 'package:flutter/material.dart';

/// LutoReco colors: Warm Terracotta, in light mode and dark mode.
/// Change a color here and the whole app changes.
///
/// Every color is a "getter", so it gives the light color or the dark color
/// depending on [isDark]. Use [setDark] to switch the mode.
class AppColors {
  AppColors._();

  /// true = dark mode
  static final ValueNotifier<bool> darkMode =
      ValueNotifier<bool>(false);

  static bool get isDark => darkMode.value;

  /// Notify the application when the theme changes.
  static void setDark(bool value) {
    darkMode.value = value;
  }

  // Terracotta: buttons, links, icons, selected items
  static Color get primary =>
      isDark ? const Color(0xFFD79078) : const Color(0xFFA9573D);

  // Text and icons that sit on top of the primary color
  static Color get onPrimary => isDark ? const Color(0xFF2B1810) : Colors.white;

  // Page color
  static Color get background =>
      isDark ? const Color(0xFF1C1715) : const Color(0xFFFAF4EE);

  // Cards, nav bar, login box
  static Color get surface => isDark ? const Color(0xFF272120) : Colors.white;

  // Main text
  static Color get text =>
      isDark ? const Color(0xFFF3E8DE) : const Color(0xFF3B2A25);

  // Softer text (hints, small notes)
  static Color get textSoft =>
      isDark ? const Color(0xFFC9B8A9) : const Color(0xFF6A554D);

  // Ingredient chips, selected nav pill
  static Color get chip =>
      isDark ? const Color(0xFF3A2F2A) : const Color(0xFFF0DDD0);

  // Card and input outlines
  static Color get border =>
      isDark ? const Color(0xFF433830) : const Color(0xFFE8D6C9);

  // Empty part of the match bar
  static Color get track =>
      isDark ? const Color(0xFF3A2F2A) : const Color(0xFFEEDFD3);

  // High match (70% and up)
  static Color get good =>
      isDark ? const Color(0xFF9CC47F) : const Color(0xFF5E7F55);

  // Lower match
  static Color get medium =>
      isDark ? const Color(0xFFE0B15A) : const Color(0xFF9C6B1E);

  // "You have" chips (soft green)
  static Color get goodSoft =>
      isDark ? const Color(0xFF2F3D2B) : const Color(0xFFE4ECDF);

  // "Missing" chips (soft gold)
  static Color get mediumSoft =>
      isDark ? const Color(0xFF42351F) : const Color(0xFFF5E8CF);

  // Error messages
  static Color get error =>
      isDark ? const Color(0xFFF2B8B5) : const Color(0xFFB3261E);

  // Loading skeleton shimmer colors
  static Color get shimmerBase =>
      isDark ? const Color(0xFF3A2F2A) : const Color(0xFFE8D6C9);

  static Color get shimmerHighlight =>
      isDark ? const Color(0xFF4A3D37) : const Color(0xFFFAF4EE);
}

/// Color for the match text and bar. [score] is from 0.0 to 1.0.
/// Green for 70% and up, brown-gold for 40-69%, soft brown for lower.
Color matchColor(double score) {
  if (score >= 0.7) return AppColors.good;
  if (score >= 0.4) return AppColors.medium;
  return AppColors.textSoft;
}

class AppTheme {
  AppTheme._();

  /// Keeps main.dart working if it still calls AppTheme.light
  static ThemeData get light => current;

  /// The theme for the current mode (light or dark).
  static ThemeData get current {
    final dark = AppColors.isDark;

    final scheme =
        ColorScheme.fromSeed(
          seedColor: const Color(0xFFA9573D),
          brightness: dark ? Brightness.dark : Brightness.light,
        ).copyWith(
          primary: AppColors.primary,
          onPrimary: AppColors.onPrimary,
          surface: AppColors.surface,
          onSurface: AppColors.text,
          onSurfaceVariant: AppColors.textSoft,
          outline: AppColors.border,
          secondaryContainer: AppColors.chip,
          onSecondaryContainer: AppColors.text,
          error: AppColors.error,
        );

    final base = ThemeData(useMaterial3: true, colorScheme: scheme);

    final inputBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide(color: AppColors.border),
    );

    return base.copyWith(
      scaffoldBackgroundColor: AppColors.background,
      textTheme: base.textTheme.apply(
        bodyColor: AppColors.text,
        displayColor: AppColors.text,
      ),

      // Top bar: terracotta in light mode, dark in dark mode
      appBarTheme: AppBarTheme(
        backgroundColor: dark ? AppColors.surface : AppColors.primary,
        foregroundColor: dark ? AppColors.text : Colors.white,
        elevation: 0,
        scrolledUnderElevation: 0,
      ),

      // Cards (dish cards, login box)
      cardTheme: CardThemeData(
        color: AppColors.surface,
        elevation: 2,
        shadowColor: dark ? const Color(0x66000000) : const Color(0x293B2A25),
        surfaceTintColor: Colors.transparent,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: AppColors.border),
        ),
      ),

      // Boxes that pop up (Add ingredient, Check ingredient, About)
      dialogTheme: DialogThemeData(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
      ),

      // Buttons
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.primary,
          foregroundColor: AppColors.onPrimary,
          minimumSize: const Size.fromHeight(44),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.primary,
          foregroundColor: AppColors.onPrimary,
          elevation: 0,
          minimumSize: const Size.fromHeight(44),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.primary,
          side: BorderSide(color: AppColors.primary),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(foregroundColor: AppColors.primary),
      ),

      // Text boxes (email, password)
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.surface,
        hintStyle: TextStyle(color: AppColors.textSoft),
        labelStyle: TextStyle(color: AppColors.textSoft),
        prefixIconColor: AppColors.textSoft,
        suffixIconColor: AppColors.textSoft,
        border: inputBorder,
        enabledBorder: inputBorder,
        focusedBorder: inputBorder.copyWith(
          borderSide: BorderSide(color: AppColors.primary, width: 2),
        ),
        errorBorder: inputBorder.copyWith(
          borderSide: BorderSide(color: AppColors.error),
        ),
        focusedErrorBorder: inputBorder.copyWith(
          borderSide: BorderSide(color: AppColors.error, width: 2),
        ),
      ),

      // Ingredient chips
      chipTheme: ChipThemeData(
        backgroundColor: AppColors.chip,
        labelStyle: TextStyle(color: AppColors.text),
        deleteIconColor: AppColors.textSoft,
        side: BorderSide.none,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
      ),

      // Bottom menu
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: AppColors.surface,
        indicatorColor: AppColors.chip,
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            color: selected ? AppColors.primary : AppColors.textSoft,
          );
        }),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return TextStyle(
            fontSize: 13,
            color: selected ? AppColors.primary : AppColors.textSoft,
          );
        }),
      ),

      // Loading circle and match bar
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: AppColors.primary,
        linearTrackColor: AppColors.track,
      ),

      dividerTheme: DividerThemeData(color: AppColors.border),

      // Message bar (snackbar): floating, rounded
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: dark ? AppColors.chip : AppColors.text,
        contentTextStyle: const TextStyle(color: Colors.white, fontSize: 14),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }
}
