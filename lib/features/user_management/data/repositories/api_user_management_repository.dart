import 'package:dio/dio.dart';

import '../../../../core/services/employee_directory_service.dart';
import '../../../auth/domain/entities/account_type.dart';
import '../../../auth/domain/entities/crm_module.dart';
import '../../domain/entities/managed_user.dart';
import '../../domain/entities/user_account_status.dart';
import '../../domain/inputs/create_managed_user_input.dart';
import '../../domain/inputs/update_managed_user_input.dart';
import '../../domain/repositories/user_management_repository.dart';

/// Live REST API implementation of [UserManagementRepository].
///
/// Automatically keeps [EmployeeDirectoryService.instance] in sync so every
/// user created/updated in User & Access immediately appears across Tasks,
/// Leads, Calling, and Attendance.
class ApiUserManagementRepository implements UserManagementRepository {
  final Dio dio;

  ApiUserManagementRepository({required this.dio});

  String _err(Object e, String fallback) {
    if (e is DioException) {
      final data = e.response?.data;
      if (data is Map && data['message'] != null) {
        final msg = data['message'];
        if (msg is List && msg.isNotEmpty) return msg.first.toString();
        return msg.toString();
      }
    }
    return fallback;
  }

  ManagedUser _map(Map<String, dynamic> json) {
    final roleStr = (json['role'] as String? ?? 'EMPLOYEE').toUpperCase();
    final isAdmin = roleStr == 'SUPER_ADMIN' || roleStr == 'ADMIN';
    final rawModules = (json['modules'] as List<dynamic>? ?? const [])
        .map((e) => e.toString())
        .toSet();
    final modules = CrmModule.values
        .where((m) => isAdmin || rawModules.contains(m.name))
        .toSet();
    final permissions = (json['permissions'] as List<dynamic>? ?? const [])
        .map((e) => e.toString())
        .toSet();
    final isActive = json['isActive'] != false;

    return ManagedUser(
      id: (json['id'] ?? '').toString(),
      userId: (json['userId'] ?? json['email'] ?? '').toString(),
      displayName: (json['fullName'] ?? '').toString(),
      accountType: isAdmin ? AccountType.admin : AccountType.user,
      modules: modules,
      permissions: permissions,
      status: isActive ? UserAccountStatus.active : UserAccountStatus.disabled,
    );
  }

  void _syncToDirectory(List<Map<String, dynamic>> rawUsers) {
    EmployeeDirectoryService.instance.replaceAll(
      rawUsers
          .map(
            (e) => UnifiedEmployeeRecord(
              id: (e['id'] ?? '').toString(),
              fullName: (e['fullName'] ?? '').toString(),
              email: (e['email'] ?? '').toString(),
              phone: (e['phone'] ?? '').toString(),
              department: (e['department'] ?? 'General').toString(),
              role: (e['role'] ?? 'EMPLOYEE').toString(),
              isActive: e['isActive'] != false,
              mustChangePassword: e['mustChangePassword'] == true,
              createdAt:
                  DateTime.tryParse((e['createdAt'] ?? '').toString()) ??
                  DateTime.now(),
            ),
          )
          .toList(growable: false),
    );
  }

  @override
  Future<List<ManagedUser>> getUsers() async {
    try {
      final res = await dio.get<List<dynamic>>('/users');
      final raw = (res.data ?? const [])
          .whereType<Map<String, dynamic>>()
          .toList(growable: false);
      _syncToDirectory(raw);
      return raw.map(_map).toList(growable: false);
    } catch (e) {
      throw UserManagementException(_err(e, 'Failed to load users'));
    }
  }

  @override
  Future<ManagedUser?> getUserById(String id) async {
    try {
      final res = await dio.get<Map<String, dynamic>>('/users/$id');
      return res.data == null ? null : _map(res.data!);
    } on DioException catch (e) {
      if (e.response?.statusCode == 404) return null;
      throw UserManagementException(_err(e, 'Failed to load user'));
    }
  }

  @override
  Future<ManagedUser?> findUserByUserId(String userId) async {
    final users = await getUsers();
    final target = userId.trim().toLowerCase();
    for (final u in users) {
      if (u.userId.toLowerCase() == target) return u;
    }
    return null;
  }

  @override
  Future<ManagedUser> createUser(
    CreateManagedUserInput input, {
    required String temporaryPassword,
  }) async {
    try {
      final rawEmail = (input.email ?? '').trim().toLowerCase();
      final email = rawEmail.isNotEmpty
          ? rawEmail
          : (input.userId.contains('@')
                ? input.userId.trim().toLowerCase()
                : '${input.userId.trim().toLowerCase()}@tvecrm.com');
      final res = await dio.post<Map<String, dynamic>>(
        '/users',
        data: {
          'userId': input.userId.trim().toLowerCase(),
          'email': email,
          'fullName': input.displayName.trim(),
          if (input.phone != null && input.phone!.trim().isNotEmpty)
            'phone': input.phone!.trim(),
          'department': (input.department ?? 'General').trim(),
          'role': input.role ?? 'EMPLOYEE',
          'modules': input.modules.map((m) => m.name).toList(),
          'permissions': input.permissions.toList(),
          'temporaryPassword': temporaryPassword,
        },
      );
      final data = res.data!;
      EmployeeDirectoryService.instance.upsert(
        id: (data['id'] ?? '').toString(),
        fullName: (data['fullName'] ?? input.displayName).toString(),
        email: (data['email'] ?? email).toString(),
        phone: (data['phone'] ?? '').toString(),
        department: (data['department'] ?? 'General').toString(),
        role: (data['role'] ?? 'FIELD_SALES').toString(),
      );
      return _map(data);
    } catch (e) {
      throw UserManagementException(_err(e, 'Failed to create user'));
    }
  }

  @override
  Future<ManagedUser> updateUser(UpdateManagedUserInput input) async {
    try {
      final res = await dio.patch<Map<String, dynamic>>(
        '/users/${input.id}',
        data: {
          'fullName': input.displayName.trim(),
          'modules': input.modules.map((m) => m.name).toList(),
          'permissions': input.permissions.toList(),
        },
      );
      return _map(res.data!);
    } catch (e) {
      throw UserManagementException(_err(e, 'Failed to update user'));
    }
  }

  @override
  Future<ManagedUser> setUserStatus({
    required String id,
    required UserAccountStatus status,
  }) async {
    try {
      final res = await dio.patch<Map<String, dynamic>>(
        '/users/$id/status',
        data: {'isActive': status == UserAccountStatus.active},
      );
      return _map(res.data!);
    } catch (e) {
      throw UserManagementException(_err(e, 'Failed to update user status'));
    }
  }

  @override
  Future<void> resetPassword({
    required String id,
    required String newPassword,
  }) async {
    try {
      await dio.post<void>(
        '/users/$id/reset-password',
        data: {'newPassword': newPassword},
      );
    } catch (e) {
      throw UserManagementException(_err(e, 'Failed to reset password'));
    }
  }

  /// Permanently removes (or archives if historical CRM records exist) a user
  /// from the company directory and syncs [EmployeeDirectoryService].
  Future<void> deleteUser(String id) async {
    try {
      await dio.delete<void>('/users/$id');
      await getUsers();
    } catch (e) {
      throw UserManagementException(_err(e, 'Failed to delete user'));
    }
  }
}
