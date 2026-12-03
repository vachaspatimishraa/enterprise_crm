import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';

import '../../domain/payroll_configuration.dart';
import '../bloc/payroll_configuration_cubit.dart';
import 'config_shared_widgets.dart';

class PayGroupsConfigTab extends StatelessWidget {
  final PayrollConfigurationSnapshot data;
  final bool submitting;

  const PayGroupsConfigTab({
    super.key,
    required this.data,
    required this.submitting,
  });

  @override
  Widget build(BuildContext context) {
    final groups = data.payGroups;
    final structuresById = {for (final s in data.structures) s.id: s.name};
    final openPeriodsCount = groups
        .expand((g) => g.periods)
        .where((p) => p.status == 'Open')
        .length;

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        ConfigSectionHeader(
          title: 'Pay groups & schedule',
          subtitle:
              'Organize employees by pay frequency and manage monthly cutoff dates, pay dates, and open pay periods.',
          action: FilledButton.icon(
            onPressed: submitting ? null : () => _openGroupDialog(context),
            icon: const Icon(Icons.add),
            label: const Text('New pay group'),
          ),
        ),
        const SizedBox(height: 14),
        ConfigStatBar(
          items: [
            ConfigStatItem(
              label: 'Pay groups',
              value: '${groups.length}',
              icon: Icons.groups_outlined,
            ),
            ConfigStatItem(
              label: 'Active',
              value: '${groups.where((g) => g.active).length}',
              icon: Icons.check_circle_outline,
            ),
            ConfigStatItem(
              label: 'Open periods',
              value: '$openPeriodsCount',
              icon: Icons.calendar_month_outlined,
            ),
          ],
        ),
        const SizedBox(height: 14),
        if (groups.isEmpty)
          ConfigEmptyCard(
            icon: Icons.groups_outlined,
            title: 'No pay groups configured',
            subtitle:
                'Create a pay group (for example, Monthly Payroll) to schedule pay periods.',
            action: FilledButton.icon(
              onPressed: submitting ? null : () => _openGroupDialog(context),
              icon: const Icon(Icons.add),
              label: const Text('Create pay group'),
            ),
          )
        else
          for (final group in groups)
            _PayGroupCard(
              group: group,
              defaultStructureName: group.defaultStructureId == null
                  ? null
                  : structuresById[group.defaultStructureId],
              submitting: submitting,
              onEditGroup: () => _openGroupDialog(context, existing: group),
              onDeleteGroup: () => _deleteGroup(context, group),
              onAddPeriod: () => _openPeriodDialog(context, group: group),
              onEditPeriod: (period) =>
                  _openPeriodDialog(context, group: group, existing: period),
              onChangePeriodStatus: (period, status) => context
                  .read<PayrollConfigurationCubit>()
                  .updatePeriodStatus(
                    groupId: group.id,
                    period: period,
                    status: status,
                  ),
              onDeletePeriod: (period) =>
                  _deletePeriod(context, group: group, period: period),
            ),
      ],
    );
  }

  Future<void> _openGroupDialog(
    BuildContext context, {
    PayGroupSummary? existing,
  }) async {
    final cubit = context.read<PayrollConfigurationCubit>();
    final saved = await showDialog<PayGroupSummary>(
      context: context,
      builder: (_) => _PayGroupEditorDialog(
        existing: existing,
        structures: data.structures,
      ),
    );
    if (saved == null) return;
    if (existing == null) {
      await cubit.createPayGroup(
        name: saved.name,
        frequency: saved.frequency,
        payDayRule: saved.payDayRule,
        cutoffDay: saved.cutoffDay,
        defaultStructureId: saved.defaultStructureId,
        active: saved.active,
      );
    } else {
      await cubit.updatePayGroup(saved);
    }
  }

  Future<void> _deleteGroup(
    BuildContext context,
    PayGroupSummary group,
  ) async {
    final cubit = context.read<PayrollConfigurationCubit>();
    final confirmed = await confirmConfigDelete(
      context,
      title: 'Delete ${group.name}?',
      message:
          'This removes the pay group and its scheduled periods from configuration.',
    );
    if (!confirmed) return;
    await cubit.deletePayGroup(group.id);
  }

  Future<void> _openPeriodDialog(
    BuildContext context, {
    required PayGroupSummary group,
    PayrollPeriod? existing,
  }) async {
    final cubit = context.read<PayrollConfigurationCubit>();
    final saved = await showDialog<PayrollPeriod>(
      context: context,
      builder: (_) =>
          _PayPeriodEditorDialog(group: group, existing: existing),
    );
    if (saved == null) return;
    await cubit.upsertPayPeriod(
      groupId: group.id,
      period: saved,
      isNew: existing == null,
    );
  }

  Future<void> _deletePeriod(
    BuildContext context, {
    required PayGroupSummary group,
    required PayrollPeriod period,
  }) async {
    final cubit = context.read<PayrollConfigurationCubit>();
    final confirmed = await confirmConfigDelete(
      context,
      title: 'Remove ${period.label}?',
      message: 'Remove this scheduled pay period from ${group.name}?',
      confirmLabel: 'Remove',
    );
    if (!confirmed) return;
    await cubit.deletePayPeriod(groupId: group.id, periodId: period.id);
  }
}

class _PayGroupCard extends StatelessWidget {
  final PayGroupSummary group;
  final String? defaultStructureName;
  final bool submitting;
  final VoidCallback onEditGroup;
  final VoidCallback onDeleteGroup;
  final VoidCallback onAddPeriod;
  final ValueChanged<PayrollPeriod> onEditPeriod;
  final void Function(PayrollPeriod period, String status) onChangePeriodStatus;
  final ValueChanged<PayrollPeriod> onDeletePeriod;

  const _PayGroupCard({
    required this.group,
    required this.defaultStructureName,
    required this.submitting,
    required this.onEditGroup,
    required this.onDeleteGroup,
    required this.onAddPeriod,
    required this.onEditPeriod,
    required this.onChangePeriodStatus,
    required this.onDeletePeriod,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return Card(
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 14),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: scheme.outlineVariant),
      ),
      child: ExpansionTile(
        initiallyExpanded: true,
        shape: const Border(),
        collapsedShape: const Border(),
        tilePadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        leading: CircleAvatar(
          backgroundColor: group.active
              ? scheme.primaryContainer
              : scheme.surfaceContainerHighest,
          child: Icon(
            Icons.groups_outlined,
            color: group.active
                ? scheme.onPrimaryContainer
                : scheme.onSurfaceVariant,
          ),
        ),
        title: Wrap(
          spacing: 8,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              group.name,
              style: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
            ),
            ConfigBadge(
              label: group.active ? 'Active' : 'Inactive',
              tone: group.active
                  ? ConfigBadgeTone.success
                  : ConfigBadgeTone.neutral,
            ),
            ConfigBadge(label: group.frequency),
          ],
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Wrap(
            spacing: 12,
            runSpacing: 4,
            children: [
              Text('Pay day: ${group.payDayRule}'),
              Text('Cutoff: Day ${group.cutoffDay}'),
              Text('${group.employeeCount} employees'),
              if (defaultStructureName != null)
                Text('Default template: $defaultStructureName'),
            ],
          ),
        ),
        children: [
          SizedBox(
            width: double.infinity,
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 4,
              children: [
                Text(
                  'Pay calendar (${group.periods.length} ${group.periods.length == 1 ? 'period' : 'periods'})',
                  style: textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Wrap(
                  spacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    TextButton.icon(
                      onPressed: submitting ? null : onEditGroup,
                      icon: const Icon(Icons.edit_outlined, size: 18),
                      label: const Text('Edit group'),
                    ),
                    TextButton.icon(
                      onPressed: submitting ? null : onAddPeriod,
                      icon: const Icon(Icons.add, size: 18),
                      label: const Text('Add period'),
                    ),
                    IconButton(
                      tooltip: 'Delete pay group',
                      onPressed: submitting ? null : onDeleteGroup,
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
          const Divider(),
          if (group.periods.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'No pay periods scheduled yet for this group.',
                      style: textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                  OutlinedButton.icon(
                    onPressed: submitting ? null : onAddPeriod,
                    icon: const Icon(Icons.add, size: 18),
                    label: const Text('Add first period'),
                  ),
                ],
              ),
            )
          else
            for (final period in group.periods)
              _PeriodRow(
                period: period,
                submitting: submitting,
                onEdit: () => onEditPeriod(period),
                onStatusChange: (status) => onChangePeriodStatus(period, status),
                onDelete: () => onDeletePeriod(period),
              ),
        ],
      ),
    );
  }
}

class _PeriodRow extends StatelessWidget {
  final PayrollPeriod period;
  final bool submitting;
  final VoidCallback onEdit;
  final ValueChanged<String> onStatusChange;
  final VoidCallback onDelete;

  const _PeriodRow({
    required this.period,
    required this.submitting,
    required this.onEdit,
    required this.onStatusChange,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final tone = switch (period.status) {
      'Open' => ConfigBadgeTone.success,
      'Upcoming' => ConfigBadgeTone.primary,
      'Closed' => ConfigBadgeTone.neutral,
      _ => ConfigBadgeTone.neutral,
    };

    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        alignment: WrapAlignment.spaceBetween,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.calendar_month_outlined, size: 20),
              const SizedBox(width: 12),
              Flexible(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          period.label,
                          style: Theme.of(context).textTheme.titleSmall
                              ?.copyWith(fontWeight: FontWeight.w600),
                        ),
                        ConfigBadge(label: period.status, tone: tone),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${formatConfigDate(period.startDate)} – ${formatConfigDate(period.endDate)} • Pay date ${formatConfigDate(period.payDate)}',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              PopupMenuButton<String>(
                tooltip: 'Change period status',
                enabled: !submitting,
                onSelected: onStatusChange,
                itemBuilder: (_) => const [
                  PopupMenuItem(
                    value: 'Upcoming',
                    child: Text('Mark Upcoming'),
                  ),
                  PopupMenuItem(value: 'Open', child: Text('Mark Open')),
                  PopupMenuItem(value: 'Closed', child: Text('Mark Closed')),
                ],
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Status',
                        style: Theme.of(context).textTheme.labelMedium
                            ?.copyWith(color: scheme.primary),
                      ),
                      Icon(Icons.arrow_drop_down, color: scheme.primary),
                    ],
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Edit period',
                onPressed: submitting ? null : onEdit,
                icon: const Icon(Icons.edit_outlined, size: 19),
              ),
              IconButton(
                tooltip: period.status == 'Closed'
                    ? 'Closed periods cannot be removed'
                    : 'Remove period',
                onPressed: submitting || period.status == 'Closed'
                    ? null
                    : onDelete,
                icon: const Icon(Icons.delete_outline, size: 19),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _PayGroupEditorDialog extends StatefulWidget {
  final PayGroupSummary? existing;
  final List<SalaryStructureSummary> structures;

  const _PayGroupEditorDialog({
    this.existing,
    required this.structures,
  });

  @override
  State<_PayGroupEditorDialog> createState() => _PayGroupEditorDialogState();
}

class _PayGroupEditorDialogState extends State<_PayGroupEditorDialog> {
  static const _frequencies = ['Monthly', 'Bi-weekly', 'Weekly'];
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _payDayRuleController;
  late final TextEditingController _cutoffController;
  late String _frequency;
  String? _defaultStructureId;
  late bool _active;

  bool get _isEditing => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    _nameController = TextEditingController(text: existing?.name ?? '');
    _payDayRuleController = TextEditingController(
      text: existing?.payDayRule ?? 'Last working day of month',
    );
    _cutoffController = TextEditingController(
      text: '${existing?.cutoffDay ?? 25}',
    );
    _frequency = existing != null && _frequencies.contains(existing.frequency)
        ? existing.frequency
        : 'Monthly';
    final hasExistingStructure = widget.structures.any(
      (item) => item.id == existing?.defaultStructureId,
    );
    _defaultStructureId = hasExistingStructure
        ? existing?.defaultStructureId
        : null;
    _active = existing?.active ?? true;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _payDayRuleController.dispose();
    _cutoffController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(_isEditing ? 'Edit pay group' : 'New pay group'),
    content: SingleChildScrollView(
      child: SizedBox(
        width: 460,
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: _nameController,
                decoration: const InputDecoration(
                  labelText: 'Pay group name',
                  hintText: 'e.g. Monthly Payroll, Consultants',
                ),
                validator: (v) => (v?.trim().isEmpty ?? true)
                    ? 'Enter a pay group name.'
                    : null,
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      initialValue: _frequency,
                      decoration: const InputDecoration(
                        labelText: 'Pay frequency',
                      ),
                      items: [
                        for (final freq in _frequencies)
                          DropdownMenuItem(value: freq, child: Text(freq)),
                      ],
                      onChanged: (value) {
                        if (value != null) setState(() => _frequency = value);
                      },
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextFormField(
                      controller: _cutoffController,
                      decoration: const InputDecoration(
                        labelText: 'Cutoff day (1–31)',
                      ),
                      keyboardType: TextInputType.number,
                      validator: (v) {
                        final parsed = int.tryParse(v?.trim() ?? '');
                        if (parsed == null || parsed < 1 || parsed > 31) {
                          return 'Enter 1–31';
                        }
                        return null;
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _payDayRuleController,
                decoration: const InputDecoration(
                  labelText: 'Pay day rule',
                  hintText: 'e.g. Last working day of month, 5th of month',
                ),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String?>(
                initialValue: _defaultStructureId,
                decoration: const InputDecoration(
                  labelText: 'Default salary structure',
                ),
                items: [
                  const DropdownMenuItem<String?>(
                    value: null,
                    child: Text('None selected'),
                  ),
                  for (final structure in widget.structures)
                    DropdownMenuItem<String?>(
                      value: structure.id,
                      child: Text(structure.name),
                    ),
                ],
                onChanged: (value) =>
                    setState(() => _defaultStructureId = value),
              ),
              const SizedBox(height: 6),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Active pay group'),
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
          final existing = widget.existing;
          Navigator.pop(
            context,
            PayGroupSummary(
              id: existing?.id ?? '',
              name: _nameController.text.trim(),
              frequency: _frequency,
              payDayRule: _payDayRuleController.text.trim().isEmpty
                  ? 'Last working day'
                  : _payDayRuleController.text.trim(),
              cutoffDay: int.parse(_cutoffController.text.trim()),
              defaultStructureId: _defaultStructureId,
              employeeCount: existing?.employeeCount ?? 0,
              active: _active,
              periods: existing?.periods ?? const [],
            ),
          );
        },
        child: Text(_isEditing ? 'Save changes' : 'Create'),
      ),
    ],
  );
}

class _PayPeriodEditorDialog extends StatefulWidget {
  final PayGroupSummary group;
  final PayrollPeriod? existing;

  const _PayPeriodEditorDialog({required this.group, this.existing});

  @override
  State<_PayPeriodEditorDialog> createState() => _PayPeriodEditorDialogState();
}

class _PayPeriodEditorDialogState extends State<_PayPeriodEditorDialog> {
  static const _statuses = ['Upcoming', 'Open', 'Closed'];
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _labelController;
  late DateTime _startDate;
  late DateTime _endDate;
  late DateTime _payDate;
  late String _status;
  String? _dateError;

  bool get _isEditing => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    if (existing != null) {
      _labelController = TextEditingController(text: existing.label);
      _startDate = existing.startDate;
      _endDate = existing.endDate;
      _payDate = existing.payDate;
      _status = _statuses.contains(existing.status)
          ? existing.status
          : 'Upcoming';
    } else {
      final latestEnd = widget.group.periods.isEmpty
          ? DateTime(2026, 11, 30)
          : widget.group.periods.last.endDate;
      final nextStart = DateTime(latestEnd.year, latestEnd.month + 1, 1);
      final nextEnd = DateTime(nextStart.year, nextStart.month + 1, 0);
      _startDate = nextStart;
      _endDate = nextEnd;
      _payDate = nextEnd;
      _labelController = TextEditingController(
        text: DateFormat('MMMM yyyy').format(nextStart),
      );
      _status = widget.group.periods.isEmpty ? 'Open' : 'Upcoming';
    }
  }

  @override
  void dispose() {
    _labelController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return AlertDialog(
      title: Text(_isEditing ? 'Edit pay period' : 'Add pay period'),
      content: SingleChildScrollView(
        child: SizedBox(
          width: 440,
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: _labelController,
                  decoration: const InputDecoration(
                    labelText: 'Period name',
                    hintText: 'e.g. December 2026',
                  ),
                  validator: (v) => (v?.trim().isEmpty ?? true)
                      ? 'Enter a period name.'
                      : null,
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: ConfigDateField(
                        label: 'Start date',
                        value: _startDate,
                        onChanged: (date) => setState(() {
                          _startDate = date;
                          _dateError = null;
                        }),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: ConfigDateField(
                        label: 'End date',
                        value: _endDate,
                        onChanged: (date) => setState(() {
                          _endDate = date;
                          _dateError = null;
                        }),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: ConfigDateField(
                        label: 'Pay date',
                        value: _payDate,
                        onChanged: (date) => setState(() => _payDate = date),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: _status,
                        decoration: const InputDecoration(labelText: 'Status'),
                        items: [
                          for (final status in _statuses)
                            DropdownMenuItem(
                              value: status,
                              child: Text(status),
                            ),
                        ],
                        onChanged: (value) {
                          if (value != null) setState(() => _status = value);
                        },
                      ),
                    ),
                  ],
                ),
                if (_dateError != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    _dateError!,
                    style: Theme.of(
                      context,
                    ).textTheme.bodySmall?.copyWith(color: scheme.error),
                  ),
                ],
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
            if (_endDate.isBefore(_startDate)) {
              setState(
                () => _dateError = 'End date must be on or after start date.',
              );
              return;
            }
            Navigator.pop(
              context,
              PayrollPeriod(
                id: widget.existing?.id ?? '',
                label: _labelController.text.trim(),
                startDate: _startDate,
                endDate: _endDate,
                payDate: _payDate,
                status: _status,
              ),
            );
          },
          child: Text(_isEditing ? 'Save period' : 'Add period'),
        ),
      ],
    );
  }
}
