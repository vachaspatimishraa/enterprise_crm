import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../domain/entities/lead_query.dart';
import '../../domain/entities/lead_source.dart';
import '../utils/indian_states_and_districts.dart';
import '../utils/lead_location_and_source_presets.dart';
import '../bloc/lead_filter_cubit.dart';
import '../bloc/lead_filter_state.dart';
import '../utils/lead_display_formatters.dart';

Future<void> showLeadFilterModal({
  required BuildContext context,
  required LeadQuery currentQuery,
  required ValueChanged<LeadQuery> onApply,
  required LeadFilterCubit filterCubit,
  bool lockAssignmentToUnassigned = false,
}) async {
  final isMobile = MediaQuery.sizeOf(context).width < 600;

  final content = BlocProvider.value(
    value: filterCubit,
    child: LeadFilterSheet(
      initialQuery: currentQuery,
      onApply: onApply,
      lockAssignmentToUnassigned: lockAssignmentToUnassigned,
    ),
  );

  if (isMobile) {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      useSafeArea: true,
      builder: (sheetContext) => content,
    );
  } else {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => Dialog(
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: content,
        ),
      ),
    );
  }
}

class LeadFilterSheet extends StatefulWidget {
  final LeadQuery initialQuery;
  final ValueChanged<LeadQuery> onApply;
  final bool lockAssignmentToUnassigned;

  const LeadFilterSheet({
    super.key,
    required this.initialQuery,
    required this.onApply,
    this.lockAssignmentToUnassigned = false,
  });

  @override
  State<LeadFilterSheet> createState() => _LeadFilterSheetState();
}

class _LeadFilterSheetState extends State<LeadFilterSheet> {
  late LeadSource? _draftSource;
  late String? _draftCategory;
  late String? _draftPriority;
  late String? _draftState;
  late bool? _draftIsAssigned;
  late String? _draftAssignedUserId;

  @override
  void initState() {
    super.initState();
    _draftSource = widget.initialQuery.source;
    _draftCategory = widget.initialQuery.category;
    _draftPriority = widget.initialQuery.priority;
    _draftState = widget.initialQuery.state;
    _draftIsAssigned = widget.lockAssignmentToUnassigned
        ? false
        : widget.initialQuery.isAssigned;
    _draftAssignedUserId = widget.lockAssignmentToUnassigned
        ? null
        : widget.initialQuery.assignedUserId;

    // Trigger loading assignees if still in initial state
    final cubit = context.read<LeadFilterCubit>();
    if (cubit.state is LeadFilterInitial) {
      cubit.loadAssignableUsers();
    }
  }

  void _onSourceChanged(LeadSource? source) {
    setState(() {
      _draftSource = source;
    });
  }

  void _onAssignmentChanged(bool? isAssigned) {
    if (widget.lockAssignmentToUnassigned) return;
    setState(() {
      _draftIsAssigned = isAssigned;
      if (isAssigned == false) {
        // Unassigned selected -> clear specific assignee
        _draftAssignedUserId = null;
      }
    });
  }

  void _onAssigneeChanged(String? assigneeId) {
    if (widget.lockAssignmentToUnassigned) return;
    setState(() {
      _draftAssignedUserId = assigneeId;
      if (assigneeId != null) {
        // Selecting a specific assignee implies an assigned lead
        _draftIsAssigned = true;
      }
    });
  }

  void _apply() {
    final effectiveIsAssigned = widget.lockAssignmentToUnassigned
        ? false
        : (_draftAssignedUserId != null ? true : _draftIsAssigned);
    final effectiveAssignedUserId = widget.lockAssignmentToUnassigned
        ? null
        : _draftAssignedUserId;

    final updatedQuery = widget.initialQuery.copyWith(
      source: _draftSource,
      clearSource: _draftSource == null,
      clearSources: _draftSource != null,
      category: _draftCategory,
      clearCategory: _draftCategory == null,
      priority: _draftPriority,
      clearPriority: _draftPriority == null,
      state: _draftState,
      clearState: _draftState == null,
      isAssigned: effectiveIsAssigned,
      clearIsAssigned: effectiveIsAssigned == null,
      assignedUserId: effectiveAssignedUserId,
      clearAssignedUser: effectiveAssignedUserId == null,
      page: 1,
    );

    widget.onApply(updatedQuery);
    Navigator.of(context).pop();
  }

  void _clear() {
    final clearedQuery = widget.initialQuery.copyWith(
      clearSource: true,
      clearSources: true,
      clearCategory: true,
      clearPriority: true,
      clearState: true,
      clearIsAssigned: !widget.lockAssignmentToUnassigned,
      isAssigned: widget.lockAssignmentToUnassigned ? false : null,
      clearAssignedUser: true,
      page: 1,
    );

    widget.onApply(clearedQuery);
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Header
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Filters',
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              IconButton(
                key: const Key('filter_close_button'),
                icon: const Icon(Icons.close),
                tooltip: 'Cancel',
                onPressed: () => Navigator.of(context).pop(),
              ),
            ],
          ),
          const Divider(height: 16),

          // Lead Source Section
          Text(
            'Lead Source',
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w600,
              color: colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 4),
          RadioGroup<LeadSource?>(
            groupValue: _draftSource,
            onChanged: _onSourceChanged,
            child: Column(
              children: [
                RadioListTile<LeadSource?>(
                  key: const Key('filter_source_all'),
                  title: const Text('All'),
                  value: null,
                  dense: true,
                  visualDensity: VisualDensity.compact,
                  contentPadding: EdgeInsets.zero,
                ),
                RadioListTile<LeadSource?>(
                  key: const Key('filter_source_manual'),
                  title: Text(formatLeadSource(LeadSource.manual)),
                  value: LeadSource.manual,
                  dense: true,
                  visualDensity: VisualDensity.compact,
                  contentPadding: EdgeInsets.zero,
                ),
                RadioListTile<LeadSource?>(
                  key: const Key('filter_source_excel'),
                  title: Text(formatLeadSource(LeadSource.excel)),
                  value: LeadSource.excel,
                  dense: true,
                  visualDensity: VisualDensity.compact,
                  contentPadding: EdgeInsets.zero,
                ),
                RadioListTile<LeadSource?>(
                  key: const Key('filter_source_csv'),
                  title: Text(formatLeadSource(LeadSource.csv)),
                  value: LeadSource.csv,
                  dense: true,
                  visualDensity: VisualDensity.compact,
                  contentPadding: EdgeInsets.zero,
                ),
                RadioListTile<LeadSource?>(
                  key: const Key('filter_source_portal'),
                  title: Text(formatLeadSource(LeadSource.portal)),
                  value: LeadSource.portal,
                  dense: true,
                  visualDensity: VisualDensity.compact,
                  contentPadding: EdgeInsets.zero,
                ),
                RadioListTile<LeadSource?>(
                  key: const Key('filter_source_meta_campaign'),
                  title: Text(formatLeadSource(LeadSource.metaCampaign)),
                  value: LeadSource.metaCampaign,
                  dense: true,
                  visualDensity: VisualDensity.compact,
                  contentPadding: EdgeInsets.zero,
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // Assignment State Section
          Text(
            'Assignment',
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w600,
              color: colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 4),
          if (widget.lockAssignmentToUnassigned) ...[
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Text(
                'Locked to Unassigned in distribution mode.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                  fontStyle: FontStyle.italic,
                ),
              ),
            ),
          ] else ...[
            RadioGroup<bool?>(
              groupValue: _draftIsAssigned,
              onChanged: _onAssignmentChanged,
              child: Column(
                children: [
                  RadioListTile<bool?>(
                    key: const Key('filter_assignment_all'),
                    title: const Text('All'),
                    value: null,
                    dense: true,
                    visualDensity: VisualDensity.compact,
                    contentPadding: EdgeInsets.zero,
                  ),
                  RadioListTile<bool?>(
                    key: const Key('filter_assignment_assigned'),
                    title: const Text('Assigned'),
                    value: true,
                    dense: true,
                    visualDensity: VisualDensity.compact,
                    contentPadding: EdgeInsets.zero,
                  ),
                  RadioListTile<bool?>(
                    key: const Key('filter_assignment_unassigned'),
                    title: const Text('Unassigned'),
                    value: false,
                    dense: true,
                    visualDensity: VisualDensity.compact,
                    contentPadding: EdgeInsets.zero,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            // Assigned User Section
            Text(
              'Assigned User',
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w600,
                color: colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 6),
            BlocBuilder<LeadFilterCubit, LeadFilterState>(
              builder: (context, state) {
                if (state is LeadFilterLoading || state is LeadFilterInitial) {
                  return const Padding(
                    padding: EdgeInsets.symmetric(vertical: 8),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                        SizedBox(width: 8),
                        Text('Loading assignees...'),
                      ],
                    ),
                  );
                }

                if (state is LeadFilterFailure) {
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      children: [
                        Icon(
                          Icons.error_outline,
                          size: 18,
                          color: colorScheme.error,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            state.message,
                            style: TextStyle(
                              color: colorScheme.error,
                              fontSize: 13,
                            ),
                          ),
                        ),
                        TextButton(
                          onPressed: () {
                            context
                                .read<LeadFilterCubit>()
                                .retryAssignableUsers();
                          },
                          child: const Text('Retry'),
                        ),
                      ],
                    ),
                  );
                }

                if (state is LeadFilterReady) {
                  final hasCurrentSelection =
                      _draftAssignedUserId == null ||
                      state.assignees.any((a) => a.id == _draftAssignedUserId);

                  return DropdownButtonFormField<String?>(
                    key: const Key('filter_assignee_dropdown'),
                    initialValue: _draftAssignedUserId,
                    decoration: InputDecoration(
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    items: [
                      const DropdownMenuItem<String?>(
                        value: null,
                        child: Text('All Assignees'),
                      ),
                      if (!hasCurrentSelection && _draftAssignedUserId != null)
                        DropdownMenuItem<String?>(
                          value: _draftAssignedUserId,
                          child: Text('User: $_draftAssignedUserId'),
                        ),
                      ...state.assignees.map(
                        (assignee) => DropdownMenuItem<String?>(
                          value: assignee.id,
                          child: Text(assignee.displayName),
                        ),
                      ),
                    ],
                    onChanged: _onAssigneeChanged,
                  );
                }

                return const SizedBox.shrink();
              },
            ),
          ],
          const SizedBox(height: 16),

          // Category, Priority & State Section
          Text(
            'Category, Priority & Location',
            style: theme.textTheme.labelLarge?.copyWith(
              fontWeight: FontWeight.w600,
              color: colorScheme.primary,
            ),
          ),
          const SizedBox(height: 8),
          DropdownButtonFormField<String?>(
            key: const Key('filter_category_dropdown'),
            initialValue: defaultLeadCategories.contains(_draftCategory)
                ? _draftCategory
                : null,
            isExpanded: true,
            decoration: const InputDecoration(
              labelText: 'Category',
              isDense: true,
              border: OutlineInputBorder(),
            ),
            items: [
              const DropdownMenuItem<String?>(
                value: null,
                child: Text('All Categories'),
              ),
              ...defaultLeadCategories.map(
                (c) => DropdownMenuItem<String?>(value: c, child: Text(c)),
              ),
            ],
            onChanged: (val) => setState(() => _draftCategory = val),
          ),
          const SizedBox(height: 10),
          DropdownButtonFormField<String?>(
            key: const Key('filter_priority_dropdown'),
            initialValue: defaultPrioritySuggestions.contains(_draftPriority)
                ? _draftPriority
                : null,
            isExpanded: true,
            decoration: const InputDecoration(
              labelText: 'Priority',
              isDense: true,
              border: OutlineInputBorder(),
            ),
            items: [
              const DropdownMenuItem<String?>(
                value: null,
                child: Text('All Priorities'),
              ),
              ...defaultPrioritySuggestions.map(
                (p) => DropdownMenuItem<String?>(value: p, child: Text(p)),
              ),
            ],
            onChanged: (val) => setState(() => _draftPriority = val),
          ),
          const SizedBox(height: 10),
          DropdownButtonFormField<String?>(
            key: const Key('filter_state_dropdown'),
            initialValue: indianStatesAndUTs.contains(_draftState)
                ? _draftState
                : null,
            isExpanded: true,
            decoration: const InputDecoration(
              labelText: 'State / UT',
              isDense: true,
              border: OutlineInputBorder(),
            ),
            items: [
              const DropdownMenuItem<String?>(
                value: null,
                child: Text('All States / UTs'),
              ),
              ...indianStatesAndUTs.map(
                (s) => DropdownMenuItem<String?>(value: s, child: Text(s)),
              ),
            ],
            onChanged: (val) => setState(() => _draftState = val),
          ),
          const SizedBox(height: 20),

          // Action Buttons
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  key: const Key('filter_clear_button'),
                  onPressed: _clear,
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                  ),
                  child: const Text('Clear Filters'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton(
                  key: const Key('filter_apply_button'),
                  onPressed: _apply,
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                  ),
                  child: const Text('Apply Filters'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
