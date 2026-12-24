import 'package:flutter/foundation.dart';

/// Unified employee/user record shared across User & Access, HR & Payroll,
/// Leads, Calling, Tasks, and Attendance.
class UnifiedEmployeeRecord {
  final String id;
  final String fullName;
  final String email;
  final String phone;
  final String department;
  final String role;
  final String branchName;
  final bool isActive;
  final bool mustChangePassword;
  final DateTime createdAt;

  const UnifiedEmployeeRecord({
    required this.id,
    required this.fullName,
    required this.email,
    required this.phone,
    required this.department,
    required this.role,
    this.branchName = 'HQ Office',
    this.isActive = true,
    this.mustChangePassword = true,
    required this.createdAt,
  });

  String get displayLabel => '$fullName ($department)';

  UnifiedEmployeeRecord copyWith({
    String? fullName,
    String? email,
    String? phone,
    String? department,
    String? role,
    String? branchName,
    bool? isActive,
    bool? mustChangePassword,
  }) {
    return UnifiedEmployeeRecord(
      id: id,
      fullName: fullName ?? this.fullName,
      email: email ?? this.email,
      phone: phone ?? this.phone,
      department: department ?? this.department,
      role: role ?? this.role,
      branchName: branchName ?? this.branchName,
      isActive: isActive ?? this.isActive,
      mustChangePassword: mustChangePassword ?? this.mustChangePassword,
      createdAt: createdAt,
    );
  }
}

/// Single source of truth for the Employee / User Directory across the entire
/// TVE Enterprise CRM.
///
/// Any employee added from **User & Access** or **HR & Payroll** is stored
/// here once and automatically synced to Tasks, Leads, Calling, and Attendance.
/// Starts empty (zero hardcoded seed data) and syncs with `/api/v1/auth/employees`
/// once PostgreSQL is configured in `backend/.env`.
class EmployeeDirectoryService
    extends ValueNotifier<List<UnifiedEmployeeRecord>> {
  static final EmployeeDirectoryService instance =
      EmployeeDirectoryService._();

  EmployeeDirectoryService._() : super(const []);

  List<UnifiedEmployeeRecord> get activeEmployees =>
      value.where((e) => e.isActive).toList(growable: false);

  /// Adds or updates a single employee/user record globally across all modules.
  UnifiedEmployeeRecord upsert({
    String? id,
    required String fullName,
    required String email,
    required String phone,
    required String department,
    required String role,
    String branchName = 'HQ Office',
    bool isActive = true,
    bool mustChangePassword = true,
  }) {
    final normalizedEmail = email.trim().toLowerCase();
    final existingIdx = value.indexWhere(
      (e) =>
          (id != null && e.id == id) ||
          e.email.toLowerCase() == normalizedEmail,
    );

    final record = UnifiedEmployeeRecord(
      id: id ??
          (existingIdx != -1
              ? value[existingIdx].id
              : 'EMP-${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}'),
      fullName: fullName.trim(),
      email: normalizedEmail,
      phone: phone.trim(),
      department: department.trim(),
      role: role.trim(),
      branchName: branchName.trim(),
      isActive: isActive,
      mustChangePassword: mustChangePassword,
      createdAt:
          existingIdx != -1 ? value[existingIdx].createdAt : DateTime.now(),
    );

    final next = List<UnifiedEmployeeRecord>.from(value);
    if (existingIdx != -1) {
      next[existingIdx] = record;
    } else {
      next.insert(0, record);
    }
    value = List<UnifiedEmployeeRecord>.unmodifiable(next);
    return record;
  }

  /// Replaces the directory with records fetched from the live backend API.
  void replaceAll(List<UnifiedEmployeeRecord> records) {
    value = List<UnifiedEmployeeRecord>.unmodifiable(records);
  }
}
