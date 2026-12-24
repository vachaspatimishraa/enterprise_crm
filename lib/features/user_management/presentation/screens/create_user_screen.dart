import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../features/auth/domain/entities/crm_module.dart';
import '../../../../features/auth/domain/entities/current_user.dart';
import '../../data/mock/mock_permission_catalog.dart';
import '../../domain/inputs/create_managed_user_input.dart';
import '../../domain/repositories/user_management_repository.dart';
import '../widgets/hybrid_module_permission_dropdown.dart';

/// Admin-only screen for creating new standard user accounts with assigned
/// modules and permissions.
class CreateUserScreen extends StatefulWidget {
  final CurrentUser currentUser;
  final UserManagementRepository? repository;

  const CreateUserScreen({
    super.key,
    required this.currentUser,
    this.repository,
  });

  @override
  State<CreateUserScreen> createState() => _CreateUserScreenState();
}

class _CreateUserScreenState extends State<CreateUserScreen> {
  final _formKey = GlobalKey<FormState>();
  final _userIdController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();
  final _displayNameController = TextEditingController();
  final _passwordController = TextEditingController();
  String _selectedDepartment = 'Lead';

  static const List<String> _departments = [
    'Lead',
    'Sales',
    'Calling',
    'Management',
    'HR',
    'Payroll',
    'Warehouse',
    'Procurement',
    'Dispatch',
    'Vendor Management',
    'Finance',
  ];

  final Set<CrmModule> _selectedModules = {};
  final Set<String> _selectedPermissions = {};

  bool _obscurePassword = true;
  bool _isSubmitting = false;
  String? _errorMessage;

  @override
  void dispose() {
    _userIdController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _displayNameController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _applyDepartmentDefaults(String dept) {
    final lower = dept.toLowerCase();
    _selectedModules.clear();
    _selectedPermissions.clear();
    if (lower.contains('lead') || lower.contains('sales')) {
      _selectedModules.addAll([CrmModule.leadManagement, CrmModule.calling]);
      _selectedPermissions.addAll([
        'lead.view_assigned',
        'lead.update',
        'calling.use',
        'calling.view',
        'calling.record_outcome',
        'calling.history.view',
        'calling.followup.manage',
      ]);
    } else if (lower.contains('call')) {
      _selectedModules.addAll([CrmModule.calling, CrmModule.leadManagement]);
      _selectedPermissions.addAll([
        'lead.view_assigned',
        'calling.use',
        'calling.view',
        'calling.record_outcome',
        'calling.history.view',
        'calling.followup.manage',
      ]);
    } else if (lower.contains('warehouse')) {
      _selectedModules.add(CrmModule.inventory);
      _selectedPermissions.add('inventory.view');
    } else if (lower.contains('dispatch')) {
      _selectedModules.add(CrmModule.dispatch);
      _selectedPermissions.add('dispatch.view');
    } else if (lower.contains('procure')) {
      _selectedModules.add(CrmModule.purchase);
      _selectedPermissions.add('purchase.view');
    } else if (lower.contains('vendor')) {
      _selectedModules.add(CrmModule.vendorManagement);
      _selectedPermissions.add('vendor.view');
    } else if (lower.contains('hr') || lower.contains('payroll')) {
      _selectedModules.add(CrmModule.hrPayroll);
      _selectedPermissions.add('hr.view');
    }
  }

  void _toggleModule(CrmModule module) {
    setState(() {
      if (_selectedModules.contains(module)) {
        _selectedModules.remove(module);
        // Deselecting a module immediately clears its permissions
        _selectedPermissions.removeWhere(
          (p) => MockPermissionCatalog.getModuleForPermission(p) == module,
        );
      } else {
        _selectedModules.add(module);
      }
    });
  }

  void _togglePermission(String permissionId) {
    setState(() {
      if (_selectedPermissions.contains(permissionId)) {
        _selectedPermissions.remove(permissionId);
      } else {
        _selectedPermissions.add(permissionId);
      }
    });
  }

  void _toggleAllForModule(CrmModule module) {
    setState(() {
      final moduleDefs = MockPermissionCatalog.definitions
          .where((d) => d.module == module)
          .map((d) => d.id)
          .toSet();

      final isAllChecked = moduleDefs.isNotEmpty &&
          moduleDefs.every((p) => _selectedPermissions.contains(p));

      if (isAllChecked) {
        _selectedPermissions.removeAll(moduleDefs);
      } else {
        _selectedPermissions.addAll(moduleDefs);
      }
    });
  }

  Future<void> _handleSave() async {
    if (_isSubmitting) return;

    setState(() {
      _errorMessage = null;
    });

    final isValid = _formKey.currentState?.validate() ?? false;
    if (!isValid) return;

    final trimmedUserId = _userIdController.text.trim();
    final trimmedDisplayName = _displayNameController.text.trim();
    final trimmedPassword = _passwordController.text.trim();

    if (trimmedUserId.isEmpty ||
        trimmedDisplayName.isEmpty ||
        trimmedPassword.isEmpty) {
      setState(() {
        _errorMessage = 'All required fields must be provided.';
      });
      return;
    }

    setState(() {
      _isSubmitting = true;
    });

    try {
      final repo =
          widget.repository ?? context.read<UserManagementRepository>();
      final input = CreateManagedUserInput(
        userId: trimmedUserId,
        displayName: trimmedDisplayName,
        email: _emailController.text.trim(),
        phone: _phoneController.text.trim(),
        department: _selectedDepartment,
        role: _selectedDepartment == 'Management'
            ? 'MANAGER'
            : (_selectedDepartment == 'Lead' || _selectedDepartment == 'Sales')
            ? 'FIELD_SALES'
            : 'EMPLOYEE',
        modules: _selectedModules,
        permissions: _selectedPermissions,
      );

      await repo.createUser(input, temporaryPassword: trimmedPassword);

      if (mounted) {
        Navigator.of(context).pop(true);
      }
    } on UserManagementException catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = e.message;
          _isSubmitting = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _errorMessage =
              'An unexpected error occurred while creating the user.';
          _isSubmitting = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    // Route guard: only administrators may access this screen
    if (!widget.currentUser.isAdmin) {
      return Scaffold(
        key: const Key('create_user_unauthorized_screen'),
        appBar: AppBar(title: const Text('Access Denied')),
        body: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.gpp_bad_outlined,
                  size: 56,
                  color: Colors.redAccent,
                  key: Key('create_user_unauthorized_icon'),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Access Restricted',
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                const Text(
                  'You do not have administrative privileges to create users.',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 24),
                ElevatedButton.icon(
                  key: const Key('create_user_unauthorized_back_button'),
                  onPressed: () => Navigator.of(context).pop(false),
                  icon: const Icon(Icons.arrow_back),
                  label: const Text('Return'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final width = MediaQuery.of(context).size.width;

    return Scaffold(
      key: const Key('create_user_screen'),
      appBar: AppBar(title: const Text('Create User'), elevation: 0),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.symmetric(
            horizontal: width < 600 ? 16.0 : 24.0,
            vertical: 20.0,
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 800),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'ACCOUNT DETAILS',
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: colorScheme.primary,
                        letterSpacing: 0.5,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'All accounts created here are assigned Standard User permissions.',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 16),

                    if (_errorMessage != null) ...[
                      Container(
                        key: const Key('create_user_error_banner'),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: colorScheme.errorContainer,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: colorScheme.error),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.error_outline,
                              color: colorScheme.onErrorContainer,
                              size: 20,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                _errorMessage!,
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  color: colorScheme.onErrorContainer,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                    ],

                    Card(
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                        side: BorderSide(color: colorScheme.outlineVariant),
                      ),
                      color: colorScheme.surfaceContainerLowest,
                      child: Padding(
                        padding: const EdgeInsets.all(20.0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // User ID
                            TextFormField(
                              key: const Key('create_user_id_field'),
                              controller: _userIdController,
                              decoration: const InputDecoration(
                                labelText: 'User ID *',
                                hintText: 'e.g. jsmith, sales_01',
                                helperText:
                                    'Unique login handle (case-insensitive, cannot be changed later)',
                                prefixIcon: Icon(Icons.alternate_email),
                                border: OutlineInputBorder(),
                              ),
                              validator: (val) {
                                if (val == null || val.trim().isEmpty) {
                                  return 'User ID is required.';
                                }
                                return null;
                              },
                            ),
                            const SizedBox(height: 16),

                            // Display Name
                            TextFormField(
                              key: const Key('create_user_display_name_field'),
                              controller: _displayNameController,
                              decoration: const InputDecoration(
                                labelText: 'Display Name *',
                                hintText: 'e.g. Jane Smith',
                                helperText:
                                    'Full name displayed in the CRM header and records',
                                prefixIcon: Icon(Icons.badge_outlined),
                                border: OutlineInputBorder(),
                              ),
                              validator: (val) {
                                if (val == null || val.trim().isEmpty) {
                                  return 'Display Name is required.';
                                }
                                return null;
                              },
                            ),
                            const SizedBox(height: 16),

                            // Work Email
                            TextFormField(
                              key: const Key('create_user_email_field'),
                              controller: _emailController,
                              keyboardType: TextInputType.emailAddress,
                              decoration: const InputDecoration(
                                labelText: 'Work Email *',
                                hintText: 'e.g. jane@company.com',
                                helperText:
                                    'Exact email saved to profile and used for OTP password resets',
                                prefixIcon: Icon(Icons.email_outlined),
                                border: OutlineInputBorder(),
                              ),
                              validator: (val) {
                                final v = (val ?? '').trim();
                                if (v.isEmpty || !v.contains('@')) {
                                  return 'Enter a valid work email.';
                                }
                                return null;
                              },
                            ),
                            const SizedBox(height: 16),

                            // Phone & Department / Field
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: TextFormField(
                                    key: const Key('create_user_phone_field'),
                                    controller: _phoneController,
                                    keyboardType: TextInputType.phone,
                                    decoration: const InputDecoration(
                                      labelText: 'Phone Number',
                                      hintText: '+91 98000 00000',
                                      prefixIcon: Icon(Icons.phone_outlined),
                                      border: OutlineInputBorder(),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: DropdownButtonFormField<String>(
                                    key: const Key(
                                      'create_user_department_field',
                                    ),
                                    initialValue: _selectedDepartment,
                                    decoration: const InputDecoration(
                                      labelText: 'Department / Field *',
                                      prefixIcon: Icon(Icons.work_outline),
                                      border: OutlineInputBorder(),
                                    ),
                                    items: _departments
                                        .map(
                                          (d) => DropdownMenuItem(
                                            value: d,
                                            child: Text(d),
                                          ),
                                        )
                                        .toList(),
                                    onChanged: (v) {
                                      if (v != null) {
                                        setState(() {
                                          _selectedDepartment = v;
                                          if (_selectedModules.isEmpty) {
                                            _applyDepartmentDefaults(v);
                                          }
                                        });
                                      }
                                    },
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),

                            // Temporary Password
                            TextFormField(
                              key: const Key('create_user_password_field'),
                              controller: _passwordController,
                              obscureText: _obscurePassword,
                              decoration: InputDecoration(
                                labelText: 'Temporary Password *',
                                hintText: 'Enter initial password',
                                helperText:
                                    'Initial credential for first user login',
                                prefixIcon: const Icon(Icons.lock_outline),
                                suffixIcon: IconButton(
                                  key: const Key(
                                    'create_user_password_visibility_button',
                                  ),
                                  icon: Icon(
                                    _obscurePassword
                                        ? Icons.visibility_outlined
                                        : Icons.visibility_off_outlined,
                                  ),
                                  onPressed: () {
                                    setState(() {
                                      _obscurePassword = !_obscurePassword;
                                    });
                                  },
                                ),
                                border: const OutlineInputBorder(),
                              ),
                              validator: (val) {
                                if (val == null || val.trim().isEmpty) {
                                  return 'Temporary Password is required.';
                                }
                                return null;
                              },
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),

                    // Module Access & Permissions (Hybrid Searchable Dropdown)
                    Text(
                      'MODULE ACCESS & PERMISSIONS',
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: colorScheme.primary,
                        letterSpacing: 0.5,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Select modules and permissions via the hybrid dropdown, or leave empty for a normal employee (Punch In/Out & Leave only).',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 12),
                    HybridModulePermissionDropdown(
                      selectedModules: _selectedModules,
                      selectedPermissions: _selectedPermissions,
                      onToggleModule: _toggleModule,
                      onTogglePermission: _togglePermission,
                      onToggleAllForModule: _toggleAllForModule,
                      onSelectAll: () {
                        setState(() {
                          _selectedModules.addAll(CrmModule.values);
                          _selectedPermissions.addAll(
                            MockPermissionCatalog.definitions.map((d) => d.id),
                          );
                        });
                      },
                      onApplyNormalEmployeePreset: () {
                        setState(() {
                          _selectedModules.clear();
                          _selectedPermissions.clear();
                        });
                      },
                    ),
                    const SizedBox(height: 32),

                    // Actions Row
                    Wrap(
                      alignment: WrapAlignment.end,
                      spacing: 16,
                      runSpacing: 12,
                      children: [
                        OutlinedButton(
                          key: const Key('create_user_cancel_button'),
                          onPressed: _isSubmitting
                              ? null
                              : () => Navigator.of(context).pop(false),
                          child: const Text('Cancel'),
                        ),
                        ElevatedButton.icon(
                          key: const Key('create_user_submit_button'),
                          onPressed: _isSubmitting ? null : _handleSave,
                          icon: _isSubmitting
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.person_add_outlined),
                          label: const Text('Create User'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
