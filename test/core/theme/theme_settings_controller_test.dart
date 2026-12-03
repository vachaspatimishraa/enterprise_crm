import 'package:enterprise_crm/core/theme/app_theme.dart';
import 'package:enterprise_crm/core/theme/theme_mode_controller.dart';
import 'package:enterprise_crm/core/widgets/crm_empty_state.dart';
import 'package:enterprise_crm/core/widgets/crm_skeleton_loader.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ThemeSettingsController & AppTheme Presets', () {
    tearDown(() {
      ThemeSettingsController.instance.reset();
    });

    test('updates brand theme and UI density cleanly', () {
      final controller = ThemeSettingsController.instance;
      expect(controller.value.brandTheme, CrmBrandTheme.lavender);
      expect(controller.value.density, CrmUiDensity.standard);

      controller.setBrandTheme(CrmBrandTheme.navy);
      expect(controller.value.brandTheme, CrmBrandTheme.navy);

      controller.setDensity(CrmUiDensity.compact);
      expect(controller.value.density, CrmUiDensity.compact);
    });

    test('AppTheme.build produces valid themes across all brands and densities', () {
      for (final brand in CrmBrandTheme.values) {
        for (final density in CrmUiDensity.values) {
          final light = AppTheme.build(
            Brightness.light,
            brand: brand,
            density: density,
          );
          final dark = AppTheme.build(
            Brightness.dark,
            brand: brand,
            density: density,
          );
          expect(light.brightness, Brightness.light);
          expect(dark.brightness, Brightness.dark);
          expect(light.visualDensity, density.visualDensity);
        }
      }
    });
  });

  group('CrmSkeletonLoader & CrmEmptyState Widgets', () {
    testWidgets('CrmSkeletonLoader renders list, table, and grid variants cleanly', (
      tester,
    ) async {
      for (final variant in CrmSkeletonVariant.values) {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: CrmSkeletonLoader(
                  variant: variant,
                  itemCount: 3,
                  message: 'Loading ${variant.name}...',
                ),
              ),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 200));

        expect(find.text('Loading ${variant.name}...'), findsOneWidget);
        expect(tester.takeException(), isNull);
      }
    });

    testWidgets('CrmEmptyState renders title, subtitle, and triggers actions', (
      tester,
    ) async {
      var primaryTapped = false;
      var secondaryTapped = false;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: CrmEmptyState(
              icon: Icons.inbox_outlined,
              title: 'No items yet',
              subtitle: 'Create your first item to begin.',
              primaryActionLabel: 'Create Item',
              onPrimaryAction: () => primaryTapped = true,
              secondaryActionLabel: 'Refresh',
              onSecondaryAction: () => secondaryTapped = true,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('No items yet'), findsOneWidget);
      expect(find.text('Create your first item to begin.'), findsOneWidget);

      await tester.tap(find.text('Create Item'));
      await tester.tap(find.text('Refresh'));
      expect(primaryTapped, isTrue);
      expect(secondaryTapped, isTrue);
    });
  });
}
