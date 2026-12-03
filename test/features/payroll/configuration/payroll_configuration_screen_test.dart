import 'package:enterprise_crm/features/auth/domain/entities/account_type.dart';
import 'package:enterprise_crm/features/auth/domain/entities/current_user.dart';
import 'package:enterprise_crm/features/payroll/configuration/data/mock_payroll_configuration_repository.dart';
import 'package:enterprise_crm/features/payroll/configuration/presentation/bloc/payroll_configuration_cubit.dart';
import 'package:enterprise_crm/features/payroll/configuration/presentation/screens/payroll_configuration_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const admin = CurrentUser(
    id: 'admin',
    displayName: 'Payroll Admin',
    accountType: AccountType.admin,
  );

  Widget app(
    MockPayrollConfigurationRepository repository, {
    int initialTab = 0,
  }) => MaterialApp(
    home: BlocProvider(
      create: (_) => PayrollConfigurationCubit(repository)..load(),
      child: PayrollConfigurationScreen(user: admin, initialTab: initialTab),
    ),
  );

  Finder activeTabScrollable() => find.descendant(
    of: find.descendant(
      of: find.byType(TabBarView),
      matching: find.byType(ListView),
    ),
    matching: find.byType(Scrollable),
  );

  testWidgets('loads understandable components and all configuration tabs', (
    tester,
  ) async {
    await tester.pumpWidget(
      app(MockPayrollConfigurationRepository(latency: Duration.zero)),
    );
    await tester.pumpAndSettle();

    expect(find.text('Basic Salary'), findsOneWidget);
    expect(find.text('50% of Gross • Effective 01 Apr 2026'), findsOneWidget);
    expect(find.text('Structures'), findsOneWidget);
    expect(find.text('Statutory & Tax'), findsOneWidget);
    expect(find.text('Pay groups'), findsOneWidget);
  });

  testWidgets('creates and edits a salary component', (tester) async {
    await tester.pumpWidget(
      app(MockPayrollConfigurationRepository(latency: Duration.zero)),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('New component'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Component code'),
      'BONUS',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Name'),
      'Performance Bonus',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Default monthly amount (₹)'),
      '2500',
    );
    await tester.tap(find.text('Create'));
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('Performance Bonus'),
      300,
      scrollable: activeTabScrollable(),
    );
    await tester.pumpAndSettle();

    expect(find.text('Performance Bonus'), findsOneWidget);
    expect(find.text('Salary component created.'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Edit').last,
      200,
      scrollable: activeTabScrollable(),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Edit').last);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Name'),
      'Quarterly Bonus',
    );
    await tester.tap(find.text('Save changes'));
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('Quarterly Bonus'),
      300,
      scrollable: activeTabScrollable(),
    );
    await tester.pumpAndSettle();
    expect(find.text('Quarterly Bonus'), findsOneWidget);
    expect(find.text('Salary component updated.'), findsOneWidget);
  });

  testWidgets('creates and edits a salary structure template', (tester) async {
    await tester.pumpWidget(
      app(
        MockPayrollConfigurationRepository(latency: Duration.zero),
        initialTab: 1,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Corporate Staff'), findsOneWidget);

    await tester.tap(find.text('New structure'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Structure name'),
      'Support Team',
    );
    await tester.tap(find.text('Basic Salary (BASIC)'));
    await tester.tap(find.text('Create'));
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('Support Team'),
      300,
      scrollable: activeTabScrollable(),
    );
    await tester.pumpAndSettle();

    expect(find.text('Support Team'), findsOneWidget);
    expect(find.text('Salary structure created.'), findsOneWidget);
  });

  testWidgets('configures and toggles statutory & tax rules', (tester) async {
    await tester.pumpWidget(
      app(
        MockPayrollConfigurationRepository(latency: Duration.zero),
        initialTab: 2,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Provident Fund (EPF)'), findsOneWidget);
    expect(
      find.text('Employee 12% + Employer 12% · Wage cap ₹15,000/mo'),
      findsOneWidget,
    );

    await tester.scrollUntilVisible(
      find.text('Configure').first,
      200,
      scrollable: activeTabScrollable(),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Configure').first);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Monthly wage cap (₹)'),
      '20000',
    );
    await tester.tap(find.text('Save changes'));
    await tester.pumpAndSettle();

    expect(
      find.text('Employee 12% + Employer 12% · Wage cap ₹20,000/mo'),
      findsOneWidget,
    );
    expect(find.text('Statutory rule updated.'), findsOneWidget);
  });

  testWidgets('creates a pay group and adds a pay period', (tester) async {
    await tester.pumpWidget(
      app(
        MockPayrollConfigurationRepository(latency: Duration.zero),
        initialTab: 3,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Monthly Payroll'), findsOneWidget);
    expect(find.text('October 2026'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Add period').first,
      200,
      scrollable: activeTabScrollable(),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add period').first);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Period name'),
      'December 2026',
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Add period'));
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('December 2026'),
      200,
      scrollable: activeTabScrollable(),
    );
    await tester.pumpAndSettle();
    expect(find.text('December 2026'), findsOneWidget);
    expect(find.text('Pay period added.'), findsOneWidget);
  });
}
