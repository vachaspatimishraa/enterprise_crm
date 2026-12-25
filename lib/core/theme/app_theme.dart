import 'package:material_ui/material_ui.dart';

import 'theme_mode_controller.dart';

/// Centralized Enterprise CRM Theme definitions.
///
/// Supports multiple enterprise brand palettes (Lavender, Executive Navy,
/// Emerald Ops, Corporate Slate) and configurable UI density across Light and Dark modes.
class AppTheme {
  const AppTheme._();

  static const Color primaryLavender = Color(0xFF7C3AED);
  static const Color primaryDarkLavender = Color(0xFFA78BFA);

  static final ThemeData light = build(
    Brightness.light,
    brand: CrmBrandTheme.emerald,
    density: CrmUiDensity.standard,
  );

  static final ThemeData dark = build(
    Brightness.dark,
    brand: CrmBrandTheme.emerald,
    density: CrmUiDensity.standard,
  );

  /// Builds a refined Material 3 [ThemeData] for the given [brightness], [brand], and [density].
  static ThemeData build(
    Brightness brightness, {
    CrmBrandTheme brand = CrmBrandTheme.emerald,
    CrmUiDensity density = CrmUiDensity.standard,
  }) {
    final isDark = brightness == Brightness.dark;
    final accent = isDark ? brand.darkSeed : brand.lightSeed;
    final baseScheme = ColorScheme.fromSeed(
      seedColor: accent,
      brightness: brightness,
    );

    final ColorScheme colorScheme = isDark
        ? baseScheme.copyWith(
            primary: accent,
            onPrimary: Colors.black,
            primaryContainer: accent.withValues(alpha: 0.20),
            onPrimaryContainer: accent,
            secondary: accent,
            onSecondary: Colors.black,
            secondaryContainer: accent.withValues(alpha: 0.16),
            onSecondaryContainer: accent,
            surface: const Color(0xFF09090B),
            onSurface: const Color(0xFFFAFAFA),
            onSurfaceVariant: const Color(0xFFA1A1AA),
            surfaceContainerLowest: const Color(0xFF000000),
            surfaceContainerLow: const Color(0xFF111114),
            surfaceContainer: const Color(0xFF18181B),
            surfaceContainerHigh: const Color(0xFF27272A),
            surfaceContainerHighest: const Color(0xFF2E2E33),
            outline: const Color(0xFF3F3F46),
            outlineVariant: const Color(0xFF27272A),
          )
        : baseScheme.copyWith(
            primary: accent,
            onPrimary: Colors.white,
            primaryContainer: accent.withValues(alpha: 0.12),
            onPrimaryContainer: accent,
            secondary: accent,
            onSecondary: Colors.white,
            secondaryContainer: accent.withValues(alpha: 0.10),
            onSecondaryContainer: accent,
            surface: Colors.white,
            onSurface: const Color(0xFF09090B),
            onSurfaceVariant: const Color(0xFF52525B),
            surfaceContainerLowest: Colors.white,
            surfaceContainerLow: const Color(0xFFFAFAFA),
            surfaceContainer: const Color(0xFFF4F4F5),
            surfaceContainerHigh: const Color(0xFFE4E4E7),
            surfaceContainerHighest: const Color(0xFFE4E4E7),
            outline: const Color(0xFFD4D4D8),
            outlineVariant: const Color(0xFFE4E4E7),
          );
    final Color scaffoldBg = isDark ? Colors.black : Colors.white;

    final dataRowMin = switch (density) {
      CrmUiDensity.compact => 40.0,
      CrmUiDensity.standard => 48.0,
      CrmUiDensity.comfortable => 56.0,
    };
    final dataRowMax = dataRowMin + 14.0;

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      visualDensity: density.visualDensity,
      splashFactory: NoSplash.splashFactory,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: scaffoldBg,
      appBarTheme: AppBarTheme(
        backgroundColor: colorScheme.surface,
        foregroundColor: colorScheme.onSurface,
        elevation: 0,
        scrolledUnderElevation: 1,
        surfaceTintColor: Colors.transparent,
        titleTextStyle: TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.w700,
          color: colorScheme.onSurface,
          letterSpacing: -0.2,
        ),
      ),
      cardTheme: CardThemeData(
        color: colorScheme.surfaceContainerLowest,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: colorScheme.outlineVariant),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: isDark
            ? colorScheme.surfaceContainerLow
            : colorScheme.surfaceContainerLowest,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: colorScheme.outlineVariant),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: colorScheme.outlineVariant),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: colorScheme.primary, width: 1.6),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
          side: BorderSide(color: colorScheme.outlineVariant),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        ),
      ),
      chipTheme: ChipThemeData(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: colorScheme.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
        ),
      ),
      dataTableTheme: DataTableThemeData(
        dataRowMinHeight: dataRowMin,
        dataRowMaxHeight: dataRowMax,
        headingRowHeight: dataRowMin,
        dividerThickness: 0.7,
        headingTextStyle: TextStyle(
          fontWeight: FontWeight.w700,
          fontSize: 13,
          color: colorScheme.onSurface,
        ),
      ),
      dividerTheme: DividerThemeData(
        color: colorScheme.outlineVariant,
        thickness: 1,
      ),
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: FadeUpwardsPageTransitionsBuilder(),
          TargetPlatform.iOS: FadeUpwardsPageTransitionsBuilder(),
          TargetPlatform.macOS: FadeUpwardsPageTransitionsBuilder(),
          TargetPlatform.windows: FadeUpwardsPageTransitionsBuilder(),
          TargetPlatform.linux: FadeUpwardsPageTransitionsBuilder(),
          TargetPlatform.fuchsia: FadeUpwardsPageTransitionsBuilder(),
        },
      ),
    );
  }
}
