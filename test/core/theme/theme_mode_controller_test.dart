import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:enterprise_crm/core/theme/app_theme.dart';
import 'package:enterprise_crm/core/theme/theme_mode_controller.dart';

void main() {
  tearDown(() {
    ThemeModeController.instance.useSystemTheme();
  });

  group('ThemeModeController Tests', () {
    test('defaults to ThemeMode.system and resets to system', () {
      final controller = ThemeModeController.instance;
      expect(controller.value, ThemeMode.system);

      controller.setThemeMode(ThemeMode.dark);
      expect(controller.value, ThemeMode.dark);

      controller.useSystemTheme();
      expect(controller.value, ThemeMode.system);
    });

    test('toggles theme mode between light and dark', () {
      final controller = ThemeModeController.instance;

      controller.setThemeMode(ThemeMode.light);
      expect(controller.value, ThemeMode.light);

      controller.toggleTheme(Brightness.light);
      expect(controller.value, ThemeMode.dark);

      controller.toggleTheme(Brightness.dark);
      expect(controller.value, ThemeMode.light);
    });

    testWidgets('ThemeMode.system follows dark and light platform brightness', (
      tester,
    ) async {
      ThemeModeController.instance.useSystemTheme();
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      late Brightness observed;

      Widget buildApp() {
        return MaterialApp(
          theme: AppTheme.light,
          darkTheme: AppTheme.dark,
          themeMode: ThemeModeController.instance.value,
          home: Builder(
            builder: (context) {
              observed = Theme.of(context).brightness;
              return const SizedBox.shrink();
            },
          ),
        );
      }

      tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
      await tester.pumpWidget(buildApp());
      expect(observed, Brightness.dark);

      tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
      await tester.pumpWidget(buildApp());
      await tester.pumpAndSettle();
      expect(observed, Brightness.light);
    });
  });
}
