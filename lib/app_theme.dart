import 'package:flutter/material.dart';

/// LutoReco colors: Warm Terracotta, in light mode and dark mode.
/// Change a color here and the whole app changes.
///
/// Every color is a "getter", so it gives the light color or the dark color
/// depending on [isDark]. Use [setDark] to switch the mode.
class AppColors {
  AppColors._();

  static const _light = _Palette(false);
  static const _dark = _Palette(true);

  static const transitionDuration = Duration(milliseconds: 300);

  static double? _transitionProgress;

  static double get transitionProgress =>
      _transitionProgress ?? (isDark ? 1.0 : 0.0);

  static Color blendColors(Color light, Color dark) =>
      Color.lerp(light, dark, transitionProgress)!;

  /// true = dark mode
  static final ValueNotifier<bool> darkMode = ValueNotifier<bool>(false);

  static bool get isDark => darkMode.value;

  /// Notify the application when the theme changes.
  static void setDark(bool value) {
    darkMode.value = value;
  }

  // Terracotta: buttons, links, icons, selected items
  static Color get primary => blendColors(_light.primary, _dark.primary);

  // Text and icons that sit on top of the primary color
  static Color get onPrimary => blendColors(_light.onPrimary, _dark.onPrimary);

  // Page color
  static Color get background =>
      blendColors(_light.background, _dark.background);

  // Cards, nav bar, login box
  static Color get surface => blendColors(_light.surface, _dark.surface);

  // Main text
  static Color get text => blendColors(_light.text, _dark.text);

  // Softer text (hints, small notes)
  static Color get textSoft => blendColors(_light.textSoft, _dark.textSoft);

  // Ingredient chips, selected nav pill
  static Color get chip => blendColors(_light.chip, _dark.chip);

  // Card and input outlines
  static Color get border => blendColors(_light.border, _dark.border);

  // Empty part of the match bar
  static Color get track => blendColors(_light.track, _dark.track);

  // High match (70% and up)
  static Color get good => blendColors(_light.good, _dark.good);

  // Lower match
  static Color get medium => blendColors(_light.medium, _dark.medium);

  // "You have" chips (soft green)
  static Color get goodSoft => blendColors(_light.goodSoft, _dark.goodSoft);

  // "Missing" chips (soft gold)
  static Color get mediumSoft =>
      blendColors(_light.mediumSoft, _dark.mediumSoft);

  // Error messages
  static Color get error => blendColors(_light.error, _dark.error);

  // Loading skeleton shimmer colors
  static Color get shimmerBase =>
      blendColors(_light.shimmerBase, _dark.shimmerBase);

  static Color get shimmerHighlight =>
      blendColors(_light.shimmerHighlight, _dark.shimmerHighlight);
}

class _Palette {
  final bool dark;

  const _Palette(this.dark);

  Color get primary => dark ? const Color(0xFFD79078) : const Color(0xFFA9573D);
  Color get onPrimary => dark ? const Color(0xFF2B1810) : Colors.white;
  Color get background =>
      dark ? const Color(0xFF1C1715) : const Color(0xFFFAF4EE);
  Color get surface => dark ? const Color(0xFF272120) : Colors.white;
  Color get text => dark ? const Color(0xFFF3E8DE) : const Color(0xFF3B2A25);
  Color get textSoft =>
      dark ? const Color(0xFFC9B8A9) : const Color(0xFF6A554D);
  Color get chip => dark ? const Color(0xFF3A2F2A) : const Color(0xFFF0DDD0);
  Color get border => dark ? const Color(0xFF433830) : const Color(0xFFE8D6C9);
  Color get track => dark ? const Color(0xFF3A2F2A) : const Color(0xFFEEDFD3);
  Color get good => dark ? const Color(0xFF9CC47F) : const Color(0xFF5E7F55);
  Color get medium => dark ? const Color(0xFFE0B15A) : const Color(0xFF9C6B1E);
  Color get goodSoft =>
      dark ? const Color(0xFF2F3D2B) : const Color(0xFFE4ECDF);
  Color get mediumSoft =>
      dark ? const Color(0xFF42351F) : const Color(0xFFF5E8CF);
  Color get error => dark ? const Color(0xFFF2B8B5) : const Color(0xFFB3261E);
  Color get shimmerBase =>
      dark ? const Color(0xFF3A2F2A) : const Color(0xFFE8D6C9);
  Color get shimmerHighlight =>
      dark ? const Color(0xFF4A3D37) : const Color(0xFFFAF4EE);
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
  static final _lightTheme = _build(false);
  static final _darkTheme = _build(true);

  static ThemeData get current {
    final progress = AppColors.transitionProgress;

    if (progress <= 0.0) return _lightTheme;
    if (progress >= 1.0) return _darkTheme;

    return ThemeData.lerp(_lightTheme, _darkTheme, progress);
  }

  static ThemeData _build(bool dark) {
    final palette = dark ? AppColors._dark : AppColors._light;

    final scheme =
        ColorScheme.fromSeed(
          seedColor: const Color(0xFFA9573D),
          brightness: dark ? Brightness.dark : Brightness.light,
        ).copyWith(
          primary: palette.primary,
          onPrimary: palette.onPrimary,
          surface: palette.surface,
          onSurface: palette.text,
          onSurfaceVariant: palette.textSoft,
          outline: palette.border,
          secondaryContainer: palette.chip,
          onSecondaryContainer: palette.text,
          error: palette.error,
        );

    final base = ThemeData(useMaterial3: true, colorScheme: scheme);

    final inputBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide(color: palette.border),
    );

    return base.copyWith(
      scaffoldBackgroundColor: palette.background,
      textTheme: base.textTheme.apply(
        bodyColor: palette.text,
        displayColor: palette.text,
      ),

      // Top bar: terracotta in light mode, dark in dark mode
      appBarTheme: AppBarTheme(
        backgroundColor: dark ? palette.surface : palette.primary,
        foregroundColor: dark ? palette.text : Colors.white,
        elevation: 0,
        scrolledUnderElevation: 0,
      ),

      // Cards (dish cards, login box)
      cardTheme: CardThemeData(
        color: palette.surface,
        elevation: 2,
        shadowColor: dark ? const Color(0x66000000) : const Color(0x293B2A25),
        surfaceTintColor: Colors.transparent,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: palette.border),
        ),
      ),

      // Boxes that pop up (Add ingredient, Check ingredient, About)
      dialogTheme: DialogThemeData(
        backgroundColor: palette.surface,
        surfaceTintColor: Colors.transparent,
      ),

      // Buttons
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: palette.primary,
          foregroundColor: palette.onPrimary,
          minimumSize: const Size.fromHeight(44),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: palette.primary,
          foregroundColor: palette.onPrimary,
          elevation: 0,
          minimumSize: const Size.fromHeight(44),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: palette.primary,
          side: BorderSide(color: palette.primary),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(foregroundColor: palette.primary),
      ),

      // Text boxes (email, password)
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: palette.surface,
        hintStyle: TextStyle(color: palette.textSoft),
        labelStyle: TextStyle(color: palette.textSoft),
        prefixIconColor: palette.textSoft,
        suffixIconColor: palette.textSoft,
        border: inputBorder,
        enabledBorder: inputBorder,
        focusedBorder: inputBorder.copyWith(
          borderSide: BorderSide(color: palette.primary, width: 2),
        ),
        errorBorder: inputBorder.copyWith(
          borderSide: BorderSide(color: palette.error),
        ),
        focusedErrorBorder: inputBorder.copyWith(
          borderSide: BorderSide(color: palette.error, width: 2),
        ),
      ),

      // Ingredient chips
      chipTheme: ChipThemeData(
        backgroundColor: palette.chip,
        labelStyle: TextStyle(color: palette.text),
        deleteIconColor: palette.textSoft,
        side: BorderSide.none,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
      ),

      // Bottom menu
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: palette.surface,
        indicatorColor: palette.chip,
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            color: selected ? palette.primary : palette.textSoft,
          );
        }),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return TextStyle(
            fontSize: 13,
            color: selected ? palette.primary : palette.textSoft,
          );
        }),
      ),

      // Loading circle and match bar
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: palette.primary,
        linearTrackColor: palette.track,
      ),

      dividerTheme: DividerThemeData(color: palette.border),

      // Message bar (snackbar): floating, rounded
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: dark ? palette.chip : palette.text,
        contentTextStyle: const TextStyle(color: Colors.white, fontSize: 14),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }
}

/// Drives both custom colors and Flutter ThemeData
/// using the same animation progress.
class AppThemeTransition extends StatefulWidget {
  final Widget Function(BuildContext, bool) builder;

  const AppThemeTransition({super.key, required this.builder});

  @override
  State<AppThemeTransition> createState() => _AppThemeTransitionState();
}

class _AppThemeTransitionState extends State<AppThemeTransition> {
  @override
  void dispose() {
    AppColors._transitionProgress = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: AppColors.darkMode,
      builder: (context, dark, child) {
        return TweenAnimationBuilder<double>(
          tween: Tween<double>(end: dark ? 1.0 : 0.0),
          duration: AppColors.transitionDuration,
          curve: Curves.easeInOutCubic,
          builder: (context, progress, child) {
            AppColors._transitionProgress = progress;

            return widget.builder(context, progress >= 0.5);
          },
        );
      },
    );
  }
}
