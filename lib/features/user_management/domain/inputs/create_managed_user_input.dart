import '../../../auth/domain/entities/crm_module.dart';

/// Request input model for creating a new managed user / employee account.
class CreateManagedUserInput {
  final String userId;
  final String displayName;
  final String? email;
  final String? phone;
  final String? department;
  final String? role;
  final Set<CrmModule> modules;
  final Set<String> permissions;

  CreateManagedUserInput({
    required this.userId,
    required this.displayName,
    this.email,
    this.phone,
    this.department,
    this.role,
    Set<CrmModule> modules = const {},
    Set<String> permissions = const {},
  }) : modules = Set.unmodifiable(modules),
       permissions = Set.unmodifiable(permissions);
}
