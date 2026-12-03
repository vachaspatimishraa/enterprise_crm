import 'package:enterprise_crm/app/bootstrap/mock_crm_dependencies.dart';
import 'package:enterprise_crm/app/bootstrap/mock_hr_payroll_dependencies.dart';
import 'package:enterprise_crm/core/config/app_config.dart';
import 'package:enterprise_crm/features/auth/domain/entities/account_type.dart';
import 'package:enterprise_crm/features/auth/domain/entities/crm_module.dart';
import 'package:enterprise_crm/features/auth/domain/entities/current_user.dart';
import 'package:enterprise_crm/features/auth/domain/policies/crm_permissions.dart';
import 'package:enterprise_crm/features/hr/domain/entities/employment_status.dart';
import 'package:enterprise_crm/features/hr/domain/inputs/create_employee_input.dart';
import 'package:enterprise_crm/features/hr/presentation/screens/employee_details_screen.dart';
import 'package:enterprise_crm/features/hr/presentation/screens/hr_home_screen.dart';
import 'package:enterprise_crm/features/payroll/operations/domain/payroll_operations_repository.dart';
import 'package:enterprise_crm/features/payroll/operations/presentation/bloc/payroll_operations_cubit.dart';
import 'package:enterprise_crm/features/payroll/operations/presentation/screens/payroll_operations_screen.dart';
import 'package:enterprise_crm/features/user_management/data/mock/mock_account_store.dart';
import 'package:enterprise_crm/features/user_management/domain/entities/user_account_status.dart';
import 'package:enterprise_crm/features/user_management/domain/inputs/create_managed_user_input.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const adminUser = CurrentUser(
    id: 'usr_admin',
    displayName: 'Administrator',
    accountType: AccountType.admin,
  );

  group('Platform HR & Payroll Mock Integration', () {
    test(
      'shares platform users with HR and Payroll and syncs new users/employees',
      () async {
        final deps = createMockCrmDependencies();
        final hrEmployees = deps.hrPayrollDependencies.employees;
        final payrollOps = deps.hrPayrollDependencies.payrollOperations;
        final payrollConfig = deps.hrPayrollDependencies.payrollConfiguration;

        // 1. Seeded platform users (including HR User, Standard User, Disabled User)
        // are automatically synchronized into HR and Payroll.
        final initialEmployees = await hrEmployees.getEmployees();
        expect(
          initialEmployees.any((e) => e.fullName == 'Alice Johnson'),
          isTrue,
        );
        expect(
          initialEmployees.any((e) => e.fullName == 'HR User'),
          isTrue,
        );
        expect(
          initialEmployees.any((e) => e.fullName == 'Disabled User'),
          isTrue,
        );

        final initialPayroll = await payrollOps.load();
        expect(
          initialPayroll.employees.any((e) => e.employeeName == 'Alice Johnson'),
          isTrue,
        );
        expect(
          initialPayroll.employees.any((e) => e.employeeName == 'HR User'),
          isTrue,
        );
        final disabledPayroll = initialPayroll.employees.firstWhere(
          (e) => e.employeeName == 'Disabled User',
        );
        expect(disabledPayroll.onHold, isTrue);

        // 2. Adding a new platform user propagates to HR and Payroll on next fetch.
        final newUser = await deps.userManagementRepository.createUser(
          CreateManagedUserInput(
            userId: 'priya_sharma',
            displayName: 'Priya Sharma',
            modules: const {CrmModule.hrPayroll},
            permissions: const {
              CrmPermissions.hrView,
              CrmPermissions.payrollView,
            },
          ),
          temporaryPassword: 'TempPass!123',
        );

        final employeesAfterUser = await hrEmployees.getEmployees();
        final priyaHr = employeesAfterUser.firstWhere(
          (e) => e.userId == newUser.id,
        );
        expect(priyaHr.fullName, 'Priya Sharma');
        expect(priyaHr.isActive, isTrue);

        final payrollAfterUser = await payrollOps.load();
        expect(
          payrollAfterUser.employees.any(
            (e) =>
                e.employeeId == priyaHr.employeeCode &&
                e.employeeName == 'Priya Sharma' &&
                !e.onHold,
          ),
          isTrue,
        );

        // 3. Disabling the platform user propagates to HR and places them on hold in Payroll.
        await deps.userManagementRepository.setUserStatus(
          id: newUser.id,
          status: UserAccountStatus.disabled,
        );
        final priyaDisabledHr = await hrEmployees.getEmployeeById(priyaHr.id);
        expect(priyaDisabledHr?.employmentStatus, EmploymentStatus.inactive);

        final payrollAfterDisable = await payrollOps.load();
        final priyaDisabledPayroll = payrollAfterDisable.employees.firstWhere(
          (e) => e.employeeId == priyaHr.employeeCode,
        );
        expect(priyaDisabledPayroll.onHold, isTrue);

        // 4. Creating a new HR employee propagates to Payroll and Payroll Configuration counts.
        final newHire = await hrEmployees.createEmployee(
          CreateEmployeeInput(
            fullName: 'Rohan Verma',
            employeeCode: 'EMP-777',
            email: 'rohan.verma@enterprise.com',
            phone: '+1 555-0777',
            documentNumber: 'ID-777',
            department: 'Sales & Marketing',
            designation: 'Account Executive',
            employmentStatus: EmploymentStatus.active,
            joiningDate: DateTime(2026, 2, 1),
          ),
        );
        expect(newHire.employeeCode, 'EMP-777');

        final payrollAfterHire = await payrollOps.load();
        expect(
          payrollAfterHire.employees.any(
            (e) =>
                e.employeeId == 'EMP-777' &&
                e.employeeName == 'Rohan Verma' &&
                !e.onHold,
          ),
          isTrue,
        );

        final configSnapshot = await payrollConfig.load();
        final monthlyGroup = configSnapshot.payGroups.firstWhere(
          (g) => g.id == 'group-monthly',
        );
        final totalActive = (await hrEmployees.getEmployees())
            .where((e) => e.isActive)
            .length;
        expect(monthlyGroup.employeeCount, totalActive);

        // 5. New pay run calculation includes the newly added employee.
        final run = await payrollOps.createRun('November 2026', 'usr_admin');
        final calculated = await payrollOps.calculateRun(run.id, 'usr_admin');
        expect(
          calculated.lines.any((line) => line.employeeId == 'EMP-777'),
          isTrue,
        );
      },
    );

    testWidgets(
      'PayrollOperationsScreen refresh fetches newly added platform users',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(1000, 800));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final accountStore = MockAccountStore.seeded();
        final deps = createMockHrPayrollDependencies(accountStore: accountStore);

        await tester.pumpWidget(
          MaterialApp(
            home: BlocProvider(
              create: (_) =>
                  PayrollOperationsCubit(deps.payrollOperations)..load(),
              child: const PayrollOperationsScreen(
                user: adminUser,
                workspace: PayrollWorkspace.compensation,
                config: AppConfig.development,
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));
        await tester.pumpAndSettle();

        expect(find.textContaining('Alice Johnson'), findsOneWidget);
        expect(find.textContaining('Ananya Kapoor'), findsNothing);

        accountStore.createUser(
          CreateManagedUserInput(
            userId: 'ananya_k',
            displayName: 'Ananya Kapoor',
            modules: const {CrmModule.leadManagement},
            permissions: const {CrmPermissions.leadViewAssigned},
          ),
          temporaryPassword: 'TempPass!123',
        );

        await tester.tap(find.byKey(const Key('payroll_refresh_button')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        await tester.pumpAndSettle();

        final listScrollable = find.descendant(
          of: find.byKey(const Key('payroll_compensation_screen')),
          matching: find.byType(Scrollable),
        );
        await tester.scrollUntilVisible(
          find.textContaining('Ananya Kapoor'),
          200,
          scrollable: listScrollable,
        );
        expect(find.textContaining('Ananya Kapoor'), findsOneWidget);
      },
    );

    testWidgets(
      'HrHomeScreen refresh updates workforce count when new user is added',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(1000, 800));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final accountStore = MockAccountStore.seeded();
        final deps = createMockHrPayrollDependencies(accountStore: accountStore);
        final initialCount = (await deps.employees.getEmployees()).length;

        await tester.pumpWidget(
          MaterialApp(
            home: HrHomeScreen(
              user: adminUser,
              repository: deps.employees,
              documentRepository: deps.employeeDocuments,
              attendanceRepository: deps.attendance,
              kpiRepository: deps.employeeKpis,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('$initialCount'), findsWidgets);

        accountStore.createUser(
          CreateManagedUserInput(
            userId: 'meera_nair',
            displayName: 'Meera Nair',
            modules: const {CrmModule.hrPayroll},
            permissions: const {CrmPermissions.hrView},
          ),
          temporaryPassword: 'TempPass!123',
        );

        await tester.tap(find.byKey(const Key('hr_home_refresh_button')));
        await tester.pumpAndSettle();

        expect(find.text('${initialCount + 1}'), findsWidgets);
      },
    );

    testWidgets(
      'EmployeeDetailsScreen displays live compensation from PayrollOperationsRepository',
      (tester) async {
        final accountStore = MockAccountStore.seeded();
        final deps = createMockHrPayrollDependencies(accountStore: accountStore);

        await tester.pumpWidget(
          RepositoryProvider<PayrollOperationsRepository>.value(
            value: deps.payrollOperations,
            child: MaterialApp(
              home: EmployeeDetailsScreen(
                user: adminUser,
                employeeId: 'emp_1',
                repository: deps.employees,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('employee_details_payroll_card')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));
        await tester.pumpAndSettle();

        expect(find.text('Compensation Overview'), findsOneWidget);
        expect(find.text('Basic Salary'), findsOneWidget);
        expect(find.text('Payroll Status'), findsOneWidget);
      },
    );
  });
}
