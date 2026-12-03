import '../../features/hr/data/repositories/mock_attendance_repository.dart';
import '../../features/hr/data/repositories/mock_employee_document_repository.dart';
import '../../features/hr/data/repositories/mock_employee_kpi_repository.dart';
import '../../features/hr/data/repositories/mock_employee_repository.dart';
import '../../features/payroll/configuration/data/mock_payroll_configuration_repository.dart';
import '../../features/payroll/operations/data/mock_payroll_operations_repository.dart';
import '../../features/user_management/data/mock/mock_account_store.dart';
import 'hr_payroll_dependencies.dart';

/// The only production entry-point that assembles HR/Payroll mock data.
///
/// Replace this factory with an API-backed factory during backend integration;
/// no presentation or routing files need to change.
HrPayrollDependencies createMockHrPayrollDependencies({
  MockAccountStore? accountStore,
}) {
  final employees = MockEmployeeRepository(
    usersProvider: accountStore?.getUsers,
  );
  return HrPayrollDependencies(
    employees: employees,
    employeeDocuments: MockEmployeeDocumentRepository(),
    attendance: MockAttendanceRepository(),
    employeeKpis: MockEmployeeKpiRepository(),
    payrollConfiguration: MockPayrollConfigurationRepository(
      employeeRepository: employees,
    ),
    payrollOperations: MockPayrollOperationsRepository(
      employeeRepository: employees,
    ),
  );
}
