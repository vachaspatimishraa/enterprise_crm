import 'package:material_ui/material_ui.dart';

import '../services/employee_directory_service.dart';

/// Shared Employee / User creation & edit form used across **User & Access**,
/// **HR & Payroll**, and everywhere else in the TVE Enterprise CRM.
///
/// Guarantees one single form and one single directory record synced across
/// the whole system (Leads, Calling, Tasks, Attendance & Payroll).
class UnifiedEmployeeFormDialog extends StatefulWidget {
  final UnifiedEmployeeRecord? existing;
  final String title;

  const UnifiedEmployeeFormDialog({
    super.key,
    this.existing,
    this.title = 'Add Employee / User',
  });

  static Future<UnifiedEmployeeRecord?> show(
    BuildContext context, {
    UnifiedEmployeeRecord? existing,
    String? title,
  }) {
    return showDialog<UnifiedEmployeeRecord>(
      context: context,
      builder: (_) => UnifiedEmployeeFormDialog(
        existing: existing,
        title: title ??
            (existing == null ? 'Add Employee / User' : 'Edit Employee / User'),
      ),
    );
  }

  @override
  State<UnifiedEmployeeFormDialog> createState() =>
      _UnifiedEmployeeFormDialogState();
}

class _UnifiedEmployeeFormDialogState extends State<UnifiedEmployeeFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameCtrl;
  late final TextEditingController _emailCtrl;
  late final TextEditingController _phoneCtrl;
  late final TextEditingController _branchCtrl;
  final _passwordCtrl = TextEditingController();
  late String _department;
  late String _role;
  bool _mustChangePassword = true;

  static const _departments = [
    'Field Sales',
    'Sales',
    'HR & Operations',
    'Warehouse',
    'Procurement',
    'Finance',
    'Administration',
  ];

  static const _roles = [
    'FIELD_SALES',
    'EMPLOYEE',
    'MANAGER',
    'ADMIN',
    'SUPER_ADMIN',
  ];

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _nameCtrl = TextEditingController(text: e?.fullName ?? '');
    _emailCtrl = TextEditingController(text: e?.email ?? '');
    _phoneCtrl = TextEditingController(text: e?.phone ?? '');
    _branchCtrl = TextEditingController(text: e?.branchName ?? 'HQ Office');
    _department =
        e != null && _departments.contains(e.department) ? e.department : _departments.first;
    _role = e != null && _roles.contains(e.role) ? e.role : _roles.first;
    _mustChangePassword = e?.mustChangePassword ?? true;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _phoneCtrl.dispose();
    _branchCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    final record = EmployeeDirectoryService.instance.upsert(
      id: widget.existing?.id,
      fullName: _nameCtrl.text,
      email: _emailCtrl.text,
      phone: _phoneCtrl.text,
      department: _department,
      role: _role,
      branchName: _branchCtrl.text,
      mustChangePassword: _mustChangePassword,
    );
    Navigator.of(context).pop(record);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          '${record.fullName} synced across User & Access, HR, Leads & Tasks',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isNew = widget.existing == null;
    final theme = Theme.of(context);

    return AlertDialog(
      title: Text(widget.title),
      content: SizedBox(
        width: 460,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'One unified record — syncs automatically to User & Access, '
                  'HR & Payroll, Leads, Calling, Tasks, and Attendance.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _nameCtrl,
                  decoration: const InputDecoration(labelText: 'Full Name'),
                  validator: (v) => (v == null || v.trim().isEmpty)
                      ? 'Full name is required'
                      : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _emailCtrl,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(
                    labelText: 'Work Email (Login ID)',
                  ),
                  validator: (v) => (v == null || !v.contains('@'))
                      ? 'Valid email is required'
                      : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _phoneCtrl,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(labelText: 'Phone Number'),
                  validator: (v) => (v == null || v.trim().length < 7)
                      ? 'Phone number is required'
                      : null,
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: _department,
                        decoration:
                            const InputDecoration(labelText: 'Department'),
                        items: _departments
                            .map((d) =>
                                DropdownMenuItem(value: d, child: Text(d)))
                            .toList(),
                        onChanged: (v) =>
                            setState(() => _department = v ?? _department),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: _role,
                        decoration:
                            const InputDecoration(labelText: 'Access Role'),
                        items: _roles
                            .map((r) =>
                                DropdownMenuItem(value: r, child: Text(r)))
                            .toList(),
                        onChanged: (v) => setState(() => _role = v ?? _role),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _branchCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Assigned Branch / Geofence',
                  ),
                ),
                if (isNew) ...[
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _passwordCtrl,
                    obscureText: true,
                    decoration: const InputDecoration(
                      labelText: 'Temporary Password',
                      hintText: 'Minimum 6 characters',
                    ),
                    validator: (v) => (v == null || v.trim().length < 6)
                        ? 'Minimum 6 characters'
                        : null,
                  ),
                  const SizedBox(height: 6),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: _mustChangePassword,
                    onChanged: (v) => setState(() => _mustChangePassword = v),
                    title: const Text(
                      'Require password change on first login',
                      style: TextStyle(fontSize: 13),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(null),
          child: const Text('Cancel'),
        ),
        FilledButton.icon(
          onPressed: _save,
          icon: const Icon(Icons.sync_rounded, size: 18),
          label: Text(isNew ? 'Create & Sync' : 'Save Changes'),
        ),
      ],
    );
  }
}
