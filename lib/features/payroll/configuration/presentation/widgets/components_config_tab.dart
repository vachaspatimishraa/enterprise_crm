import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/payroll_configuration.dart';
import '../bloc/payroll_configuration_cubit.dart';
import 'config_shared_widgets.dart';

class ComponentsConfigTab extends StatefulWidget {
  final PayrollConfigurationSnapshot data;
  final bool submitting;

  const ComponentsConfigTab({
    super.key,
    required this.data,
    required this.submitting,
  });

  @override
  State<ComponentsConfigTab> createState() => _ComponentsConfigTabState();
}

class _ComponentsConfigTabState extends State<ComponentsConfigTab> {
  SalaryComponentKind? _filterKind;

  @override
  Widget build(BuildContext context) {
    final components = widget.data.components;
    final filtered = _filterKind == null
        ? components
        : components.where((item) => item.kind == _filterKind).toList();
    final earningsCount = components
        .where((item) => item.kind == SalaryComponentKind.earning)
        .length;
    final deductionsCount = components
        .where((item) => item.kind == SalaryComponentKind.deduction)
        .length;
    final activeCount = components.where((item) => item.active).length;

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        ConfigSectionHeader(
          title: 'Salary components',
          subtitle:
              'Define earnings, deductions, and employer benefits used in salary templates and payslips.',
          action: FilledButton.icon(
            onPressed: widget.submitting
                ? null
                : () => _openComponentDialog(context),
            icon: const Icon(Icons.add),
            label: const Text('New component'),
          ),
        ),
        const SizedBox(height: 14),
        ConfigStatBar(
          items: [
            ConfigStatItem(
              label: 'Total',
              value: '${components.length}',
              icon: Icons.layers_outlined,
            ),
            ConfigStatItem(
              label: 'Earnings',
              value: '$earningsCount',
              icon: Icons.add_circle_outline,
            ),
            ConfigStatItem(
              label: 'Deductions',
              value: '$deductionsCount',
              icon: Icons.remove_circle_outline,
            ),
            ConfigStatItem(
              label: 'Active',
              value: '$activeCount',
              icon: Icons.check_circle_outline,
            ),
          ],
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            FilterChip(
              label: const Text('All'),
              selected: _filterKind == null,
              onSelected: (_) => setState(() => _filterKind = null),
            ),
            for (final kind in SalaryComponentKind.values)
              FilterChip(
                label: Text(kind.label),
                selected: _filterKind == kind,
                onSelected: (_) => setState(
                  () => _filterKind = _filterKind == kind ? null : kind,
                ),
              ),
          ],
        ),
        const SizedBox(height: 14),
        if (filtered.isEmpty)
          ConfigEmptyCard(
            icon: Icons.layers_clear_outlined,
            title: 'No components match this filter',
            subtitle:
                'Add a new salary component or switch the filter above.',
            action: OutlinedButton(
              onPressed: () => setState(() => _filterKind = null),
              child: const Text('Show all components'),
            ),
          )
        else
          for (final component in filtered)
            _ComponentCard(
              component: component,
              submitting: widget.submitting,
              onEdit: () =>
                  _openComponentDialog(context, existing: component),
              onToggleActive: (active) => context
                  .read<PayrollConfigurationCubit>()
                  .toggleComponentActive(component, active),
              onDelete: () => _deleteComponent(context, component),
            ),
      ],
    );
  }

  Future<void> _openComponentDialog(
    BuildContext context, {
    SalaryComponent? existing,
  }) async {
    final cubit = context.read<PayrollConfigurationCubit>();
    final saved = await showDialog<SalaryComponent>(
      context: context,
      builder: (_) => _ComponentEditorDialog(existing: existing),
    );
    if (saved == null) return;
    if (existing == null) {
      await cubit.createComponent(
        code: saved.code,
        name: saved.name,
        kind: saved.kind,
        calculationType: saved.calculationType,
        defaultValue: saved.defaultValue,
        taxable: saved.taxable,
        showOnPayslip: saved.showOnPayslip,
        active: saved.active,
        effectiveFrom: saved.effectiveFrom,
        description: saved.description,
      );
    } else {
      await cubit.updateComponent(saved);
    }
  }

  Future<void> _deleteComponent(
    BuildContext context,
    SalaryComponent component,
  ) async {
    final cubit = context.read<PayrollConfigurationCubit>();
    final confirmed = await confirmConfigDelete(
      context,
      title: 'Delete ${component.name}?',
      message:
          'This removes ${component.code} from available salary components. Components currently used in a salary structure must be unassigned first.',
    );
    if (!confirmed) return;
    await cubit.deleteComponent(component.id);
  }
}

class _ComponentCard extends StatelessWidget {
  final SalaryComponent component;
  final bool submitting;
  final VoidCallback onEdit;
  final ValueChanged<bool> onToggleActive;
  final VoidCallback onDelete;

  const _ComponentCard({
    required this.component,
    required this.submitting,
    required this.onEdit,
    required this.onToggleActive,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final (kindTone, kindIcon) = switch (component.kind) {
      SalaryComponentKind.earning => (
        ConfigBadgeTone.success,
        Icons.trending_up_outlined,
      ),
      SalaryComponentKind.deduction => (
        ConfigBadgeTone.warning,
        Icons.trending_down_outlined,
      ),
      SalaryComponentKind.employerContribution => (
        ConfigBadgeTone.primary,
        Icons.apartment_outlined,
      ),
    };

    return Card(
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 10),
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
                  backgroundColor: component.active
                      ? scheme.primaryContainer
                      : scheme.surfaceContainerHighest,
                  child: Icon(
                    kindIcon,
                    size: 20,
                    color: component.active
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
                            component.name,
                            style: textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          ConfigBadge(label: component.code),
                          ConfigBadge(
                            label: component.kind.label,
                            tone: kindTone,
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '${component.calculationSummary} • Effective ${formatConfigDate(component.effectiveFrom)}',
                        style: textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      if (component.description.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          component.description,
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
                  value: component.active,
                  onChanged: submitting ? null : onToggleActive,
                ),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              alignment: WrapAlignment.spaceBetween,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    ConfigBadge(
                      label: component.taxable ? 'Taxable' : 'Tax-exempt',
                      tone: component.taxable
                          ? ConfigBadgeTone.warning
                          : ConfigBadgeTone.neutral,
                    ),
                    ConfigBadge(
                      label: component.showOnPayslip
                          ? 'Shown on payslip'
                          : 'Hidden on payslip',
                    ),
                    ConfigBadge(
                      label: component.active ? 'Active' : 'Inactive',
                      tone: component.active
                          ? ConfigBadgeTone.success
                          : ConfigBadgeTone.neutral,
                    ),
                  ],
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextButton.icon(
                      onPressed: submitting ? null : onEdit,
                      icon: const Icon(Icons.edit_outlined, size: 18),
                      label: const Text('Edit'),
                    ),
                    IconButton(
                      tooltip: 'Delete component',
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
          ],
        ),
      ),
    );
  }
}

class _ComponentEditorDialog extends StatefulWidget {
  final SalaryComponent? existing;

  const _ComponentEditorDialog({this.existing});

  @override
  State<_ComponentEditorDialog> createState() => _ComponentEditorDialogState();
}

class _ComponentEditorDialogState extends State<_ComponentEditorDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _codeController;
  late final TextEditingController _nameController;
  late final TextEditingController _valueController;
  late final TextEditingController _descriptionController;
  late SalaryComponentKind _kind;
  late ComponentCalculationType _calculationType;
  late bool _taxable;
  late bool _showOnPayslip;
  late bool _active;
  late DateTime _effectiveFrom;

  bool get _isEditing => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    _codeController = TextEditingController(text: existing?.code ?? '');
    _nameController = TextEditingController(text: existing?.name ?? '');
    final initialValue = existing?.defaultValue ?? 0;
    _valueController = TextEditingController(
      text: initialValue == 0
          ? ''
          : (initialValue == initialValue.roundToDouble()
                ? initialValue.toStringAsFixed(0)
                : initialValue.toString()),
    );
    _descriptionController = TextEditingController(
      text: existing?.description ?? '',
    );
    _kind = existing?.kind ?? SalaryComponentKind.earning;
    _calculationType =
        existing?.calculationType ?? ComponentCalculationType.fixedAmount;
    _taxable = existing?.taxable ?? true;
    _showOnPayslip = existing?.showOnPayslip ?? true;
    _active = existing?.active ?? true;
    _effectiveFrom = existing?.effectiveFrom ?? DateTime(2026, 11);
  }

  @override
  void dispose() {
    _codeController.dispose();
    _nameController.dispose();
    _valueController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isPercent = _calculationType != ComponentCalculationType.fixedAmount;
    return AlertDialog(
      title: Text(
        _isEditing ? 'Edit salary component' : 'New salary component',
      ),
      content: SingleChildScrollView(
        child: SizedBox(
          width: 460,
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: _codeController,
                  decoration: const InputDecoration(
                    labelText: 'Component code',
                    hintText: 'e.g. BONUS, HRA, PF-EE',
                  ),
                  textCapitalization: TextCapitalization.characters,
                  validator: (value) => (value?.trim().isEmpty ?? true)
                      ? 'Enter a component code.'
                      : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _nameController,
                  decoration: const InputDecoration(
                    labelText: 'Name',
                    hintText: 'e.g. Performance Bonus',
                  ),
                  validator: (value) => (value?.trim().isEmpty ?? true)
                      ? 'Enter a component name.'
                      : null,
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<SalaryComponentKind>(
                  initialValue: _kind,
                  decoration: const InputDecoration(labelText: 'Type'),
                  items: [
                    for (final value in SalaryComponentKind.values)
                      DropdownMenuItem(value: value, child: Text(value.label)),
                  ],
                  onChanged: (value) {
                    if (value != null) setState(() => _kind = value);
                  },
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<ComponentCalculationType>(
                  initialValue: _calculationType,
                  decoration: const InputDecoration(
                    labelText: 'Calculation method',
                  ),
                  items: [
                    for (final type in ComponentCalculationType.values)
                      DropdownMenuItem(value: type, child: Text(type.label)),
                  ],
                  onChanged: (value) {
                    if (value != null) {
                      setState(() => _calculationType = value);
                    }
                  },
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _valueController,
                  decoration: InputDecoration(
                    labelText: isPercent
                        ? 'Default percentage (%)'
                        : 'Default monthly amount (₹)',
                    hintText: isPercent ? 'e.g. 40' : 'e.g. 2500',
                    prefixText: isPercent ? null : '₹ ',
                    suffixText: isPercent ? '%' : null,
                  ),
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  validator: (value) {
                    final raw = value?.trim() ?? '';
                    if (raw.isEmpty) return null;
                    final parsed = double.tryParse(raw);
                    if (parsed == null || parsed < 0) {
                      return 'Enter a valid non-negative number.';
                    }
                    if (isPercent && parsed > 100) {
                      return 'Percentage cannot exceed 100%.';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 12),
                ConfigDateField(
                  label: 'Effective from',
                  value: _effectiveFrom,
                  onChanged: (date) => setState(() => _effectiveFrom = date),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _descriptionController,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: 'Description (optional)',
                    hintText: 'Short note explaining when this applies',
                  ),
                ),
                const SizedBox(height: 6),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Taxable'),
                  subtitle: const Text('Include in taxable income calculation'),
                  value: _taxable,
                  onChanged: (value) => setState(() => _taxable = value),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Show on payslip'),
                  subtitle: const Text(
                    'Display as a line item on employee payslips',
                  ),
                  value: _showOnPayslip,
                  onChanged: (value) => setState(() => _showOnPayslip = value),
                ),
                if (_isEditing)
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Active'),
                    subtitle: const Text('Available for salary structures'),
                    value: _active,
                    onChanged: (value) => setState(() => _active = value),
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
            if (!(_formKey.currentState?.validate() ?? false)) return;
            final parsedValue =
                double.tryParse(_valueController.text.trim()) ?? 0;
            final existing = widget.existing;
            Navigator.pop(
              context,
              SalaryComponent(
                id: existing?.id ?? '',
                code: _codeController.text.trim().toUpperCase(),
                name: _nameController.text.trim(),
                kind: _kind,
                calculationType: _calculationType,
                defaultValue: parsedValue,
                taxable: _taxable,
                showOnPayslip: _showOnPayslip,
                active: _active,
                effectiveFrom: _effectiveFrom,
                description: _descriptionController.text.trim(),
              ),
            );
          },
          child: Text(_isEditing ? 'Save changes' : 'Create'),
        ),
      ],
    );
  }
}
