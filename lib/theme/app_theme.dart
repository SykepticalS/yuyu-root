import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// The product palette. Context getters below react to live theme changes.
class AppColors {
  AppColors._();

  static const _lPrimary = Color(0xFF436B18);
  static const _lPrimaryDark = Color(0xFF365A10);
  static const _lPrimaryLight = Color(0xFFE6F2D6);
  static const _lSecondary = Color(0xFF477B78);
  static const _lSecondaryDark = Color(0xFF2F625F);
  static const _lBackground = Color(0xFFF5F7F2);
  static const _lSurface = Color(0xFFFFFFFF);
  static const _lOnSurface = Color(0xFF17201A);
  static const _lOnSurfaceVar = Color(0xFF667166);
  static const _lOutline = Color(0xFFDCE2D5);
  static const _lError = Color(0xFFB23E3D);
  static const _lWarning = Color(0xFF966411);
  static const _lSuccess = Color(0xFF38763E);
  static const _lSurfaceVar = Color(0xFFEEF2E8);
  static const _lCardBorder = Color(0xFFE1E7DA);

  static const gradientStart = Color(0xFF243B20);
  static const gradientMid = Color(0xFF1B2925);
  static const gradientEnd = Color(0xFF171D23);
  static const gradientAccent = Color(0xFFC1F36B);

  // Retained for callers that do not have a BuildContext.
  static bool _isDark = false;
  static void setThemeBrightness(Brightness value) =>
      _isDark = value == Brightness.dark;
  static Color get primary => _isDark ? DarkColors.primary : _lPrimary;
  static Color get primaryDark =>
      _isDark ? DarkColors.primaryDark : _lPrimaryDark;
  static Color get primaryLight =>
      _isDark ? DarkColors.primaryLight : _lPrimaryLight;
  static Color get secondary => _isDark ? DarkColors.secondary : _lSecondary;
  static Color get secondaryDark =>
      _isDark ? DarkColors.secondaryDark : _lSecondaryDark;
  static Color get background => _isDark ? DarkColors.background : _lBackground;
  static Color get surface => _isDark ? DarkColors.surface : _lSurface;
  static Color get onSurface => _isDark ? DarkColors.onSurface : _lOnSurface;
  static Color get onSurfaceVariant =>
      _isDark ? DarkColors.onSurfaceVariant : _lOnSurfaceVar;
  static Color get outline => _isDark ? DarkColors.outline : _lOutline;
  static Color get error => _isDark ? DarkColors.error : _lError;
  static Color get warning => _isDark ? DarkColors.warning : _lWarning;
  static Color get success => _isDark ? DarkColors.success : _lSuccess;
  static Color get surfaceVariant =>
      _isDark ? DarkColors.surfaceVariant : _lSurfaceVar;
  static Color get cardBorder => _isDark ? DarkColors.cardBorder : _lCardBorder;
}

class DarkColors {
  DarkColors._();
  static const primary = Color(0xFFC1F36B);
  static const primaryDark = Color(0xFFB0E65C);
  static const primaryLight = Color(0xFFE1FFAD);
  static const secondary = Color(0xFF83C9C3);
  static const secondaryDark = Color(0xFF5FACA5);
  static const background = Color(0xFF0D1115);
  static const surface = Color(0xFF171D23);
  static const onSurface = Color(0xFFF3F6ED);
  static const onSurfaceVariant = Color(0xFF9CA8AC);
  static const outline = Color(0xFF2B343C);
  static const error = Color(0xFFFF9290);
  static const warning = Color(0xFFEDC879);
  static const success = Color(0xFFA9DB79);
  static const surfaceVariant = Color(0xFF202830);
  static const cardBorder = Color(0xFF2A343B);
}

/// Motion only follows an interaction or a running operation; never an idle loop.
abstract final class AppMotion {
  static Duration duration(BuildContext context, [int milliseconds = 200]) =>
      MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : Duration(milliseconds: milliseconds);
}

ThemeData buildAppTheme() => _buildTheme(false);
ThemeData buildDarkTheme() => _buildTheme(true);

ThemeData _buildTheme(bool dark) {
  final surface = dark ? DarkColors.surface : AppColors._lSurface;
  final background = dark ? DarkColors.background : AppColors._lBackground;
  final foreground = dark ? DarkColors.onSurface : AppColors._lOnSurface;
  final muted = dark ? DarkColors.onSurfaceVariant : AppColors._lOnSurfaceVar;
  final outline = dark ? DarkColors.outline : AppColors._lOutline;
  final primary = dark ? DarkColors.primary : AppColors._lPrimary;
  final variant = dark ? DarkColors.surfaceVariant : AppColors._lSurfaceVar;
  final brightness = dark ? Brightness.dark : Brightness.light;
  final scheme =
      ColorScheme.fromSeed(seedColor: primary, brightness: brightness).copyWith(
    primary: primary,
    onPrimary: dark ? DarkColors.background : Colors.white,
    primaryContainer: dark ? const Color(0xFF293A1B) : const Color(0xFFE6F2D6),
    onPrimaryContainer:
        dark ? DarkColors.primaryLight : AppColors._lPrimaryDark,
    secondary: dark ? DarkColors.secondary : AppColors._lSecondary,
    onSecondary: dark ? DarkColors.background : Colors.white,
    secondaryContainer:
        dark ? const Color(0xFF203A39) : const Color(0xFFE1EFEC),
    onSecondaryContainer:
        dark ? DarkColors.secondary : AppColors._lSecondaryDark,
    tertiary: dark ? DarkColors.warning : AppColors._lWarning,
    surface: surface,
    onSurface: foreground,
    onSurfaceVariant: muted,
    surfaceContainerLowest: background,
    surfaceContainerLow: surface,
    surfaceContainer: surface,
    surfaceContainerHigh: variant,
    surfaceContainerHighest: variant,
    outline: outline,
    outlineVariant: outline,
    error: dark ? DarkColors.error : AppColors._lError,
    onError: dark ? DarkColors.background : Colors.white,
    surfaceTint: Colors.transparent,
  );
  final base = ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: scheme,
    fontFamily: 'Manrope',
    scaffoldBackgroundColor: background,
    visualDensity: VisualDensity.standard,
    materialTapTargetSize: MaterialTapTargetSize.padded,
  );
  final text = base.textTheme
      .copyWith(
        headlineLarge: TextStyle(
            fontSize: 34,
            fontWeight: FontWeight.w800,
            height: 1.12,
            letterSpacing: -1.3,
            color: foreground),
        headlineMedium: TextStyle(
            fontSize: 29,
            fontWeight: FontWeight.w800,
            height: 1.15,
            letterSpacing: -1,
            color: foreground),
        headlineSmall: TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.w800,
            height: 1.2,
            letterSpacing: -.7,
            color: foreground),
        titleLarge: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w700,
            height: 1.25,
            letterSpacing: -.4,
            color: foreground),
        titleMedium: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            height: 1.3,
            color: foreground),
        titleSmall: TextStyle(
            fontSize: 14, fontWeight: FontWeight.w700, color: foreground),
        bodyLarge: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w500,
            height: 1.5,
            color: foreground),
        bodyMedium: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w500,
            height: 1.5,
            color: foreground),
        bodySmall: TextStyle(fontSize: 12, height: 1.45, color: muted),
        labelLarge: TextStyle(
            fontSize: 14, fontWeight: FontWeight.w700, color: foreground),
        labelMedium: TextStyle(
            fontSize: 12, fontWeight: FontWeight.w700, color: foreground),
        labelSmall: TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w700,
            letterSpacing: .8,
            color: muted),
      )
      .apply(fontFamily: 'Manrope');
  return base.copyWith(
    textTheme: text,
    primaryTextTheme: text,
    appBarTheme: AppBarTheme(
      backgroundColor: background,
      foregroundColor: foreground,
      elevation: 0,
      scrolledUnderElevation: 0,
      surfaceTintColor: Colors.transparent,
      centerTitle: false,
      titleTextStyle: text.titleLarge,
      systemOverlayStyle: SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: dark ? Brightness.light : Brightness.dark,
        statusBarBrightness: brightness,
        systemNavigationBarColor: background,
        systemNavigationBarIconBrightness:
            dark ? Brightness.light : Brightness.dark,
      ),
    ),
    cardTheme: CardThemeData(
      color: surface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: BorderSide(color: outline),
      ),
    ),
    dividerTheme: DividerThemeData(color: outline, thickness: 1, space: 1),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: surface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      height: 76,
      indicatorColor: primary,
      indicatorShape:
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      iconTheme: WidgetStateProperty.resolveWith((states) => IconThemeData(
            size: 23,
            color: states.contains(WidgetState.selected)
                ? scheme.onPrimary
                : muted,
          )),
      labelTextStyle: WidgetStateProperty.resolveWith((states) => TextStyle(
            fontFamily: 'Manrope',
            fontSize: 10,
            fontWeight: states.contains(WidgetState.selected)
                ? FontWeight.w800
                : FontWeight.w600,
            color: states.contains(WidgetState.selected) ? foreground : muted,
          )),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: surface,
      hintStyle: text.bodyMedium?.copyWith(color: muted),
      contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      prefixIconColor: muted,
      suffixIconColor: muted,
      border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: BorderSide(color: outline)),
      enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: BorderSide(color: outline)),
      focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: BorderSide(color: primary, width: 1.4)),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: surface,
      selectedColor: scheme.primaryContainer,
      secondarySelectedColor: scheme.primaryContainer,
      side: BorderSide(color: outline),
      checkmarkColor: primary,
      labelStyle: text.labelMedium,
      secondaryLabelStyle:
          text.labelMedium?.copyWith(color: scheme.onPrimaryContainer),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
    ),
    filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
      minimumSize: const Size(44, 48),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
      textStyle: text.labelLarge,
    )),
    outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
      minimumSize: const Size(44, 48),
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      side: BorderSide(color: outline),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
      textStyle: text.labelLarge,
    )),
    textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
      minimumSize: const Size(44, 44),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      textStyle: text.labelLarge,
    )),
    iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(minimumSize: const Size(44, 44))),
    progressIndicatorTheme:
        ProgressIndicatorThemeData(color: primary, linearTrackColor: variant),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: dark ? const Color(0xFF29333B) : const Color(0xFF23351E),
      contentTextStyle:
          text.bodyMedium?.copyWith(color: const Color(0xFFF3F6ED)),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
      titleTextStyle: text.titleLarge,
      contentTextStyle: text.bodyMedium,
    ),
    textSelectionTheme: TextSelectionThemeData(
        cursorColor: primary,
        selectionColor: primary.withValues(alpha: .25),
        selectionHandleColor: primary),
  );
}

extension AppColorsX on BuildContext {
  bool get _isDark => Theme.of(this).brightness == Brightness.dark;
  Color get appSurface => _isDark ? DarkColors.surface : AppColors._lSurface;
  Color get appBackground =>
      _isDark ? DarkColors.background : AppColors._lBackground;
  Color get appOnSurface =>
      _isDark ? DarkColors.onSurface : AppColors._lOnSurface;
  Color get appOnSurfaceVariant =>
      _isDark ? DarkColors.onSurfaceVariant : AppColors._lOnSurfaceVar;
  Color get appSurfaceVariant =>
      _isDark ? DarkColors.surfaceVariant : AppColors._lSurfaceVar;
  Color get appCardBorder =>
      _isDark ? DarkColors.cardBorder : AppColors._lCardBorder;
  Color get appPrimary => _isDark ? DarkColors.primary : AppColors._lPrimary;
  Color get appPrimaryDark =>
      _isDark ? DarkColors.primaryDark : AppColors._lPrimaryDark;
  Color get appPrimaryLight =>
      _isDark ? DarkColors.primaryLight : AppColors._lPrimaryLight;
  Color get appSecondary =>
      _isDark ? DarkColors.secondary : AppColors._lSecondary;
  Color get appSecondaryDark =>
      _isDark ? DarkColors.secondaryDark : AppColors._lSecondaryDark;
  Color get appError => _isDark ? DarkColors.error : AppColors._lError;
  Color get appWarning => _isDark ? DarkColors.warning : AppColors._lWarning;
  Color get appSuccess => _isDark ? DarkColors.success : AppColors._lSuccess;
  Color get appOutline => _isDark ? DarkColors.outline : AppColors._lOutline;
}
