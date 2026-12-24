import 'package:dio/dio.dart';

import '../../../../core/security/auth_token_vault.dart';
import '../../../../core/services/employee_directory_service.dart';
import '../../../notifications/data/services/live_notification_poller.dart';
import '../../domain/entities/account_type.dart';
import '../../domain/entities/crm_module.dart';
import '../../domain/entities/current_user.dart';
import '../../domain/entities/otp_dispatch_result.dart';
import '../../domain/repositories/auth_repository.dart';

/// Live REST API implementation of [AuthRepository] backed by NestJS + Neon PostgreSQL.
class ApiAuthRepository implements AuthRepository {
  final Dio dio;
  final AuthTokenVault vault;
  final String orgSlug;
  CurrentUser? _currentUser;

  ApiAuthRepository({
    required this.dio,
    required this.vault,
    this.orgSlug = 'tve',
  });

  @override
  CurrentUser? get currentUser => _currentUser;

  String _extractMessage(Object error, String fallback) {
    if (error is DioException) {
      final data = error.response?.data;
      if (data is Map && data['message'] != null) {
        final msg = data['message'];
        if (msg is List && msg.isNotEmpty) return msg.first.toString();
        return msg.toString();
      }
      if (error.message != null && error.message!.isNotEmpty) {
        return error.message!;
      }
    }
    return fallback;
  }

  CurrentUser _mapUser(Map<String, dynamic> json) {
    final roleStr = (json['role'] as String? ?? 'EMPLOYEE').toUpperCase();
    final isAdmin = roleStr == 'SUPER_ADMIN' || roleStr == 'ADMIN';
    final rawModules = (json['modules'] as List<dynamic>? ?? const [])
        .map((e) => e.toString())
        .toSet();
    final department = (json['department'] ?? '').toString().trim();
    final deptLower = department.toLowerCase();
    final modules = CrmModule.values
        .where((m) => isAdmin || rawModules.contains(m.name))
        .toSet();
    final permissions = (json['permissions'] as List<dynamic>? ?? const [])
        .map((e) => e.toString())
        .toSet();

    // Ensure normal employees assigned to a specific field/department can view
    // and work on items assigned to them even if explicit modules weren't checked.
    if (!isAdmin && modules.isEmpty) {
      if (deptLower.contains('lead') || deptLower.contains('sales')) {
        modules.addAll([CrmModule.leadManagement, CrmModule.calling]);
        permissions.addAll([
          'lead.view_assigned',
          'lead.update',
          'calling.use',
          'calling.view',
          'calling.record_outcome',
          'calling.history.view',
          'calling.followup.manage',
        ]);
      } else if (deptLower.contains('call')) {
        modules.addAll([CrmModule.calling, CrmModule.leadManagement]);
        permissions.addAll([
          'lead.view_assigned',
          'calling.use',
          'calling.view',
          'calling.record_outcome',
          'calling.history.view',
          'calling.followup.manage',
        ]);
      } else if (deptLower.contains('warehouse') ||
          deptLower.contains('inventory')) {
        modules.add(CrmModule.inventory);
        permissions.add('inventory.view');
      } else if (deptLower.contains('dispatch')) {
        modules.add(CrmModule.dispatch);
        permissions.add('dispatch.view');
      } else if (deptLower.contains('purchase') ||
          deptLower.contains('procure')) {
        modules.add(CrmModule.purchase);
        permissions.add('purchase.view');
      } else if (deptLower.contains('vendor')) {
        modules.add(CrmModule.vendorManagement);
        permissions.add('vendor.view');
      } else if (deptLower.contains('hr') || deptLower.contains('payroll')) {
        modules.add(CrmModule.hrPayroll);
        permissions.add('hr.view');
      }
    }

    return CurrentUser(
      id: (json['sub'] ?? json['id'] ?? '').toString(),
      userId: json['userId']?.toString(),
      email: json['email']?.toString(),
      phone: json['phone']?.toString(),
      department: department.isEmpty ? null : department,
      role: roleStr,
      displayName: (json['fullName'] ?? json['displayName'] ?? '').toString(),
      accountType: isAdmin ? AccountType.admin : AccountType.user,
      modules: modules,
      permissions: permissions,
    );
  }

  @override
  Future<CurrentUser> login({
    required String userId,
    required String password,
  }) async {
    try {
      final response = await dio.post<Map<String, dynamic>>(
        '/auth/login',
        data: {
          'orgSlug': orgSlug,
          'identifier': userId.trim(),
          'password': password,
        },
      );
      final body = response.data ?? const {};
      final accessToken = body['accessToken'] as String? ?? '';
      final refreshToken = body['refreshToken'] as String?;
      final userJson = body['user'] as Map<String, dynamic>? ?? const {};
      final user = _mapUser(userJson);

      await vault.saveSession(
        accessToken: accessToken,
        refreshToken: refreshToken,
        expiresAt: DateTime.now().toUtc().add(const Duration(minutes: 14)),
        userId: user.id,
      );
      _currentUser = user;

      // Best-effort sync of company employee directory & start sound alerts
      _syncEmployees();
      LiveNotificationPoller.active?.start();
      return user;
    } catch (e) {
      throw AuthException(_extractMessage(e, 'Invalid credentials'));
    }
  }

  Future<void> _syncEmployees() async {
    try {
      final res = await dio.get<List<dynamic>>('/auth/employees');
      final list = (res.data ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(
            (e) => UnifiedEmployeeRecord(
              id: (e['id'] ?? '').toString(),
              fullName: (e['fullName'] ?? '').toString(),
              email: (e['email'] ?? '').toString(),
              phone: (e['phone'] ?? '').toString(),
              department: (e['department'] ?? 'General').toString(),
              role: (e['role'] ?? 'EMPLOYEE').toString(),
              isActive: e['isActive'] != false,
              mustChangePassword: false,
              createdAt: DateTime.now(),
            ),
          )
          .toList(growable: false);
      EmployeeDirectoryService.instance.replaceAll(list);
    } catch (_) {
      // Directory sync retries when Tasks or User Management opens.
    }
  }

  @override
  Future<void> logout() async {
    try {
      final refreshToken = await vault.getRefreshToken();
      await dio.post<void>(
        '/auth/logout',
        data: {'refreshToken': refreshToken},
      );
    } catch (_) {
      // Always clear local credentials even if network call fails.
    } finally {
      await vault.clearSession();
      _currentUser = null;
      LiveNotificationPoller.active?.stop();
      EmployeeDirectoryService.instance.replaceAll(const []);
    }
  }

  @override
  Future<OtpDispatchResult> sendPasswordResetOtp({
    required String identifier,
  }) async {
    try {
      final res = await dio.post<Map<String, dynamic>>(
        '/auth/forgot-password/otp',
        data: {'orgSlug': orgSlug, 'identifier': identifier.trim()},
      );
      final data = res.data ?? const {};
      return OtpDispatchResult(
        identifier: (data['identifier'] ?? identifier).toString(),
        maskedEmail: (data['maskedEmail'] ?? '').toString(),
        expiresAt:
            DateTime.tryParse((data['expiresAt'] ?? '').toString()) ??
            DateTime.now().add(const Duration(minutes: 10)),
        cooldownSeconds: (data['cooldownSeconds'] as num?)?.toInt() ?? 60,
      );
    } catch (e) {
      throw AuthException(
        _extractMessage(e, 'Unable to send OTP verification code'),
      );
    }
  }

  @override
  Future<bool> verifyPasswordResetOtp({
    required String identifier,
    required String otpCode,
  }) async {
    try {
      final res = await dio.post<Map<String, dynamic>>(
        '/auth/forgot-password/verify',
        data: {
          'orgSlug': orgSlug,
          'identifier': identifier.trim(),
          'otpCode': otpCode.trim(),
        },
      );
      return res.data?['valid'] == true;
    } catch (e) {
      throw AuthException(_extractMessage(e, 'Invalid or expired OTP'));
    }
  }

  @override
  Future<void> completePasswordResetWithOtp({
    required String identifier,
    required String otpCode,
    required String newPassword,
  }) async {
    try {
      await dio.post<void>(
        '/auth/forgot-password/reset',
        data: {
          'orgSlug': orgSlug,
          'identifier': identifier.trim(),
          'otpCode': otpCode.trim(),
          'newPassword': newPassword,
        },
      );
    } catch (e) {
      throw AuthException(_extractMessage(e, 'Password reset failed'));
    }
  }
}
