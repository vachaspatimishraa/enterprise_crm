import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/utils/debouncer.dart';
import '../../../../core/widgets/crm_empty_state.dart';
import '../../../../core/widgets/crm_skeleton_loader.dart';
import '../../../auth/domain/entities/current_user.dart';
import '../../data/repositories/mock_task_repository.dart';
import '../../domain/entities/crm_task.dart';
import '../bloc/task_list_cubit.dart';
import '../widgets/task_assignee_picker.dart';
import 'task_detail_screen.dart';

/// TVE Task Management workspace modeled after `tve-task-manager/client_flutter`
/// using the unified TVE Green dual-palette design system.
class TasksWorkspaceScreen extends StatelessWidget {
  final CurrentUser user;
  final MockTaskRepository? repository;

  const TasksWorkspaceScreen({
    super.key,
    required this.user,
    this.repository,
  });

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => TaskListCubit(
        repository: repository ?? MockTaskRepository(),
        currentUserId: user.id,
        isAdmin: user.isAdmin,
      ),
      child: _TasksWorkspaceView(user: user),
    );
  }
}

class _TasksWorkspaceView extends StatefulWidget {
  final CurrentUser user;

  const _TasksWorkspaceView({required this.user});

  @override
  State<_TasksWorkspaceView> createState() => _TasksWorkspaceViewState();
}

class _TasksWorkspaceViewState extends State<_TasksWorkspaceView> {
  final Debouncer _searchDebouncer = Debouncer(
    delay: const Duration(milliseconds: 300),
  );
  final TextEditingController _searchCtrl = TextEditingController();

  CurrentUser get user => widget.user;

  @override
  void dispose() {
    _searchDebouncer.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  void _openTaskDetail(BuildContext context, CrmTask task) {
    final cubit = context.read<TaskListCubit>();
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => BlocProvider.value(
          value: cubit,
          child: TaskDetailScreen(taskId: task.id, user: user),
        ),
      ),
    );
  }

  Future<void> _openCreateDialog(BuildContext context) async {
    final cubit = context.read<TaskListCubit>();
    final employees = cubit.state.employees;
    final titleCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    final refCtrl = TextEditingController();
    String module = 'Leads';
    String category = 'Follow-Up';
    TaskPriority priority = TaskPriority.medium;
    TaskAssignee? selectedAssignee =
        employees.isNotEmpty ? employees.first : null;

    final created = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (dialogCtx, setState) => AlertDialog(
          title: const Text('New Task'),
          content: SizedBox(
            width: 460,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: titleCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Task Title',
                      hintText: 'e.g. Call client about quotation',
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: descCtrl,
                    maxLines: 2,
                    decoration: const InputDecoration(
                      labelText: 'Description',
                    ),
                  ),
                  const SizedBox(height: 12),
                  TaskAssigneePicker(
                    employees: employees,
                    selected: selectedAssignee,
                    onSelected: (emp) => setState(() => selectedAssignee = emp),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          initialValue: module,
                          decoration: const InputDecoration(
                            labelText: 'Linked Module',
                          ),
                          items: const [
                            'Leads',
                            'Calling',
                            'Purchase',
                            'Inventory',
                            'HR / Payroll',
                          ]
                              .map((m) => DropdownMenuItem(
                                    value: m,
                                    child: Text(m),
                                  ))
                              .toList(),
                          onChanged: (v) =>
                              setState(() => module = v ?? module),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: DropdownButtonFormField<TaskPriority>(
                          initialValue: priority,
                          decoration: const InputDecoration(
                            labelText: 'Priority',
                          ),
                          items: TaskPriority.values
                              .map((p) => DropdownMenuItem(
                                    value: p,
                                    child: Text(p.label),
                                  ))
                              .toList(),
                          onChanged: (v) =>
                              setState(() => priority = v ?? priority),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          initialValue: category,
                          decoration: const InputDecoration(
                            labelText: 'Category',
                          ),
                          items: const [
                            'Follow-Up',
                            'Field Visit',
                            'Warehouse',
                            'Procurement',
                            'HR & Payroll',
                          ]
                              .map((c) => DropdownMenuItem(
                                    value: c,
                                    child: Text(c),
                                  ))
                              .toList(),
                          onChanged: (v) =>
                              setState(() => category = v ?? category),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextField(
                          controller: refCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Ref ID (optional)',
                            hintText: 'e.g. L-101 / PO-402',
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogCtx).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton.icon(
              onPressed: () {
                if (titleCtrl.text.trim().isEmpty || selectedAssignee == null) {
                  return;
                }
                cubit.createTask(
                  title: titleCtrl.text.trim(),
                  description: descCtrl.text.trim(),
                  category: category,
                  linkedModule: module,
                  linkedEntityRef:
                      refCtrl.text.trim().isEmpty ? null : refCtrl.text.trim(),
                  assignee: selectedAssignee!,
                  createdByName:
                      user.displayName.isEmpty ? 'Admin' : user.displayName,
                  priority: priority,
                  dueDate: DateTime.now().add(const Duration(days: 2)),
                );
                Navigator.of(dialogCtx).pop(true);
              },
              icon: const Icon(Icons.add_task_rounded, size: 18),
              label: const Text('Create Task'),
            ),
          ],
        ),
      ),
    );

    titleCtrl.dispose();
    descCtrl.dispose();
    refCtrl.dispose();
    if (created == true && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Task assigned to ${selectedAssignee?.name ?? 'employee'}',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final dateFmt = DateFormat('MMM d, y');

    return BlocBuilder<TaskListCubit, TaskListState>(
      builder: (context, state) {
        final tasks = state.filteredTasks;

        return Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Header
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Task Management',
                          style: theme.textTheme.headlineSmall?.copyWith(
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.3,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          user.isAdmin
                              ? 'Click any task for full details, comments, or to assign to any employee'
                              : 'Tasks assigned directly to you • click any task for full details',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  FilledButton.icon(
                    key: const Key('tasks_new_task_button'),
                    onPressed: () => _openCreateDialog(context),
                    icon: const Icon(Icons.add_rounded, size: 18),
                    label: const Text('New Task'),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // KPI Strip
              Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  _TaskKpiChip(
                    label: 'Total',
                    count: state.tasks.length,
                    color: colorScheme.primary,
                    selected: state.statusFilter == null,
                    onTap: () =>
                        context.read<TaskListCubit>().setStatusFilter(null),
                  ),
                  _TaskKpiChip(
                    label: 'Pending',
                    count: state.countByStatus(TaskStatus.pending),
                    color: const Color(0xFFD97706),
                    selected: state.statusFilter == TaskStatus.pending,
                    onTap: () => context
                        .read<TaskListCubit>()
                        .setStatusFilter(TaskStatus.pending),
                  ),
                  _TaskKpiChip(
                    label: 'In Progress',
                    count: state.countByStatus(TaskStatus.inProgress),
                    color: const Color(0xFF0284C7),
                    selected: state.statusFilter == TaskStatus.inProgress,
                    onTap: () => context
                        .read<TaskListCubit>()
                        .setStatusFilter(TaskStatus.inProgress),
                  ),
                  _TaskKpiChip(
                    label: 'Completed',
                    count: state.countByStatus(TaskStatus.completed),
                    color: const Color(0xFF15803D),
                    selected: state.statusFilter == TaskStatus.completed,
                    onTap: () => context
                        .read<TaskListCubit>()
                        .setStatusFilter(TaskStatus.completed),
                  ),
                  _TaskKpiChip(
                    label: 'Overdue',
                    count: state.countByStatus(TaskStatus.overdue),
                    color: colorScheme.error,
                    selected: state.statusFilter == TaskStatus.overdue,
                    onTap: () => context
                        .read<TaskListCubit>()
                        .setStatusFilter(TaskStatus.overdue),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // Search bar (debounced 300ms — item #2)
              TextField(
                controller: _searchCtrl,
                onChanged: (value) => _searchDebouncer.run(() {
                  if (mounted) {
                    context.read<TaskListCubit>().setSearchQuery(value);
                  }
                }),
                decoration: InputDecoration(
                  prefixIcon: const Icon(Icons.search, size: 19),
                  suffixIcon: state.searchQuery.isNotEmpty
                      ? IconButton(
                          tooltip: 'Clear search',
                          icon: const Icon(Icons.close_rounded, size: 18),
                          onPressed: () {
                            _searchCtrl.clear();
                            context.read<TaskListCubit>().setSearchQuery('');
                          },
                        )
                      : null,
                  hintText: 'Search tasks by title, assignee, ID, or module...',
                ),
              ),
              if (state.error != null) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: colorScheme.errorContainer,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.error_outline,
                        size: 18,
                        color: colorScheme.onErrorContainer,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          state.error!,
                          style: TextStyle(
                            color: colorScheme.onErrorContainer,
                            fontSize: 13,
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: () => context.read<TaskListCubit>().load(),
                        child: const Text('Retry'),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 14),

              // Task list with skeleton loader (#8) and empty state CTA (#12)
              Expanded(
                child: state.isLoading && state.tasks.isEmpty
                    ? const CrmSkeletonLoader(
                        variant: CrmSkeletonVariant.list,
                        itemCount: 5,
                        message: 'Loading tasks...',
                      )
                    : tasks.isEmpty
                        ? CrmEmptyState(
                            icon: Icons.task_alt_rounded,
                            title: state.searchQuery.isNotEmpty ||
                                    state.statusFilter != null ||
                                    state.moduleFilter != null
                                ? 'No matching tasks'
                                : 'No tasks yet',
                            subtitle: state.searchQuery.isNotEmpty ||
                                    state.statusFilter != null ||
                                    state.moduleFilter != null
                                ? 'Try clearing your search or status filter.'
                                : 'Create a task and assign it to any employee to get started.',
                            primaryActionLabel: 'New Task',
                            primaryActionIcon: Icons.add_task_rounded,
                            onPrimaryAction: () => _openCreateDialog(context),
                            secondaryActionLabel: state.searchQuery.isNotEmpty ||
                                    state.statusFilter != null ||
                                    state.moduleFilter != null
                                ? 'Clear Filters'
                                : null,
                            onSecondaryAction: state.searchQuery.isNotEmpty ||
                                    state.statusFilter != null ||
                                    state.moduleFilter != null
                                ? () {
                                    _searchCtrl.clear();
                                    final cubit = context.read<TaskListCubit>();
                                    cubit.setSearchQuery('');
                                    cubit.setStatusFilter(null);
                                    cubit.setModuleFilter(null);
                                  }
                                : null,
                          )
                        : ListView.separated(
                        itemCount: tasks.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 10),
                        itemBuilder: (context, index) {
                          final task = tasks[index];
                          return Card(
                            clipBehavior: Clip.antiAlias,
                            child: InkWell(
                              key: Key('task_card_${task.id}'),
                              onTap: () => _openTaskDetail(context, task),
                              child: Padding(
                                padding: const EdgeInsets.all(14),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    IconButton(
                                      tooltip:
                                          task.status == TaskStatus.completed
                                              ? 'Mark pending'
                                              : 'Mark completed',
                                      icon: Icon(
                                        task.status == TaskStatus.completed
                                            ? Icons.check_circle_rounded
                                            : Icons
                                                .radio_button_unchecked_rounded,
                                        color:
                                            task.status == TaskStatus.completed
                                                ? colorScheme.primary
                                                : colorScheme.onSurfaceVariant,
                                      ),
                                      onPressed: () => context
                                          .read<TaskListCubit>()
                                          .updateStatus(
                                            task.id,
                                            task.status == TaskStatus.completed
                                                ? TaskStatus.pending
                                                : TaskStatus.completed,
                                          ),
                                    ),
                                    const SizedBox(width: 6),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              Expanded(
                                                child: Text(
                                                  task.title,
                                                  style: theme
                                                      .textTheme.titleSmall
                                                      ?.copyWith(
                                                    fontWeight: FontWeight.w700,
                                                    decoration: task.status ==
                                                            TaskStatus.completed
                                                        ? TextDecoration
                                                            .lineThrough
                                                        : null,
                                                  ),
                                                ),
                                              ),
                                              _StatusBadge(status: task.status),
                                              const SizedBox(width: 4),
                                              Icon(
                                                Icons.chevron_right_rounded,
                                                size: 18,
                                                color: colorScheme
                                                    .onSurfaceVariant,
                                              ),
                                            ],
                                          ),
                                          if (task.description.isNotEmpty) ...[
                                            const SizedBox(height: 4),
                                            Text(
                                              task.description,
                                              maxLines: 2,
                                              overflow: TextOverflow.ellipsis,
                                              style: theme.textTheme.bodySmall
                                                  ?.copyWith(
                                                color: colorScheme
                                                    .onSurfaceVariant,
                                              ),
                                            ),
                                          ],
                                          const SizedBox(height: 8),
                                          Wrap(
                                            spacing: 8,
                                            runSpacing: 6,
                                            children: [
                                              _MetaPill(
                                                icon: Icons.layers_outlined,
                                                label: task.linkedEntityRef !=
                                                        null
                                                    ? '${task.linkedModule} • ${task.linkedEntityRef}'
                                                    : task.linkedModule,
                                                color: colorScheme.primary,
                                              ),
                                              _MetaPill(
                                                icon: Icons.person_outline,
                                                label:
                                                    '${task.assignedToName} (${task.assignedToDepartment})',
                                                color: colorScheme
                                                    .onSurfaceVariant,
                                              ),
                                              _MetaPill(
                                                icon: Icons.event_outlined,
                                                label:
                                                    'Due ${dateFmt.format(task.dueDate)}',
                                                color: task.isOverdue
                                                    ? colorScheme.error
                                                    : colorScheme
                                                        .onSurfaceVariant,
                                              ),
                                              if (task.comments.isNotEmpty)
                                                _MetaPill(
                                                  icon: Icons
                                                      .chat_bubble_outline,
                                                  label:
                                                      '${task.comments.length}',
                                                  color: colorScheme
                                                      .onSurfaceVariant,
                                                ),
                                              _MetaPill(
                                                icon: Icons.flag_outlined,
                                                label: task.priority.label,
                                                color: task.priority ==
                                                        TaskPriority.urgent
                                                    ? colorScheme.error
                                                    : colorScheme.primary,
                                              ),
                                            ],
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _TaskKpiChip extends StatelessWidget {
  final String label;
  final int count;
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  const _TaskKpiChip({
    required this.label,
    required this.count,
    required this.color,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: selected
              ? color.withValues(alpha: 0.16)
              : theme.colorScheme.surfaceContainerLowest,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? color : theme.colorScheme.outlineVariant,
            width: selected ? 1.4 : 1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: theme.textTheme.labelMedium?.copyWith(
                fontWeight: FontWeight.w600,
                color: selected ? color : theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                '$count',
                style: theme.textTheme.labelSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: color,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  final TaskStatus status;
  const _StatusBadge({required this.status});

  @override
  Widget build(BuildContext context) {
    final color = switch (status) {
      TaskStatus.completed => const Color(0xFF15803D),
      TaskStatus.inProgress => const Color(0xFF0284C7),
      TaskStatus.pending => const Color(0xFFD97706),
      TaskStatus.overdue => Theme.of(context).colorScheme.error,
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        status.label,
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }
}

class _MetaPill extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;

  const _MetaPill({
    required this.icon,
    required this.label,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(7),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: color),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}
