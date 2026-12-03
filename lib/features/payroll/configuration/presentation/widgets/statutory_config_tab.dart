import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/payroll_configuration.dart';
import '../bloc/payroll_configuration_cubit.dart';
import 'config_shared_widgets.dart';

class StatutoryConfigTab extends StatelessWidget {
  final List<StatutoryVersionSummary> items;
  final bool submitting;

  const StatutoryConfigTab({
    super.key,
    required this.items,
    required this.submitting,
  });

  @override
  Widget build(BuildContext context) {
    final enabledCount = items.where((item) => item.current).length;
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        ConfigSectionHeader(
          title: 'Statutory & tax rules',
          subtitle:
              'Configure government payroll deductions and employer compliance rules (EPF, ESI, Professional Tax, TDS).',
          action: FilledButton.icon(
            onPressed: submitting ? null : () => _openRuleDialog(context),
            icon: const Icon(Icons.add),
            label: const Text('Add rule'),
          ),
        ),
        const SizedBox(height: 14),
        ConfigStatBar(
          items: [
            ConfigStatItem(
              label: 'Total rules',
              value: '${items.length}',
              icon: Icons.gavel_outlined,
            ),
            ConfigStatItem(
              label: 'Enabled',
              value: '$enabledCount',
              icon: Icons.verified_user_outlined,
            ),
          ],
        ),
        const SizedBox(height: 14),
        if (items.isEmpty)
          ConfigEmptyCard(
            icon: Icons.gavel_outlined,
            title: 'No statutory rules configured',
            subtitle:
                'Add EPF, ESI, or tax withholding rules to include them in payroll runs.',
            action: FilledButton.icon(
              onPressed: submitting ? null : () => _openRuleDialog(context),
              icon: const Icon(Icons.add),
              label: const Text('Add statutory rule'),
            ),
          )
        else
          for (final rule in items)
            _StatutoryRuleCard(
              rule: rule,
              submitting: submitting,
              onToggle: (enabled) => context
                  .read<PayrollConfigurationCubit>()
                  .toggleStatutoryEnabled(rule, enabled),
              onEdit: () => _openRuleDialog(context, existing: rule),
              onDelete: () => _deleteRule(context, rule),
            ),
      ],
    );
  }

  Future<void> _openRuleDialog(
    BuildContext context, {
    StatutoryVersionSummary? existing,
  }) async {
    final cubit = context.read<PayrollConfigurationCubit>();
    final saved = await showDialog<StatutoryVersionSummary>(
      context: context,
      builder: (_) => _StatutoryEditorDialog(existing: existing),
    );
    if (saved == null) return;
    if (existing == null) {
      await cubit.createStatutoryRule(
        statute: saved.statute,
        shortCode: saved.shortCode,
        versionLabel: saved.versionLabel,
        effectiveFrom: saved.effectiveFrom,
        enabled: saved.current,
        employeeRatePercent: saved.employeeRatePercent,
        employerRatePercent: saved.employerRatePercent,
        wageCeiling: saved.wageCeiling,
        registrationNumber: saved.registrationNumber,
        description: saved.description,
      );
    } else {
      await cubit.updateStatutoryRule(saved);
    }
  }

  Future<void> _deleteRule(
    BuildContext context,
    StatutoryVersionSummary rule,
  ) async {
    final cubit = context.read<PayrollConfigurationCubit>();
    final confirmed = await confirmConfigDelete(
      context,
      title: 'Delete ${rule.statute}?',
      message:
          'Removing this rule stops automatic ${rule.shortCode} calculation in future payroll runs.',
    );
    if (!confirmed) return;
    await cubit.deleteStatutoryRule(rule.id);
  }
}

class _StatutoryRuleCard extends StatelessWidget {
  final StatutoryVersionSummary rule;
  final bool submitting;
  final ValueChanged<bool> onToggle;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const _StatutoryRuleCard({
    required this.rule,
    required this.submitting,
    required this.onToggle,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final badgeText = rule.shortCode.isNotEmpty
        ? rule.shortCode
        : rule.statute.characters.take(3).toString().toUpperCase();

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
                  backgroundColor: rule.current
                      ? scheme.primaryContainer
                      : scheme.surfaceContainerHighest,
                  child: Text(
                    badgeText,
                    style: textTheme.labelMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: rule.current
                          ? scheme.onPrimaryContainer
                          : scheme.onSurfaceVariant,
                    ),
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
                            rule.statute,
                            style: textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          ConfigBadge(
                            label: rule.current ? 'Enabled' : 'Disabled',
                            tone: rule.current
                                ? ConfigBadgeTone.success
                                : ConfigBadgeTone.neutral,
                          ),
                          ConfigBadge(label: rule.versionLabel),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        rule.ruleSummary,
                        style: textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                          color: scheme.primary,
                        ),
                      ),
                      if (rule.description.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          rule.description,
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
                  value: rule.current,
                  onChanged: submitting ? null : onToggle,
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
                      label:
                          'Effective ${formatConfigDate(rule.effectiveFrom)}',
                      icon: Icons.event_outlined,
                    ),
                    if (rule.registrationNumber.isNotEmpty)
                      ConfigBadge(
                        label: 'Reg: ${rule.registrationNumber}',
                        icon: Icons.badge_outlined,
                      ),
                  ],
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextButton.icon(
                      onPressed: submitting ? null : onEdit,
                      icon: const Icon(Icons.tune_outlined, size: 18),
                      label: const Text('Configure'),
                    ),
                    IconButton(
                      tooltip: 'Delete rule',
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

class _StatutoryEditorDialog extends StatefulWidget {
  final StatutoryVersionSummary? existing;

  const _StatutoryEditorDialog({this.existing});

  @override
  State<_StatutoryEditorDialog> createState() => _StatutoryEditorDialogState();
}

class _StatutoryEditorDialogState extends State<_StatutoryEditorDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _codeController;
  late final TextEditingController _versionController;
  late final TextEditingController _employeeRateController;
  late final TextEditingController _employerRateController;
  late final TextEditingController _ceilingController;
  late final TextEditingController _registrationController;
  late final TextEditingController _descriptionController;
  late DateTime _effectiveFrom;
  late bool _enabled;

  bool get _isEditing => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    _nameController = TextEditingController(text: existing?.statute ?? '');
    _codeController = TextEditingController(text: existing?.shortCode ?? '');
    _versionController = TextEditingController(
      text: existing?.versionLabel ?? 'FY 2026-27',
    );
    _employeeRateController = TextEditingController(
      text: _formatNumberInput(existing?.employeeRatePercent ?? 0),
    );
    _employerRateController = TextEditingController(
      text: _formatNumberInput(existing?.employerRatePercent ?? 0),
    );
    _ceilingController = TextEditingController(
      text: _formatNumberInput(existing?.wageCeiling ?? 0),
    );
    _registrationController = TextEditingController(
      text: existing?.registrationNumber ?? '',
    );
    _descriptionController = TextEditingController(
      text: existing?.description ?? '',
    );
    _effectiveFrom = existing?.effectiveFrom ?? DateTime(2026, 4);
    _enabled = existing?.current ?? true;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _codeController.dispose();
    _versionController.dispose();
    _employeeRateController.dispose();
    _employerRateController.dispose();
    _ceilingController.dispose();
    _registrationController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  String _formatNumberInput(double value) => value == 0
      ? '0'
      : (value == value.roundToDouble()
            ? value.toStringAsFixed(0)
            : value.toString());

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(
      _isEditing ? 'Configure statutory rule' : 'Add statutory rule',
    ),
    content: SingleChildScrollView(
      child: SizedBox(
        width: 480,
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: _nameController,
                decoration: const InputDecoration(
                  labelText: 'Rule name',
                  hintText: 'e.g. Provident Fund (EPF)',
                ),
                validator: (v) =>
                    (v?.trim().isEmpty ?? true) ? 'Enter a rule name.' : null,
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _codeController,
                      textCapitalization: TextCapitalization.characters,
                      decoration: const InputDecoration(
                        labelText: 'Short code',
                        hintText: 'e.g. EPF',
                      ),
                      validator: (v) => (v?.trim().isEmpty ?? true)
                          ? 'Enter a code.'
                          : null,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextFormField(
                      controller: _versionController,
                      decoration: const InputDecoration(
                        labelText: 'Cycle / schedule',
                        hintText: 'e.g. FY 2026-27',
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _employeeRateController,
                      decoration: const InputDecoration(
                        labelText: 'Employee rate (%)',
                        suffixText: '%',
                      ),
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      validator: _percentValidator,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextFormField(
                      controller: _employerRateController,
                      decoration: const InputDecoration(
                        labelText: 'Employer rate (%)',
                        suffixText: '%',
                      ),
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      validator: _percentValidator,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _ceilingController,
                decoration: const InputDecoration(
                  labelText: 'Monthly wage cap (₹)',
                  helperText: 'Enter 0 if there is no wage ceiling',
                  prefixText: '₹ ',
                ),
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                validator: (value) {
                  final parsed = double.tryParse(value?.trim() ?? '');
                  if (parsed == null || parsed < 0) {
                    return 'Enter a non-negative amount.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _registrationController,
                      decoration: const InputDecoration(
                        labelText: 'Registration / TAN no.',
                        hintText: 'Optional employer code',
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ConfigDateField(
                      label: 'Effective from',
                      value: _effectiveFrom,
                      onChanged: (date) =>
                          setState(() => _effectiveFrom = date),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _descriptionController,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Notes / summary',
                  hintText: 'Explain when and how this rule applies',
                ),
              ),
              const SizedBox(height: 6),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Enable rule for payroll runs'),
                value: _enabled,
                onChanged: (value) => setState(() => _enabled = value),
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
          final existing = widget.existing;
          Navigator.pop(
            context,
            StatutoryVersionSummary(
              id: existing?.id ?? '',
              statute: _nameController.text.trim(),
              shortCode: _codeController.text.trim().toUpperCase(),
              versionLabel: _versionController.text.trim().isEmpty
                  ? 'FY 2026-27'
                  : _versionController.text.trim(),
              effectiveFrom: _effectiveFrom,
              current: _enabled,
              employeeRatePercent:
                  double.tryParse(_employeeRateController.text.trim()) ?? 0,
              employerRatePercent:
                  double.tryParse(_employerRateController.text.trim()) ?? 0,
              wageCeiling: double.tryParse(_ceilingController.text.trim()) ?? 0,
              registrationNumber: _registrationController.text.trim(),
              description: _descriptionController.text.trim(),
            ),
          );
        },
        child: Text(_isEditing ? 'Save changes' : 'Add rule'),
      ),
    ],
  );

  String? _percentValidator(String? value) {
    final parsed = double.tryParse(value?.trim() ?? '');
    if (parsed == null || parsed < 0 || parsed > 100) {
      return 'Enter 0–100';
    }
    return null;
  }
}
