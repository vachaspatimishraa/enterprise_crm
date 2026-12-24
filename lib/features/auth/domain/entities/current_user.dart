import 'account_type.dart';
import 'crm_module.dart';

/// Represents an authenticated CRM user and their assigned access in domain scope.
class CurrentUser {
  final String id;
  final String? userId;
  final String? email;
  final String? phone;
  final String? department;
  final String? role;
  final String displayName;
  final AccountType accountType;
  final Set<CrmModule> modules;
  final Set<String> permissions;

  const CurrentUser({
    required this.id,
    this.userId,
    this.email,
    this.phone,
    this.department,
    this.role,
    required this.displayName,
    required this.accountType,
    this.modules = const {},
    this.permissions = const {},
  });

  /// Exact human-readable login ID (falls back to internal [id] for mock fixtures).
  String get effectiveUserId =>
      (userId != null && userId!.trim().isNotEmpty) ? userId! : id;

  /// Exact corporate email (empty if not provided).
  String get effectiveEmail => (email ?? '').trim();

  /// Whether this user holds global administrative privileges.
  bool get isAdmin => accountType == AccountType.admin;

  /// Whether this user is the organization's Super Admin (exempt from punching in/out).
  bool get isSuperAdmin => (role ?? '').toUpperCase() == 'SUPER_ADMIN';

  /// Whether the user has access to the specified business module.
  ///
  /// Administrators have unrestricted access to all modules.
  bool hasModule(CrmModule module) => isAdmin || modules.contains(module);

  /// Whether the user possesses the specified permission string.
  ///
  /// Administrators have unrestricted permissions.
  bool hasPermission(String permission) =>
      isAdmin || permissions.contains(permission);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is CurrentUser &&
          runtimeType == other.runtimeType &&
          id == other.id &&
          userId == other.userId &&
          email == other.email &&
          displayName == other.displayName &&
          accountType == other.accountType;

  CurrentUser copyWith({
    String? id,
    String? userId,
    String? email,
    String? phone,
    String? department,
    String? role,
    String? displayName,
    AccountType? accountType,
    Set<CrmModule>? modules,
    Set<String>? permissions,
  }) {
    return CurrentUser(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      email: email ?? this.email,
      phone: phone ?? this.phone,
      department: department ?? this.department,
      role: role ?? this.role,
      displayName: displayName ?? this.displayName,
      accountType: accountType ?? this.accountType,
      modules: modules ?? this.modules,
      permissions: permissions ?? this.permissions,
    );
  }

  @override
  int get hashCode => Object.hash(id, userId, email, displayName, accountType);
}
