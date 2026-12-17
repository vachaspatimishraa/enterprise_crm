import 'package:material_ui/material_ui.dart';
import '../../domain/entities/lead_assignee.dart';
import '../../domain/entities/lead_query.dart';
import '../utils/lead_display_formatters.dart';

class LeadActiveFilters extends StatelessWidget {
  final LeadQuery query;
  final List<LeadAssignee> assignees;
  final VoidCallback onRemoveSource;
  final VoidCallback? onRemoveSources;
  final VoidCallback? onRemoveCategory;
  final VoidCallback? onRemovePriority;
  final VoidCallback? onRemoveState;
  final VoidCallback onRemoveAssignment;
  final VoidCallback onRemoveAssignee;
  final VoidCallback onClearAll;
  final bool isAssignmentLocked;

  const LeadActiveFilters({
    super.key,
    required this.query,
    this.assignees = const [],
    required this.onRemoveSource,
    this.onRemoveSources,
    this.onRemoveCategory,
    this.onRemovePriority,
    this.onRemoveState,
    required this.onRemoveAssignment,
    required this.onRemoveAssignee,
    required this.onClearAll,
    this.isAssignmentLocked = false,
  });

  @override
  Widget build(BuildContext context) {
    final hasSource = query.source != null;
    final hasSources = query.sources != null && query.sources!.isNotEmpty;
    final hasCategory =
        query.category != null && query.category!.trim().isNotEmpty;
    final hasPriority =
        query.priority != null && query.priority!.trim().isNotEmpty;
    final hasState = query.state != null && query.state!.trim().isNotEmpty;
    final hasAssignment = query.isAssigned != null;
    final hasAssignee = query.assignedUserId != null;

    if (!hasSource &&
        !hasSources &&
        !hasCategory &&
        !hasPriority &&
        !hasState &&
        !hasAssignment &&
        !hasAssignee) {
      return const SizedBox.shrink();
    }

    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    String assigneeName = 'User: ${query.assignedUserId}';
    if (hasAssignee) {
      final match = assignees.where((a) => a.id == query.assignedUserId);
      if (match.isNotEmpty) {
        assigneeName = match.first.displayName;
      }
    }

    return Padding(
      padding: const EdgeInsets.only(top: 8, bottom: 4),
      child: Wrap(
        spacing: 8,
        runSpacing: 6,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          if (hasSource)
            InputChip(
              key: const Key('active_filter_source_chip'),
              label: Text(formatLeadSource(query.source!)),
              deleteIcon: const Icon(Icons.close, size: 16),
              onDeleted: onRemoveSource,
              deleteIconColor: colorScheme.onSurfaceVariant,
              visualDensity: VisualDensity.compact,
            ),
          if (hasSources)
            InputChip(
              key: const Key('active_filter_sources_chip'),
              label: Text(
                query.sources!.map(formatLeadSource).join(' + '),
              ),
              deleteIcon: const Icon(Icons.close, size: 16),
              onDeleted: onRemoveSources,
              deleteIconColor: colorScheme.onSurfaceVariant,
              visualDensity: VisualDensity.compact,
            ),
          if (hasCategory)
            InputChip(
              key: const Key('active_filter_category_chip'),
              label: Text('Category: ${query.category!}'),
              deleteIcon: const Icon(Icons.close, size: 16),
              onDeleted: onRemoveCategory,
              deleteIconColor: colorScheme.onSurfaceVariant,
              visualDensity: VisualDensity.compact,
            ),
          if (hasPriority)
            InputChip(
              key: const Key('active_filter_priority_chip'),
              label: Text('Priority: ${query.priority!}'),
              deleteIcon: const Icon(Icons.close, size: 16),
              onDeleted: onRemovePriority,
              deleteIconColor: colorScheme.onSurfaceVariant,
              visualDensity: VisualDensity.compact,
            ),
          if (hasState)
            InputChip(
              key: const Key('active_filter_state_chip'),
              label: Text('State: ${query.state!}'),
              deleteIcon: const Icon(Icons.close, size: 16),
              onDeleted: onRemoveState,
              deleteIconColor: colorScheme.onSurfaceVariant,
              visualDensity: VisualDensity.compact,
            ),
          if (hasAssignment)
            InputChip(
              key: const Key('active_filter_assignment_chip'),
              label: Text(query.isAssigned! ? 'Assigned' : 'Unassigned'),
              deleteIcon: isAssignmentLocked
                  ? null
                  : const Icon(Icons.close, size: 16),
              onDeleted: isAssignmentLocked ? null : onRemoveAssignment,
              deleteIconColor: colorScheme.onSurfaceVariant,
              visualDensity: VisualDensity.compact,
            ),
          if (hasAssignee)
            InputChip(
              key: const Key('active_filter_assignee_chip'),
              label: Text(assigneeName),
              deleteIcon: const Icon(Icons.close, size: 16),
              onDeleted: onRemoveAssignee,
              deleteIconColor: colorScheme.onSurfaceVariant,
              visualDensity: VisualDensity.compact,
            ),
          if (!isAssignmentLocked ||
              hasSource ||
              hasSources ||
              hasCategory ||
              hasPriority ||
              hasState ||
              hasAssignee)
            InkWell(
              key: const Key('active_filters_clear_all'),
              onTap: onClearAll,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                child: Text(
                  'Clear all',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colorScheme.primary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
