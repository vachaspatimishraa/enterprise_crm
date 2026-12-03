import '../../../auth/domain/entities/crm_module.dart';
import '../../../user_management/domain/entities/managed_user.dart';
import '../../domain/entities/employee.dart';
import '../../domain/entities/employment_status.dart';
import '../../domain/inputs/create_employee_input.dart';
import '../../domain/inputs/update_employee_input.dart';
import '../../domain/repositories/employee_repository.dart';
import '../../domain/validation/employee_validators.dart';

/// In-memory mock store for HR Employee records.
///
/// Provides deterministic seeding, immutable defensive copies, validation,
/// and optional live synchronization with platform user accounts.
class MockEmployeeStore {
  final Map<String, Employee> _employees = {};
  final List<ManagedUser> Function()? _usersProvider;
  final Set<String> _manuallyEditedIds = {};
  int _sequence = 100;

  MockEmployeeStore({List<ManagedUser> Function()? usersProvider})
    : _usersProvider = usersProvider {
    _seedDefaultEmployees();
    _syncWithPlatformUsers();
  }

  void _seedDefaultEmployees() {
    final seedRecords = [
      Employee(
        id: 'emp_1',
        employeeCode: 'EMP-001',
        fullName: 'Alice Johnson',
        email: 'alice.johnson@enterprise.com',
        phone: '+1 555-0101',
        documentNumber: 'ID-EMP-001',
        department: 'Human Resources',
        designation: 'HR Manager',
        employmentStatus: EmploymentStatus.active,
        joiningDate: DateTime(2023, 3, 15),
        userId: 'usr_admin',
        createdAt: DateTime(2023, 3, 15),
      ),
      Employee(
        id: 'emp_2',
        employeeCode: 'EMP-002',
        fullName: 'Bob Miller',
        email: 'bob.miller@enterprise.com',
        phone: '+1 555-0102',
        documentNumber: 'ID-EMP-002',
        department: 'Inventory & Logistics',
        designation: 'Warehouse Supervisor',
        employmentStatus: EmploymentStatus.active,
        joiningDate: DateTime(2023, 6, 1),
        userId: null,
        createdAt: DateTime(2023, 6, 1),
      ),
      Employee(
        id: 'emp_3',
        employeeCode: 'EMP-003',
        fullName: 'Charlie Davis',
        email: 'charlie.davis@enterprise.com',
        phone: '+1 555-0103',
        documentNumber: 'ID-EMP-003',
        department: 'Sales & Marketing',
        designation: 'Senior Account Executive',
        employmentStatus: EmploymentStatus.active,
        joiningDate: DateTime(2024, 1, 10),
        userId: 'usr_user',
        createdAt: DateTime(2024, 1, 10),
      ),
      Employee(
        id: 'emp_4',
        employeeCode: 'EMP-004',
        fullName: 'Dana White',
        email: 'dana.white@enterprise.com',
        phone: '+1 555-0104',
        documentNumber: 'ID-EMP-004',
        department: 'Customer Operations',
        designation: 'Support Specialist',
        employmentStatus: EmploymentStatus.probation,
        joiningDate: DateTime(2025, 11, 20),
        userId: null,
        createdAt: DateTime(2025, 11, 20),
      ),
      Employee(
        id: 'emp_5',
        employeeCode: 'EMP-005',
        fullName: 'Evan Wright',
        email: 'evan.wright@enterprise.com',
        phone: '+1 555-0105',
        documentNumber: 'ID-EMP-005',
        department: 'Finance & Accounts',
        designation: 'Financial Analyst',
        employmentStatus: EmploymentStatus.inactive,
        joiningDate: DateTime(2022, 8, 5),
        userId: null,
        createdAt: DateTime(2022, 8, 5),
      ),
    ];

    for (final emp in seedRecords) {
      _employees[emp.id] = emp;
    }
  }

  /// Resets store to initial seed state.
  void reset() {
    _employees.clear();
    _manuallyEditedIds.clear();
    _sequence = 100;
    _seedDefaultEmployees();
    _syncWithPlatformUsers();
  }

  List<Employee> getAll() {
    _syncWithPlatformUsers();
    final list = _employees.values.toList();
    list.sort(
      (a, b) => a.fullName.toLowerCase().compareTo(b.fullName.toLowerCase()),
    );
    return List.unmodifiable(list);
  }

  Employee? getById(String id) {
    _syncWithPlatformUsers();
    return _employees[id];
  }

  void _syncWithPlatformUsers() {
    final provider = _usersProvider;
    if (provider == null) return;
    final users = provider();
    for (final user in users) {
      Employee? linked;
      for (final existing in _employees.values) {
        if (existing.userId == user.id || existing.userId == user.userId) {
          linked = existing;
          break;
        }
      }

      if (linked == null) {
        final code = _nextAvailableEmployeeCode();
        final id = 'emp_usr_${user.id}';
        final (department, designation) = _roleDetailsForUser(user);
        final phoneSuffix = (106 + _employees.length).toString().padLeft(
          4,
          '0',
        );
        _employees[id] = Employee(
          id: id,
          employeeCode: code,
          fullName: user.displayName,
          email: '${user.userId.trim().toLowerCase()}@enterprise.com',
          phone: '+1 555-$phoneSuffix',
          documentNumber: 'ID-$code',
          department: department,
          designation: designation,
          employmentStatus: user.isActive
              ? EmploymentStatus.active
              : EmploymentStatus.inactive,
          joiningDate: DateTime(2026, 1, 1),
          userId: user.id,
          createdAt: DateTime(2026, 1, 1),
        );
        continue;
      }

      final syncedStatus = !user.isActive
          ? EmploymentStatus.inactive
          : (linked.employmentStatus == EmploymentStatus.inactive
                ? EmploymentStatus.active
                : linked.employmentStatus);
      final isAutoProvisioned = linked.id.startsWith('emp_usr_');
      final nextName =
          (isAutoProvisioned && !_manuallyEditedIds.contains(linked.id))
          ? user.displayName
          : linked.fullName;

      if (nextName != linked.fullName ||
          syncedStatus != linked.employmentStatus) {
        _employees[linked.id] = linked.copyWith(
          fullName: nextName,
          employmentStatus: syncedStatus,
          updatedAt: DateTime.now(),
        );
      }
    }
  }

  String _nextAvailableEmployeeCode() {
    var nextNumber = 6;
    while (true) {
      final candidate = 'EMP-${nextNumber.toString().padLeft(3, '0')}';
      final exists = _employees.values.any(
        (e) => e.employeeCode?.toLowerCase() == candidate.toLowerCase(),
      );
      if (!exists) return candidate;
      nextNumber++;
    }
  }

  static (String, String) _roleDetailsForUser(ManagedUser user) {
    if (user.isAdmin) {
      return ('Administration', 'System Administrator');
    }
    if (user.modules.contains(CrmModule.hrPayroll)) {
      return ('Human Resources', 'HR Specialist');
    }
    if (user.modules.contains(CrmModule.leadManagement) ||
        user.modules.contains(CrmModule.calling)) {
      return ('Sales & Marketing', 'Sales Representative');
    }
    if (user.modules.contains(CrmModule.inventory) ||
        user.modules.contains(CrmModule.purchase) ||
        user.modules.contains(CrmModule.vendorManagement)) {
      return ('Inventory & Logistics', 'Operations Coordinator');
    }
    return ('Operations', 'Enterprise Associate');
  }

  Employee create(CreateEmployeeInput input) {
    final trimmedName = input.fullName.trim();
    if (trimmedName.isEmpty) {
      throw const EmployeeException('Full name is required.');
    }

    final trimmedCode = input.employeeCode?.trim();
    if (trimmedCode != null && trimmedCode.isNotEmpty) {
      final codeExists = _employees.values.any(
        (e) =>
            e.employeeCode != null &&
            e.employeeCode!.toLowerCase() == trimmedCode.toLowerCase(),
      );
      if (codeExists) {
        throw EmployeeException(
          'Employee code "$trimmedCode" is already in use.',
        );
      }
    }

    final trimmedEmail = input.email?.trim();
    final emailError = EmployeeValidators.email(trimmedEmail);
    if (emailError != null) throw EmployeeException(emailError);
    final phoneError = EmployeeValidators.phone(input.phone);
    if (phoneError != null) throw EmployeeException(phoneError);
    for (final field in [
      (input.documentNumber, 'Identity document number'),
      (input.department, 'Department'),
      (input.designation, 'Designation'),
    ]) {
      final error = EmployeeValidators.requiredText(field.$1, field.$2);
      if (error != null) throw EmployeeException(error);
    }

    _sequence++;
    final newId = 'emp_$_sequence';
    final now = DateTime.now();

    final created = Employee(
      id: newId,
      employeeCode: (trimmedCode != null && trimmedCode.isNotEmpty)
          ? trimmedCode
          : 'EMP-$_sequence',
      fullName: trimmedName,
      email: (trimmedEmail != null && trimmedEmail.isNotEmpty)
          ? trimmedEmail
          : null,
      phone: input.phone?.trim(),
      documentNumber: input.documentNumber?.trim(),
      department: input.department?.trim(),
      designation: input.designation?.trim(),
      employmentStatus: input.employmentStatus,
      joiningDate: input.joiningDate,
      userId: input.userId?.trim(),
      createdAt: now,
      updatedAt: now,
    );

    _employees[newId] = created;
    return created;
  }

  Employee update(UpdateEmployeeInput input) {
    final existing = _employees[input.id];
    if (existing == null) {
      throw EmployeeException('Employee with id "${input.id}" not found.');
    }

    final trimmedName = input.fullName.trim();
    if (trimmedName.isEmpty) {
      throw const EmployeeException('Full name is required.');
    }

    final trimmedCode = input.employeeCode?.trim();
    if (trimmedCode != null && trimmedCode.isNotEmpty) {
      final codeExists = _employees.values.any(
        (e) =>
            e.id != input.id &&
            e.employeeCode != null &&
            e.employeeCode!.toLowerCase() == trimmedCode.toLowerCase(),
      );
      if (codeExists) {
        throw EmployeeException(
          'Employee code "$trimmedCode" is already in use by another record.',
        );
      }
    }

    final trimmedEmail = input.email?.trim();
    final emailError = EmployeeValidators.email(trimmedEmail);
    if (emailError != null) throw EmployeeException(emailError);
    final phoneError = EmployeeValidators.phone(input.phone);
    if (phoneError != null) throw EmployeeException(phoneError);
    for (final field in [
      (input.documentNumber, 'Identity document number'),
      (input.department, 'Department'),
      (input.designation, 'Designation'),
    ]) {
      final error = EmployeeValidators.requiredText(field.$1, field.$2);
      if (error != null) throw EmployeeException(error);
    }

    final now = DateTime.now();
    final updated = existing.copyWith(
      fullName: trimmedName,
      employeeCode: trimmedCode,
      email: (trimmedEmail != null && trimmedEmail.isNotEmpty)
          ? trimmedEmail
          : null,
      phone: input.phone?.trim(),
      documentNumber: input.documentNumber?.trim(),
      department: input.department?.trim(),
      designation: input.designation?.trim(),
      employmentStatus: input.employmentStatus,
      joiningDate: input.joiningDate,
      userId: input.userId?.trim(),
      clearUserId: input.clearUserId,
      updatedAt: now,
    );

    _manuallyEditedIds.add(input.id);
    _employees[input.id] = updated;
    return updated;
  }
}
