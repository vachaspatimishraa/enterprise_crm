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
    brand: CrmBrandTheme.lavender,
    density: CrmUiDensity.standard,
  );

  static final ThemeData dark = build(
    Brightness.dark,
    brand: CrmBrandTheme.lavender,
    density: CrmUiDensity.standard,
  );

  /// Builds a refined Material 3 [ThemeData] for the given [brightness], [brand], and [density].
  static ThemeData build(
    Brightness brightness, {
    CrmBrandTheme brand = CrmBrandTheme.lavender,
    CrmUiDensity density = CrmUiDensity.standard,
  }) {
    final isDark = brightness == Brightness.dark;
    final seed = isDark ? brand.darkSeed : brand.lightSeed;
    final baseScheme = ColorScheme.fromSeed(
      seedColor: seed,
      brightness: brightness,
    );

    final ColorScheme colorScheme;
    final Color scaffoldBg;
    if (brand == CrmBrandTheme.lavender) {
      colorScheme = isDark
          ? baseScheme.copyWith(
              primary: primaryDarkLavender,
              onPrimary: const Color(0xFF1E1B2E),
              primaryContainer: const Color(0xFF3B2E58),
              onPrimaryContainer: const Color(0xFFEDE9FE),
              surface: const Color(0xFF181524),
              onSurface: const Color(0xFFF5F3FF),
              onSurfaceVariant: const Color(0xFFB4ACCE),
              surfaceContainerLowest: const Color(0xFF13101D),
              surfaceContainerLow: const Color(0xFF1C182B),
              surfaceContainer: const Color(0xFF221E33),
              surfaceContainerHigh: const Color(0xFF2B263E),
              outline: const Color(0xFF554D6E),
              outlineVariant: const Color(0xFF38324D),
            )
          : baseScheme.copyWith(
              primary: primaryLavender,
              onPrimary: Colors.white,
              primaryContainer: const Color(0xFFEDE9FE),
              onPrimaryContainer: const Color(0xFF4C1D95),
              surface: Colors.white,
              onSurface: const Color(0xFF1E1B2E),
              onSurfaceVariant: const Color(0xFF6B7280),
              surfaceContainerLowest: Colors.white,
              surfaceContainerLow: const Color(0xFFF9F8FD),
              surfaceContainer: const Color(0xFFF3F0FA),
              surfaceContainerHigh: const Color(0xFFEDE8F7),
              outline: const Color(0xFFCBD5E1),
              outlineVariant: const Color(0xFFE2E8F0),
            );
      scaffoldBg = isDark ? const Color(0xFF100E19) : const Color(0xFFF8F7FC);
    } else {
      colorScheme = isDark
          ? baseScheme.copyWith(
              surface: const Color(0xFF11151E),
              surfaceContainerLowest: const Color(0xFF0C0F16),
              surfaceContainerLow: const Color(0xFF161B26),
              surfaceContainer: const Color(0xFF1C2230),
              surfaceContainerHigh: const Color(0xFF242C3D),
              outlineVariant: const Color(0xFF2B3548),
            )
          : baseScheme.copyWith(
              surface: Colors.white,
              surfaceContainerLowest: Colors.white,
              surfaceContainerLow: const Color(0xFFF8FAFC),
              surfaceContainer: const Color(0xFFF1F5F9),
              surfaceContainerHigh: const Color(0xFFE2E8F0),
              outline: const Color(0xFFCBD5E1),
              outlineVariant: const Color(0xFFE2E8F0),
            );
      scaffoldBg = isDark ? const Color(0xFF0A0D14) : const Color(0xFFF5F7FB);
    }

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
    );
  }
}
