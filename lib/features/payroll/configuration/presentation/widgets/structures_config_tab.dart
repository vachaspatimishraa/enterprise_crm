import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/payroll_configuration.dart';
import '../bloc/payroll_configuration_cubit.dart';
import 'config_shared_widgets.dart';

class StructuresConfigTab extends StatelessWidget {
  final PayrollConfigurationSnapshot data;
  final bool submitting;

  const StructuresConfigTab({
    super.key,
    required this.data,
    required this.submitting,
  });

  @override
  Widget build(BuildContext context) {
    final structures = data.structures;
    final componentMap = {for (final c in data.components) c.id: c};
    final activeCount = structures.where((item) => item.active).length;
    final assignedEmployees = structures.fold<int>(
      0,
      (sum, item) => sum + item.assignedEmployees,
    );

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        ConfigSectionHeader(
          title: 'Salary structures',
          subtitle:
              'Reusable pay templates that group earnings and deductions for different employee roles.',
          action: FilledButton.icon(
            onPressed: submitting ? null : () => _openStructureDialog(context),
            icon: const Icon(Icons.add),
            label: const Text('New structure'),
          ),
        ),
        const SizedBox(height: 14),
        ConfigStatBar(
          items: [
            ConfigStatItem(
              label: 'Templates',
              value: '${structures.length}',
              icon: Icons.account_tree_outlined,
            ),
            ConfigStatItem(
              label: 'Active',
              value: '$activeCount',
              icon: Icons.check_circle_outline,
            ),
            ConfigStatItem(
              label: 'Employees assigned',
              value: '$assignedEmployees',
              icon: Icons.people_outline,
            ),
          ],
        ),
        const SizedBox(height: 14),
        if (structures.isEmpty)
          ConfigEmptyCard(
            icon: Icons.account_tree_outlined,
            title: 'No salary structures yet',
            subtitle:
                'Create a salary structure template to bundle earnings and deductions.',
            action: FilledButton.icon(
              onPressed: submitting
                  ? null
                  : () => _openStructureDialog(context),
              icon: const Icon(Icons.add),
              label: const Text('Create structure'),
            ),
          )
        else
          for (final structure in structures)
            _StructureCard(
              structure: structure,
              components: [
                for (final id in structure.componentIds)
                  if (componentMap[id] != null) componentMap[id]!,
              ],
              submitting: submitting,
              onEdit: () => _openStructureDialog(context, existing: structure),
              onToggleActive: (active) => context
                  .read<PayrollConfigurationCubit>()
                  .toggleStructureActive(structure, active),
              onDelete: () => _deleteStructure(context, structure),
            ),
      ],
    );
  }

  Future<void> _openStructureDialog(
    BuildContext context, {
    SalaryStructureSummary? existing,
  }) async {
    final cubit = context.read<PayrollConfigurationCubit>();
    final saved = await showDialog<SalaryStructureSummary>(
      context: context,
      builder: (_) => _StructureEditorDialog(
        existing: existing,
        availableComponents: data.components,
      ),
    );
    if (saved == null) return;
    if (existing == null) {
      await cubit.createStructure(
        name: saved.name,
        description: saved.description,
        componentIds: saved.componentIds,
        active: saved.active,
      );
    } else {
      await cubit.updateStructure(saved);
    }
  }

  Future<void> _deleteStructure(
    BuildContext context,
    SalaryStructureSummary structure,
  ) async {
    final cubit = context.read<PayrollConfigurationCubit>();
    final confirmed = await confirmConfigDelete(
      context,
      title: 'Delete ${structure.name}?',
      message: structure.assignedEmployees > 0
          ? '${structure.assignedEmployees} employees currently use this template. Structures assigned as a pay group default must be unassigned first.'
          : 'This removes the salary structure template from payroll configuration.',
    );
    if (!confirmed) return;
    await cubit.deleteStructure(structure.id);
  }
}

class _StructureCard extends StatelessWidget {
  final SalaryStructureSummary structure;
  final List<SalaryComponent> components;
  final bool submitting;
  final VoidCallback onEdit;
  final ValueChanged<bool> onToggleActive;
  final VoidCallback onDelete;

  const _StructureCard({
    required this.structure,
    required this.components,
    required this.submitting,
    required this.onEdit,
    required this.onToggleActive,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return Card(
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: scheme.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CircleAvatar(
                  backgroundColor: structure.active
                      ? scheme.primaryContainer
                      : scheme.surfaceContainerHighest,
                  child: Icon(
                    Icons.account_tree_outlined,
                    size: 20,
                    color: structure.active
                        ? scheme.onPrimaryContainer
                        : scheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            structure.name,
                            style: textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          ConfigBadge(
                            label: structure.active ? 'Active' : 'Inactive',
                            tone: structure.active
                                ? ConfigBadgeTone.success
                                : ConfigBadgeTone.neutral,
                          ),
                          ConfigBadge(
                            label:
                                '${structure.assignedEmployees} ${structure.assignedEmployees == 1 ? 'employee' : 'employees'}',
                            icon: Icons.people_outline,
                          ),
                        ],
                      ),
                      if (structure.description.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text(
                          structure.description,
                          style: textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Switch(
                  value: structure.active,
                  onChanged: submitting ? null : onToggleActive,
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              'Included components (${components.length})',
              style: textTheme.labelMedium?.copyWith(
                color: scheme.onSurfaceVariant,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
            if (components.isEmpty)
              Text(
                'No components assigned yet. Click Edit to add components.',
                style: textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              )
            else
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final component in components)
                    ConfigBadge(
                      label: '${component.code} · ${component.calculationSummary}',
                      tone: switch (component.kind) {
                        SalaryComponentKind.earning => ConfigBadgeTone.success,
                        SalaryComponentKind.deduction =>
                          ConfigBadgeTone.warning,
                        SalaryComponentKind.employerContribution =>
                          ConfigBadgeTone.primary,
                      },
                    ),
                ],
              ),
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton.icon(
                  onPressed: submitting ? null : onEdit,
                  icon: const Icon(Icons.edit_outlined, size: 18),
                  label: const Text('Edit template'),
                ),
                IconButton(
                  tooltip: 'Delete structure',
                  onPressed: submitting ? null : onDelete,
                  icon: Icon(
                    Icons.delete_outline,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _StructureEditorDialog extends StatefulWidget {
  final SalaryStructureSummary? existing;
  final List<SalaryComponent> availableComponents;

  const _StructureEditorDialog({
    this.existing,
    required this.availableComponents,
  });

  @override
  State<_StructureEditorDialog> createState() => _StructureEditorDialogState();
}

class _StructureEditorDialogState extends State<_StructureEditorDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _descriptionController;
  late final Set<String> _selectedComponentIds;
  late bool _active;
  String? _componentError;

  bool get _isEditing => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    _nameController = TextEditingController(text: existing?.name ?? '');
    _descriptionController = TextEditingController(
      text: existing?.description ?? '',
    );
    _selectedComponentIds = Set<String>.from(
      existing?.componentIds ?? const <String>[],
    );
    _active = existing?.active ?? true;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return AlertDialog(
      title: Text(
        _isEditing ? 'Edit salary structure' : 'New salary structure',
      ),
      content: SingleChildScrollView(
        child: SizedBox(
          width: 480,
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextFormField(
                  controller: _nameController,
                  decoration: const InputDecoration(
                    labelText: 'Structure name',
                    hintText: 'e.g. Engineering Staff',
                  ),
                  validator: (value) => (value?.trim().isEmpty ?? true)
                      ? 'Enter a structure name.'
                      : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _descriptionController,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: 'Description (optional)',
                    hintText: 'Who uses this pay template?',
                  ),
                ),
                const SizedBox(height: 8),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Active template'),
                  subtitle: const Text('Allow assigning to new employees'),
                  value: _active,
                  onChanged: (value) => setState(() => _active = value),
                ),
                const Divider(),
                const SizedBox(height: 6),
                Text(
                  'Select salary components (${_selectedComponentIds.length} selected)',
                  style: Theme.of(
                    context,
                  ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
                ),
                if (_componentError != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    _componentError!,
                    style: Theme.of(
                      context,
                    ).textTheme.bodySmall?.copyWith(color: scheme.error),
                  ),
                ],
                const SizedBox(height: 8),
                for (final component in widget.availableComponents)
                  CheckboxListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    value: _selectedComponentIds.contains(component.id),
                    title: Text('${component.name} (${component.code})'),
                    subtitle: Text(
                      '${component.kind.label} • ${component.calculationSummary}',
                    ),
                    onChanged: (checked) {
                      setState(() {
                        _componentError = null;
                        if (checked ?? false) {
                          _selectedComponentIds.add(component.id);
                        } else {
                          _selectedComponentIds.remove(component.id);
                        }
                      });
                    },
                  ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () {
            final validForm = _formKey.currentState?.validate() ?? false;
            if (_selectedComponentIds.isEmpty) {
              setState(
                () => _componentError = 'Select at least one salary component.',
              );
              return;
            }
            if (!validForm) return;
            final existing = widget.existing;
            Navigator.pop(
              context,
              SalaryStructureSummary(
                id: existing?.id ?? '',
                name: _nameController.text.trim(),
                description: _descriptionController.text.trim(),
                componentIds: widget.availableComponents
                    .where((c) => _selectedComponentIds.contains(c.id))
                    .map((c) => c.id)
                    .toList(),
                assignedEmployees: existing?.assignedEmployees ?? 0,
                active: _active,
              ),
            );
          },
          child: Text(_isEditing ? 'Save changes' : 'Create'),
        ),
      ],
    );
  }
}
