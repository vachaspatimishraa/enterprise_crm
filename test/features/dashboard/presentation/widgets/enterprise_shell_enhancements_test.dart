import 'package:enterprise_crm/core/localization/locale_controller.dart';
import 'package:enterprise_crm/core/theme/theme_mode_controller.dart';
import 'package:enterprise_crm/features/approvals/data/repositories/mock_approval_repository.dart';
import 'package:enterprise_crm/features/auth/data/repositories/mock_user_lead_link_repository.dart';
import 'package:enterprise_crm/features/auth/domain/entities/crm_module.dart';
import 'package:enterprise_crm/features/calling/data/repositories/mock_lead_call_activity_repository.dart';
import 'package:enterprise_crm/features/calling/data/repositories/mock_lead_follow_up_repository.dart';
import 'package:enterprise_crm/features/dashboard/presentation/screens/admin_dashboard_screen.dart';
import 'package:enterprise_crm/features/dashboard/presentation/screens/user_dashboard_screen.dart';
import 'package:enterprise_crm/features/dashboard/presentation/widgets/account_profile_dialog.dart';
import 'package:enterprise_crm/features/dashboard/presentation/widgets/global_command_palette_dialog.dart';
import 'package:enterprise_crm/features/dispatch/data/repositories/mock_dispatch_repository.dart';
import 'package:enterprise_crm/features/inventory/data/repositories/mock_inventory_repository.dart';
import 'package:enterprise_crm/features/leads/data/repositories/mock_lead_repository.dart';
import 'package:enterprise_crm/features/purchase/data/repositories/mock_purchase_repository.dart';
import 'package:enterprise_crm/features/vendors/data/repositories/mock_vendor_repository.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../helpers/mock_auth_test_fixtures.dart';

void main() {
  tearDown(() async {
    ThemeModeController.instance.useSystemTheme();
    ThemeSettingsController.instance.reset();
    await LocaleController.instance.setLocale(const Locale('en'));
  });

  group('GlobalCommandPaletteDialog Tests', () {
    testWidgets('filters modules and searches live leads and inventory for admin', (
      tester,
    ) async {
      CrmModule? openedModule;
      String? selectedLeadName;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: GlobalCommandPaletteDialog(
              user: MockAuthTestFixtures.admin,
              onOpenModule: (m) => openedModule = m,
              leadRepository: MockLeadRepository(),
              inventoryRepository: MockInventoryRepository(),
              purchaseRepository: MockPurchaseRepository(),
              vendorRepository: MockVendorRepository(),
              dispatchRepository: MockDispatchRepository(),
              approvalRepository: MockApprovalRepository(),
              onSelectLead: (lead) => selectedLeadName = lead.name,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Initially lists all 8 modules
      expect(find.text('Lead Management'), findsOneWidget);
      expect(find.text('Inventory'), findsOneWidget);

      // Search for a seeded lead ('Aarav')
      await tester.enterText(
        find.byKey(const Key('command_palette_search_field')),
        'Aarav',
      );
      await tester.pump(const Duration(milliseconds: 250));
      await tester.pumpAndSettle();

      expect(find.text('Aarav Sharma'), findsOneWidget);

      await tester.tap(find.text('Aarav Sharma'));
      await tester.pumpAndSettle();

      expect(selectedLeadName, 'Aarav Sharma');
      expect(openedModule, isNull);
    });

    testWidgets('respects module authorization for standard user', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: GlobalCommandPaletteDialog(
              user: MockAuthTestFixtures.standardUser,
              onOpenModule: (_) {},
              inventoryRepository: MockInventoryRepository(),
              purchaseRepository: MockPurchaseRepository(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Lead Management'), findsOneWidget);
      expect(find.text('Calling'), findsOneWidget);
      expect(find.text('Inventory'), findsNothing);
      expect(find.text('Purchase'), findsNothing);
      expect(find.text('Users & Access'), findsNothing);
    });
  });

  group('AccountProfileDialog Workspace Preferences', () {
    testWidgets('allows switching brand theme, density, and language', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () => AccountProfileDialog.show(
                  context,
                  user: MockAuthTestFixtures.admin,
                  onLogout: () {},
                ),
                child: const Text('Open Profile'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open Profile'));
      await tester.pumpAndSettle();

      // Switch Theme Mode to Dark, then back to System
      await tester.tap(find.byKey(const Key('theme_mode_dark')));
      await tester.pumpAndSettle();
      expect(ThemeModeController.instance.value, ThemeMode.dark);

      await tester.tap(find.byKey(const Key('theme_mode_system')));
      await tester.pumpAndSettle();
      expect(ThemeModeController.instance.value, ThemeMode.system);

      // Switch Brand Theme to Executive Navy
      await tester.tap(find.byKey(const Key('brand_theme_navy')));
      await tester.pumpAndSettle();
      expect(
        ThemeSettingsController.instance.value.brandTheme,
        CrmBrandTheme.navy,
      );

      // Switch Density to Compact
      await tester.tap(find.byKey(const Key('ui_density_compact')));
      await tester.pumpAndSettle();
      expect(
        ThemeSettingsController.instance.value.density,
        CrmUiDensity.compact,
      );

      // Switch Language to Marathi
      await tester.ensureVisible(
        find.byKey(const Key('account_dialog_language_dropdown')),
      );
      await tester.tap(
        find.byKey(const Key('account_dialog_language_dropdown')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('मराठी (Marathi)').last);
      await tester.pumpAndSettle();
      expect(LocaleController.instance.value.languageCode, 'mr');
    });
  });

  group('AdminDashboard & UserDashboard Live Pulse', () {
    testWidgets('AdminDashboard renders live pulse strip without audit logs card', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: AdminDashboardScreen(
            user: MockAuthTestFixtures.admin,
            onLogout: () {},
            onOpenLeadManagement: () {},
            leadRepository: MockLeadRepository(),
            inventoryRepository: MockInventoryRepository(),
            purchaseRepository: MockPurchaseRepository(),
            dispatchRepository: MockDispatchRepository(),
            approvalRepository: MockApprovalRepository(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('admin_live_pulse_strip')), findsOneWidget);
      expect(find.byKey(const Key('admin_pulse_leads')), findsOneWidget);
      expect(find.byKey(const Key('admin_pulse_approvals')), findsOneWidget);
      expect(find.byKey(const Key('admin_card_audit_logs')), findsNothing);
    });

    testWidgets('UserDashboard renders live user pulse strip for assigned modules', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: UserDashboardScreen(
            user: MockAuthTestFixtures.standardUser,
            onLogout: () {},
            userLeadLinkRepository: MockUserLeadLinkRepository(),
            leadRepository: MockLeadRepository(),
            callActivityRepository: MockLeadCallActivityRepository.seeded(),
            leadFollowUpRepository: MockLeadFollowUpRepository.seeded(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('user_live_pulse_strip')), findsOneWidget);
      expect(find.text('My Leads'), findsOneWidget);
    });
  });
}
