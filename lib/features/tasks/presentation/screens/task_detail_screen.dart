import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../auth/domain/entities/current_user.dart';
import '../../domain/entities/crm_task.dart';
import '../bloc/task_list_cubit.dart';
import '../widgets/task_assignee_picker.dart';

/// Full Task Detail screen modeled after `tve-task-manager/client_flutter`'s
/// `TaskDetailScreen`. Displays all task metadata, status actions, completion
/// note, company-wide employee reassignment, and comment/activity timeline.
class TaskDetailScreen extends StatefulWidget {
  final String taskId;
  final CurrentUser user;

  const TaskDetailScreen({
    super.key,
    required this.taskId,
    required this.user,
  });

  @override
  State<TaskDetailScreen> createState() => _TaskDetailScreenState();
}

class _TaskDetailScreenState extends State<TaskDetailScreen> {
  final _commentCtrl = TextEditingController();

  @override
  void dispose() {
    _commentCtrl.dispose();
    super.dispose();
  }

  Future<void> _openReassign(BuildContext context, CrmTask task, List<TaskAssignee> employees) async {
    final chosen = await showAssignEmployeeDialog(
      context: context,
      employees: employees,
      currentAssigneeId: task.assignedToUserId,
      taskTitle: task.title,
    );
    if (chosen != null && context.mounted) {
      context.read<TaskListCubit>().reassignTask(
            task.id,
            chosen,
            actorName: widget.user.displayName.isEmpty
                ? 'Admin'
                : widget.user.displayName,
          );
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Assigned to ${chosen.name} (${chosen.department})'),
        ),
      );
    }
  }

  Future<void> _openCompleteDialog(BuildContext context, CrmTask task) async {
    final noteCtrl = TextEditingController(text: task.completionNote ?? '');
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Mark Task as Completed'),
        content: SizedBox(
          width: 420,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                task.title,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: noteCtrl,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Completion Remarks (Optional)',
                  hintText: 'e.g. Verified documents, quote accepted...',
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton.icon(
            onPressed: () => Navigator.of(ctx).pop(true),
            icon: const Icon(Icons.check_circle_outline, size: 18),
            label: const Text('Confirm Complete'),
          ),
        ],
      ),
    );

    final note = noteCtrl.text.trim();
    noteCtrl.dispose();
    if (confirmed == true && context.mounted) {
      context.read<TaskListCubit>().updateStatus(
            task.id,
            TaskStatus.completed,
            completionNote: note.isEmpty ? null : note,
          );
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Task marked as completed')),
      );
    }
  }

  Future<void> _confirmDeleteTask(BuildContext context, CrmTask task) async {
    final confirmed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogCtx) => AlertDialog(
        key: const Key('delete_task_confirm_dialog'),
        title: const Text('Delete Task?'),
        content: Text(
          'Are you sure you want to permanently delete "${task.title}"? This action cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
              foregroundColor: Theme.of(context).colorScheme.onError,
            ),
            onPressed: () => Navigator.of(dialogCtx).pop(true),
            child: const Text('Delete Task'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    await context.read<TaskListCubit>().deleteTask(task.id);
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Task deleted successfully.')),
      );
      Navigator.of(context).pop(true);
    }
  }

  void _postComment(BuildContext context, CrmTask task) {
    final msg = _commentCtrl.text.trim();
    if (msg.isEmpty) return;
    context.read<TaskListCubit>().addComment(
          task.id,
          authorName:
              widget.user.displayName.isEmpty ? 'User' : widget.user.displayName,
          message: msg,
        );
    _commentCtrl.clear();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final dateFmt = DateFormat('MMM d, y • hh:mm a');

    return BlocBuilder<TaskListCubit, TaskListState>(
      builder: (context, state) {
        final task = state.tasks.where((t) => t.id == widget.taskId).firstOrNull;
        if (task == null) {
          return Scaffold(
            appBar: AppBar(title: const Text('Task Details')),
            body: const Center(child: Text('Task not found.')),
          );
        }

        final statusColor = switch (task.status) {
          TaskStatus.completed => const Color(0xFF15803D),
          TaskStatus.inProgress => const Color(0xFF0284C7),
          TaskStatus.pending => const Color(0xFFD97706),
          TaskStatus.overdue => colorScheme.error,
        };

        return Scaffold(
          appBar: AppBar(
            title: Text(task.id),
            actions: [
              TextButton.icon(
                key: const Key('task_detail_assign_button'),
                onPressed: () => _openReassign(context, task, state.employees),
                icon: const Icon(Icons.assignment_ind_outlined, size: 18),
                label: const Text('Assign / Reassign'),
              ),
              IconButton(
                key: const Key('task_detail_delete_button'),
                tooltip: 'Delete Task',
                icon: Icon(
                  Icons.delete_outline_rounded,
                  color: colorScheme.error,
                ),
                onPressed: () => _confirmDeleteTask(context, task),
              ),
              const SizedBox(width: 4),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              // Header Card
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Text(
                              task.title,
                              style: theme.textTheme.headlineSmall?.copyWith(
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.3,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 11,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: statusColor.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              task.status.label,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: statusColor,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Text(
                        task.description.isEmpty
                            ? 'No additional description provided.'
                            : task.description,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                          height: 1.45,
                        ),
                      ),
                      const SizedBox(height: 16),
                      Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        children: [
                          if (task.status != TaskStatus.inProgress)
                            OutlinedButton.icon(
                              onPressed: () => context
                                  .read<TaskListCubit>()
                                  .updateStatus(task.id, TaskStatus.inProgress),
                              icon: const Icon(Icons.play_arrow_rounded, size: 18),
                              label: const Text('Start Progress'),
                            ),
                          if (task.status != TaskStatus.completed)
                            FilledButton.icon(
                              onPressed: () => _openCompleteDialog(context, task),
                              icon: const Icon(Icons.check_circle_outline, size: 18),
                              label: const Text('Mark Complete'),
                            )
                          else
                            OutlinedButton.icon(
                              onPressed: () => context
                                  .read<TaskListCubit>()
                                  .updateStatus(task.id, TaskStatus.pending),
                              icon: const Icon(Icons.replay_rounded, size: 18),
                              label: const Text('Reopen Task'),
                            ),
                          OutlinedButton.icon(
                            onPressed: () =>
                                _openReassign(context, task, state.employees),
                            icon: const Icon(Icons.swap_horiz_rounded, size: 18),
                            label: const Text('Change Assignee'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // Metadata Grid Card
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Task Details',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 24,
                        runSpacing: 14,
                        children: [
                          _DetailItem(
                            label: 'Assigned To',
                            value:
                                '${task.assignedToName} (${task.assignedToDepartment})',
                          ),
                          _DetailItem(
                            label: 'Created By',
                            value: task.createdByName,
                          ),
                          _DetailItem(
                            label: 'Linked Module',
                            value: task.linkedEntityRef != null
                                ? '${task.linkedModule} • ${task.linkedEntityRef}'
                                : task.linkedModule,
                          ),
                          _DetailItem(
                            label: 'Category',
                            value: task.category,
                          ),
                          _DetailItem(
                            label: 'Priority',
                            value: task.priority.label,
                          ),
                          _DetailItem(
                            label: 'Due Date',
                            value: DateFormat('MMM d, y').format(task.dueDate),
                          ),
                          _DetailItem(
                            label: 'Created At',
                            value: dateFmt.format(task.createdAt),
                          ),
                        ],
                      ),
                      if (task.completionNote != null &&
                          task.completionNote!.isNotEmpty) ...[
                        const SizedBox(height: 16),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: const Color(0xFF15803D)
                                .withValues(alpha: 0.10),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Completion Remarks',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFF15803D),
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(task.completionNote!),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // Comments & Activity Timeline
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Activity & Comments (${task.comments.length})',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 12),
                      if (task.comments.isEmpty)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: Text(
                            'No comments or reassignment logs yet.',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: colorScheme.onSurfaceVariant,
                            ),
                          ),
                        )
                      else
                        for (final c in task.comments) ...[
                          Container(
                            width: double.infinity,
                            margin: const EdgeInsets.only(bottom: 10),
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: colorScheme.surfaceContainerLow,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: colorScheme.outlineVariant
                                    .withValues(alpha: 0.6),
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(
                                      c.authorName,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 12.5,
                                      ),
                                    ),
                                    Text(
                                      dateFmt.format(c.createdAt),
                                      style: TextStyle(
                                        fontSize: 11,
                                        color: colorScheme.onSurfaceVariant,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Text(c.message),
                              ],
                            ),
                          ),
                        ],
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _commentCtrl,
                              decoration: const InputDecoration(
                                hintText: 'Add a progress update or comment...',
                              ),
                              onSubmitted: (_) => _postComment(context, task),
                            ),
                          ),
                          const SizedBox(width: 10),
                          FilledButton.icon(
                            onPressed: () => _postComment(context, task),
                            icon: const Icon(Icons.send_rounded, size: 16),
                            label: const Text('Post'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _DetailItem extends StatelessWidget {
  final String label;
  final String value;

  const _DetailItem({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SizedBox(
      width: 220,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label.toUpperCase(),
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.6,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            value,
            style: theme.textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
