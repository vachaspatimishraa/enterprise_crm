import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:enterprise_crm/core/localization/crm_localizations.dart';
import 'package:enterprise_crm/core/localization/locale_controller.dart';
import 'package:enterprise_crm/core/theme/app_theme.dart';
import 'package:enterprise_crm/core/theme/theme_mode_controller.dart';
import 'package:enterprise_crm/features/auth/domain/entities/account_type.dart';
import 'package:enterprise_crm/features/auth/domain/entities/crm_module.dart';
import 'package:enterprise_crm/features/auth/domain/entities/current_user.dart';
import 'package:enterprise_crm/features/dashboard/presentation/screens/crm_navigation_shell.dart';
import 'package:enterprise_crm/features/dashboard/presentation/widgets/crm_side_navbar.dart';
import 'package:enterprise_crm/features/inventory/presentation/screens/inventory_workspace_screen.dart';
import 'package:enterprise_crm/features/leads/data/repositories/mock_lead_repository.dart';
import 'package:enterprise_crm/features/leads/presentation/screens/lead_list_screen.dart';
import 'package:enterprise_crm/features/user_management/presentation/screens/users_and_access_screen.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  const adminUser = CurrentUser(
    id: 'admin-1',
    displayName: 'Admin User',
    accountType: AccountType.admin,
  );

  const limitedUser = CurrentUser(
    id: 'user-1',
    displayName: 'Sales Rep',
    accountType: AccountType.user,
    modules: {CrmModule.leadManagement, CrmModule.calling},
  );

  Widget buildShell({
    required CurrentUser user,
    Size surfaceSize = const Size(1280, 800),
  }) {
    return ValueListenableBuilder<Locale>(
      valueListenable: LocaleController.instance,
      builder: (context, locale, _) => MaterialApp(
        locale: locale,
        localizationsDelegates: const [
          CrmLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: CrmLocalizations.supportedLocales,
        home: MediaQuery(
          data: MediaQueryData(size: surfaceSize),
          child: CrmNavigationShell(
            user: user,
            onLogout: () {},
            leadRepository: MockLeadRepository(),
            adminLeadManagementBuilder: (_) =>
                const Center(child: Text('Admin Lead Management View')),
          ),
        ),
      ),
    );
  }

  group('CrmNavigationShell & CrmSideNavbar', () {
    testWidgets(
      'displays persistent left-side navbar with all modules and admin section on wide screens',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(1280, 800));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        await tester.pumpWidget(buildShell(user: adminUser));
        await tester.pumpAndSettle();

        expect(find.byType(CrmSideNavbar), findsOneWidget);
        expect(find.byKey(const Key('side_nav_dashboard')), findsOneWidget);
        expect(
          find.byKey(const Key('side_nav_users_and_access')),
          findsOneWidget,
        );
        for (final module in CrmModule.values) {
          expect(
            find.byKey(Key('side_nav_module_${module.name}')),
            findsOneWidget,
          );
        }
        expect(find.text('ADMIN DASHBOARD'), findsOneWidget);
        expect(find.text('Operations Health Snapshot'), findsOneWidget);
        expect(
          find.byKey(const Key('admin_business_modules_grid')),
          findsNothing,
        );
        expect(
          find.byKey(const Key('admin_card_users_and_access')),
          findsNothing,
        );
      },
    );

    testWidgets(
      'navigates to modules and Users & Access when clicking left-side navbar items',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(1280, 800));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        await tester.pumpWidget(buildShell(user: adminUser));
        await tester.pumpAndSettle();

        // Navigate to Inventory
        await tester.tap(
          find.byKey(Key('side_nav_module_${CrmModule.inventory.name}')),
        );
        await tester.pumpAndSettle();
        expect(find.byType(InventoryWorkspaceScreen), findsOneWidget);

        // Navigate to Users & Access
        await tester.tap(find.byKey(const Key('side_nav_users_and_access')));
        await tester.pumpAndSettle();
        expect(find.byType(UsersAndAccessScreen), findsOneWidget);

        // Navigate back to Dashboard
        await tester.tap(find.byKey(const Key('side_nav_dashboard')));
        await tester.pumpAndSettle();
        expect(find.text('ADMIN DASHBOARD'), findsOneWidget);
        expect(find.text('Operations Health Snapshot'), findsOneWidget);
        expect(
          find.byKey(const Key('admin_business_modules_grid')),
          findsNothing,
        );
        expect(
          find.byKey(const Key('admin_card_users_and_access')),
          findsNothing,
        );
      },
    );

    testWidgets(
      'filters left-side navbar items by user module permissions and hides admin section',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(1280, 800));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        await tester.pumpWidget(buildShell(user: limitedUser));
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('side_nav_dashboard')), findsOneWidget);
        expect(
          find.byKey(Key('side_nav_module_${CrmModule.leadManagement.name}')),
          findsOneWidget,
        );
        expect(
          find.byKey(Key('side_nav_module_${CrmModule.calling.name}')),
          findsOneWidget,
        );
        expect(
          find.byKey(Key('side_nav_module_${CrmModule.inventory.name}')),
          findsNothing,
        );
        expect(
          find.byKey(const Key('side_nav_users_and_access')),
          findsNothing,
        );
      },
    );

    testWidgets('collapses and expands left-side navbar on desktop', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(1280, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(buildShell(user: adminUser));
      await tester.pumpAndSettle();

      expect(find.text('Enterprise CRM'), findsOneWidget);

      await tester.tap(find.byKey(const Key('side_nav_collapse_toggle')));
      await tester.pumpAndSettle();

      expect(find.text('Enterprise CRM'), findsNothing);

      await tester.tap(find.byKey(const Key('side_nav_collapse_toggle')));
      await tester.pumpAndSettle();

      expect(find.text('Enterprise CRM'), findsOneWidget);
    });

    testWidgets('uses slide-out drawer on narrow viewports', (tester) async {
      await tester.binding.setSurfaceSize(const Size(480, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        buildShell(user: adminUser, surfaceSize: const Size(480, 800)),
      );
      await tester.pumpAndSettle();

      // Persistent sidebar is hidden; drawer menu button is visible
      expect(find.byKey(const Key('shell_drawer_menu_button')), findsOneWidget);
      expect(find.byType(CrmSideNavbar), findsNothing);

      // Open drawer
      await tester.tap(find.byKey(const Key('shell_drawer_menu_button')));
      await tester.pumpAndSettle();

      expect(find.byType(CrmSideNavbar), findsOneWidget);
      expect(
        find.byKey(Key('side_nav_module_${CrmModule.inventory.name}')),
        findsOneWidget,
      );

      // Select Inventory from drawer and verify drawer closes
      await tester.tap(
        find.byKey(Key('side_nav_module_${CrmModule.inventory.name}')),
      );
      await tester.pumpAndSettle();
      expect(find.byType(InventoryWorkspaceScreen), findsOneWidget);
    });

    testWidgets('clicking Total Leads KPI opens LeadListScreen directly', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(1280, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(buildShell(user: adminUser));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Total Leads'));
      await tester.pumpAndSettle();

      expect(find.byType(LeadListScreen), findsOneWidget);
      expect(find.text('Admin Lead Management View'), findsNothing);
    });

    testWidgets(
      'hides top header theme toggle and side navbar logout button, and uses white/black base with selectable secondary',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(1280, 800));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        await tester.pumpWidget(buildShell(user: adminUser));
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('home_theme_toggle_button')), findsNothing);
        expect(find.byKey(const Key('side_nav_logout_button')), findsNothing);

        final lightEmerald = AppTheme.build(
          Brightness.light,
          brand: CrmBrandTheme.emerald,
        );
        expect(lightEmerald.scaffoldBackgroundColor, Colors.white);
        expect(lightEmerald.colorScheme.surface, Colors.white);
        expect(
          lightEmerald.colorScheme.secondary,
          CrmBrandTheme.emerald.lightSeed,
        );

        final darkNavy = AppTheme.build(
          Brightness.dark,
          brand: CrmBrandTheme.navy,
        );
        expect(darkNavy.scaffoldBackgroundColor, Colors.black);
        expect(darkNavy.colorScheme.secondary, CrmBrandTheme.navy.darkSeed);
      },
    );

    testWidgets('updates navbar, header, and dashboard strings when locale changes', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(1280, 800));
      addTearDown(() async {
        await LocaleController.instance.setLanguageCode('en');
        await tester.binding.setSurfaceSize(null);
      });

      await tester.pumpWidget(buildShell(user: adminUser));
      await tester.pumpAndSettle();

      expect(find.text('Dashboard'), findsOneWidget);
      expect(find.text('ADMIN DASHBOARD'), findsOneWidget);

      await LocaleController.instance.setLanguageCode('mr');
      await tester.pumpAndSettle();

      expect(find.text('डॅशबोर्ड'), findsOneWidget);
      expect(find.text('अ‍ॅडमिन डॅशबोर्ड'), findsOneWidget);
      expect(find.text('सीआरएममध्ये शोधा...'), findsOneWidget);

      await LocaleController.instance.setLanguageCode('hi');
      await tester.pumpAndSettle();

      expect(find.text('डैशबोर्ड'), findsOneWidget);
      expect(find.text('एडमिन डैशबोर्ड'), findsOneWidget);
    });
  });
}
