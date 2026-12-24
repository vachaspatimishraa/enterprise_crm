import 'package:material_ui/material_ui.dart';

import '../../domain/entities/crm_task.dart';

/// Searchable employee selector modeled after `AssigneeHybridDropdown` in
/// `tve-task-manager/client_flutter`. Allows assigning a task to any employee
/// across the enterprise by name, email, phone, department, or role.
class TaskAssigneePicker extends StatefulWidget {
  final List<TaskAssignee> employees;
  final TaskAssignee? selected;
  final ValueChanged<TaskAssignee> onSelected;
  final String labelText;

  const TaskAssigneePicker({
    super.key,
    required this.employees,
    required this.selected,
    required this.onSelected,
    this.labelText = 'Assign To Employee (Search Name, Email, Phone or Dept)',
  });

  @override
  State<TaskAssigneePicker> createState() => _TaskAssigneePickerState();
}

class _TaskAssigneePickerState extends State<TaskAssigneePicker> {
  final _searchCtrl = TextEditingController();
  bool _showList = false;

  @override
  void initState() {
    super.initState();
    if (widget.selected != null) {
      _searchCtrl.text = widget.selected!.displayLabel;
    }
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  List<TaskAssignee> get _filtered {
    final q = _searchCtrl.text.trim().toLowerCase();
    if (q.isEmpty ||
        (widget.selected != null &&
            _searchCtrl.text == widget.selected!.displayLabel)) {
      return widget.employees;
    }
    return widget.employees.where((e) {
      return e.name.toLowerCase().contains(q) ||
          e.email.toLowerCase().contains(q) ||
          e.phone.toLowerCase().contains(q) ||
          e.department.toLowerCase().contains(q) ||
          e.role.toLowerCase().contains(q);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final items = _filtered;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        TextField(
          controller: _searchCtrl,
          onTap: () => setState(() => _showList = true),
          onChanged: (_) => setState(() => _showList = true),
          decoration: InputDecoration(
            labelText: widget.labelText,
            hintText: 'Type name, email, phone, or department...',
            prefixIcon: const Icon(Icons.person_search_outlined, size: 19),
            suffixIcon: IconButton(
              icon: Icon(
                _showList
                    ? Icons.keyboard_arrow_up_rounded
                    : Icons.keyboard_arrow_down_rounded,
              ),
              onPressed: () => setState(() => _showList = !_showList),
            ),
          ),
        ),
        if (_showList) ...[
          const SizedBox(height: 6),
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 200),
            child: Container(
              decoration: BoxDecoration(
                color: colorScheme.surfaceContainerLowest,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: colorScheme.outlineVariant),
              ),
              child: items.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.all(14),
                      child: Text(
                        'No matching employees found.',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    )
                  : ListView.separated(
                      shrinkWrap: true,
                      itemCount: items.length,
                      separatorBuilder: (_, _) => Divider(
                        height: 1,
                        color: colorScheme.outlineVariant.withValues(alpha: 0.5),
                      ),
                      itemBuilder: (context, index) {
                        final emp = items[index];
                        final isSelected = widget.selected?.id == emp.id;
                        return ListTile(
                          dense: true,
                          selected: isSelected,
                          selectedTileColor:
                              colorScheme.primary.withValues(alpha: 0.12),
                          leading: CircleAvatar(
                            radius: 15,
                            backgroundColor:
                                colorScheme.primary.withValues(alpha: 0.16),
                            child: Text(
                              emp.name.substring(0, 1).toUpperCase(),
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: colorScheme.primary,
                              ),
                            ),
                          ),
                          title: Text(
                            emp.name,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          subtitle: Text(
                            '${emp.department} • ${emp.role} • ${emp.email}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          trailing: isSelected
                              ? Icon(
                                  Icons.check_circle_rounded,
                                  size: 18,
                                  color: colorScheme.primary,
                                )
                              : null,
                          onTap: () {
                            _searchCtrl.text = emp.displayLabel;
                            widget.onSelected(emp);
                            setState(() => _showList = false);
                          },
                        );
                      },
                    ),
            ),
          ),
        ],
      ],
    );
  }
}

/// Modal dialog for reassigning an existing task to any enterprise employee.
Future<TaskAssignee?> showAssignEmployeeDialog({
  required BuildContext context,
  required List<TaskAssignee> employees,
  required String currentAssigneeId,
  required String taskTitle,
}) {
  TaskAssignee? chosen = employees.where((e) => e.id == currentAssigneeId).firstOrNull ??
      (employees.isNotEmpty ? employees.first : null);

  return showDialog<TaskAssignee>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) => AlertDialog(
        title: const Text('Assign / Reassign Task'),
        content: SizedBox(
          width: 440,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                taskTitle,
                style: Theme.of(ctx).textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
              ),
              const SizedBox(height: 14),
              TaskAssigneePicker(
                employees: employees,
                selected: chosen,
                onSelected: (emp) => setState(() => chosen = emp),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(null),
            child: const Text('Cancel'),
          ),
          FilledButton.icon(
            onPressed: chosen == null ? null : () => Navigator.of(ctx).pop(chosen),
            icon: const Icon(Icons.assignment_ind_outlined, size: 18),
            label: const Text('Confirm Assignment'),
          ),
        ],
      ),
    ),
  );
}
