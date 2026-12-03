import 'package:material_ui/material_ui.dart';

/// Enterprise brand accent palettes selectable per workspace/user preference.
enum CrmBrandTheme {
  lavender('Royal Lavender', Color(0xFF7C3AED), Color(0xFFA78BFA)),
  navy('Executive Navy', Color(0xFF1D4ED8), Color(0xFF60A5FA)),
  emerald('Emerald Ops', Color(0xFF059669), Color(0xFF34D399)),
  slate('Corporate Slate', Color(0xFF334155), Color(0xFF94A3B8));

  final String displayName;
  final Color lightSeed;
  final Color darkSeed;

  const CrmBrandTheme(this.displayName, this.lightSeed, this.darkSeed);
}

/// Global interface density presets for data-heavy enterprise tables and cards.
enum CrmUiDensity {
  compact('Compact', VisualDensity.compact),
  standard('Standard', VisualDensity.standard),
  comfortable('Comfortable', VisualDensity.comfortable);

  final String displayName;
  final VisualDensity visualDensity;

  const CrmUiDensity(this.displayName, this.visualDensity);
}

/// Immutable bundle of brand palette and UI density settings.
class ThemeSettings {
  final CrmBrandTheme brandTheme;
  final CrmUiDensity density;

  const ThemeSettings({
    this.brandTheme = CrmBrandTheme.lavender,
    this.density = CrmUiDensity.standard,
  });

  ThemeSettings copyWith({
    CrmBrandTheme? brandTheme,
    CrmUiDensity? density,
  }) {
    return ThemeSettings(
      brandTheme: brandTheme ?? this.brandTheme,
      density: density ?? this.density,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ThemeSettings &&
          runtimeType == other.runtimeType &&
          brandTheme == other.brandTheme &&
          density == other.density;

  @override
  int get hashCode => Object.hash(brandTheme, density);
}

/// Global controller for managing application theme mode (light, dark, system).
class ThemeModeController extends ValueNotifier<ThemeMode> {
  static final ThemeModeController instance = ThemeModeController._();

  ThemeModeController._() : super(ThemeMode.system);

  /// Toggle between light and dark mode. If system, switches based on current platform brightness.
  void toggleTheme(Brightness currentBrightness) {
    if (value == ThemeMode.dark ||
        (value == ThemeMode.system && currentBrightness == Brightness.dark)) {
      value = ThemeMode.light;
    } else {
      value = ThemeMode.dark;
    }
  }

  void setThemeMode(ThemeMode mode) {
    value = mode;
  }

  void useSystemTheme() {
    value = ThemeMode.system;
  }
}

/// Global controller for managing enterprise brand palette and UI density.
class ThemeSettingsController extends ValueNotifier<ThemeSettings> {
  static final ThemeSettingsController instance = ThemeSettingsController._();

  ThemeSettingsController._() : super(const ThemeSettings());

  void setBrandTheme(CrmBrandTheme brandTheme) {
    if (value.brandTheme == brandTheme) return;
    value = value.copyWith(brandTheme: brandTheme);
  }

  void setDensity(CrmUiDensity density) {
    if (value.density == density) return;
    value = value.copyWith(density: density);
  }

  void reset() {
    value = const ThemeSettings();
  }
}
