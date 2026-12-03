import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../auth/domain/entities/current_user.dart';
import '../../../auth/presentation/screens/access_restricted_screen.dart';
import '../../domain/entities/attendance_record.dart';
import '../../domain/policies/hr_access_policy.dart';
import '../../domain/repositories/attendance_management_repository.dart';
import '../../domain/repositories/attendance_repository.dart';
import '../../domain/repositories/employee_repository.dart';
import '../bloc/attendance_list_cubit.dart';
import '../bloc/attendance_list_state.dart';
import '../widgets/attendance_status_badge.dart';
import 'attendance_details_dialog.dart';
import 'manual_attendance_screen.dart';

/// Unified Attendance Management screen combining selected-date review,
/// interactive monthly calendar, and searchable attendance history.
class AttendanceListScreen extends StatelessWidget {
  final CurrentUser user;
  final AttendanceRepository repository;
  final EmployeeRepository? employeeRepository;
  final String? initialEmployeeId;
  final DateTime? initialDate;
  final DateTime? initialCalendarMonth;
  final DateTime? referenceDate;
  final AttendanceViewMode initialViewMode;

  const AttendanceListScreen({
    super.key,
    required this.user,
    required this.repository,
    this.employeeRepository,
    this.initialEmployeeId,
    this.initialDate,
    this.initialCalendarMonth,
    this.referenceDate,
    this.initialViewMode = AttendanceViewMode.list,
  });

  @override
  Widget build(BuildContext context) {
    if (!HrAccessPolicy.canViewHrRecords(user)) {
      return const AccessRestrictedScreen();
    }

    return BlocProvider(
      create: (_) => AttendanceListCubit(
        repository,
        initialEmployeeId: initialEmployeeId,
        initialDate: initialDate,
        initialViewMode: initialViewMode,
      )..loadAttendance(),
      child: _AttendanceListView(
        user: user,
        repository: repository,
        employeeRepository: employeeRepository,
        initialCalendarMonth: initialCalendarMonth ?? initialDate,
        referenceDate: referenceDate ?? initialDate,
      ),
    );
  }
}

class _AttendanceListView extends StatefulWidget {
  final CurrentUser user;
  final AttendanceRepository repository;
  final EmployeeRepository? employeeRepository;
  final DateTime? initialCalendarMonth;
  final DateTime? referenceDate;

  const _AttendanceListView({
    required this.user,
    required this.repository,
    this.employeeRepository,
    this.initialCalendarMonth,
    this.referenceDate,
  });

  @override
  State<_AttendanceListView> createState() => _AttendanceListViewState();
}

class _AttendanceListViewState extends State<_AttendanceListView> {
  final TextEditingController _searchController = TextEditingController();
  late DateTime _calendarMonth;

  static const List<String> _statuses = [
    'All',
    'Present',
    'Absent',
    'Half-day',
    'On Leave',
  ];

  @override
  void initState() {
    super.initState();
    final initial = widget.initialCalendarMonth ?? DateTime.utc(2026, 9, 1);
    _calendarMonth = DateTime.utc(initial.year, initial.month, 1);
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _onSearchChanged(String query) {
    context.read<AttendanceListCubit>().setSearchQuery(query);
  }

  void _openDetails(AttendanceRecord record) {
    AttendanceDetailsDialog.show(context, record);
  }

  void _syncCalendarMonth(DateTime date) {
    setState(() {
      _calendarMonth = DateTime.utc(date.year, date.month, 1);
    });
  }

  String _formatDate(DateTime date) {
    final y = date.year.toString().padLeft(4, '0');
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  bool _isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  Future<void> _pickDateFilter() async {
    final cubit = context.read<AttendanceListCubit>();
    final picked = await showDatePicker(
      context: context,
      initialDate:
          cubit.state.selectedDate ?? widget.referenceDate ?? _calendarMonth,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
    );
    if (picked != null && mounted) {
      cubit.setSelectedDate(picked);
      _syncCalendarMonth(picked);
    }
  }

  Future<void> _pickDateRangeFilter() async {
    final cubit = context.read<AttendanceListCubit>();
    final initialStart =
        cubit.state.startDate ??
        cubit.state.selectedDate ??
        widget.referenceDate ??
        _calendarMonth;
    final initialEnd = cubit.state.endDate ?? initialStart;
    final picked = await showDateRangePicker(
      context: context,
      initialDateRange: DateTimeRange(start: initialStart, end: initialEnd),
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
    );
    if (picked != null && mounted) {
      cubit.setDateRange(picked.start, picked.end);
      _syncCalendarMonth(picked.start);
    }
  }

  EmployeeRepository? _resolveEmployeeRepository(BuildContext context) {
    if (widget.employeeRepository != null) return widget.employeeRepository;
    try {
      return context.read<EmployeeRepository?>();
    } catch (_) {
      return null;
    }
  }

  Future<void> _openManualAttendance(
    BuildContext context,
    AttendanceListState state,
    EmployeeRepository employeeRepository,
  ) async {
    final repo = widget.repository;
    if (repo is! AttendanceManagementRepository) return;
    final managementRepo = repo as AttendanceManagementRepository;
    final initialDate =
        state.selectedDate ??
        state.startDate ??
        widget.referenceDate ??
        _calendarMonth;
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => ManualAttendanceScreen(
          user: widget.user,
          repository: managementRepo,
          employeeRepository: employeeRepository,
          initialDate: initialDate,
        ),
      ),
    );
    if (saved == true && context.mounted) {
      await context.read<AttendanceListCubit>().refresh();
      if (!context.mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(content: Text('Attendance saved.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final employeeRepo = _resolveEmployeeRepository(context);
    final canManage =
        HrAccessPolicy.canManageAttendance(widget.user) &&
        widget.repository is AttendanceManagementRepository &&
        employeeRepo != null;

    return BlocBuilder<AttendanceListCubit, AttendanceListState>(
      builder: (context, state) {
        return Scaffold(
          key: const Key('attendance_list_scaffold'),
          appBar: AppBar(
            title: const Text('Attendance Management'),
            actions: [
              IconButton(
                key: const Key('attendance_refresh_button'),
                icon: const Icon(Icons.refresh),
                tooltip: 'Refresh',
                onPressed: () => context.read<AttendanceListCubit>().refresh(),
              ),
            ],
          ),
          floatingActionButton: canManage
              ? FloatingActionButton.extended(
                  key: const Key('attendance_list_add_button'),
                  icon: const Icon(Icons.edit_calendar_outlined),
                  label: const Text('Add Attendance'),
                  onPressed: () =>
                      _openManualAttendance(context, state, employeeRepo),
                )
              : null,
          body: LayoutBuilder(
            builder: (context, constraints) {
              final isHeightConstrained = constraints.maxHeight < 560;
              final headerControls =
                  _buildHeaderControls(context, state, colorScheme);

              if (isHeightConstrained) {
                return SingleChildScrollView(
                  scrollDirection: Axis.vertical,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      headerControls,
                      _buildBody(
                        context,
                        state,
                        theme,
                        colorScheme,
                        isInsideScrollable: true,
                      ),
                    ],
                  ),
                );
              }

              return Column(
                children: [
                  headerControls,
                  Expanded(
                    child: _buildBody(
                      context,
                      state,
                      theme,
                      colorScheme,
                      isInsideScrollable: false,
                    ),
                  ),
                ],
              );
            },
          ),
        );
      },
    );
  }

  Widget _buildHeaderControls(
    BuildContext context,
    AttendanceListState state,
    ColorScheme colorScheme,
  ) {
    return Card(
      margin: const EdgeInsets.all(16.0),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: colorScheme.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Top Row: Search and View Mode toggle (responsive layout)
            LayoutBuilder(
              builder: (context, constraints) {
                final isNarrow = constraints.maxWidth < 560;
                final searchField = TextField(
                  key: const Key('attendance_search_field'),
                  controller: _searchController,
                  onChanged: _onSearchChanged,
                  decoration: InputDecoration(
                    hintText: 'Search by employee, status, remarks...',
                    prefixIcon: const Icon(Icons.search, size: 20),
                    isDense: true,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                    suffixIcon: _searchController.text.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear, size: 16),
                            onPressed: () {
                              _searchController.clear();
                              _onSearchChanged('');
                            },
                          )
                        : null,
                  ),
                );

                final viewModeToggle = SegmentedButton<AttendanceViewMode>(
                  key: const Key('attendance_view_mode_toggle'),
                  segments: const [
                    ButtonSegment(
                      value: AttendanceViewMode.list,
                      icon: Icon(Icons.list_alt, size: 18),
                      label: Text('List'),
                    ),
                    ButtonSegment(
                      value: AttendanceViewMode.calendar,
                      icon: Icon(Icons.calendar_month, size: 18),
                      label: Text('Calendar'),
                    ),
                  ],
                  selected: {state.viewMode},
                  onSelectionChanged: (selected) {
                    context.read<AttendanceListCubit>().setViewMode(
                      selected.first,
                    );
                  },
                );

                if (isNarrow) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      searchField,
                      const SizedBox(height: 8),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: viewModeToggle,
                      ),
                    ],
                  );
                }

                return Row(
                  children: [
                    Expanded(child: searchField),
                    const SizedBox(width: 12),
                    viewModeToggle,
                  ],
                );
              },
            ),
            const SizedBox(height: 12),

            // Date Scope & History Controls
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  ChoiceChip(
                    key: const Key('attendance_date_chip_all'),
                    label: const Text('All Dates'),
                    selected:
                        state.selectedDate == null && !state.hasDateRange,
                    onSelected: (_) {
                      context.read<AttendanceListCubit>().clearDateFilters();
                    },
                  ),
                  if (widget.referenceDate != null) ...[
                    const SizedBox(width: 8),
                    FilterChip(
                      key: const Key('attendance_date_chip_selected'),
                      avatar: const Icon(Icons.today_outlined, size: 16),
                      label: Text(
                        'Selected: ${_formatDate(widget.referenceDate!)}',
                      ),
                      selected:
                          state.selectedDate != null &&
                          _isSameDay(
                            state.selectedDate!,
                            widget.referenceDate!,
                          ),
                      onSelected: (selected) {
                        final cubit = context.read<AttendanceListCubit>();
                        if (selected) {
                          cubit.setSelectedDate(widget.referenceDate);
                          _syncCalendarMonth(widget.referenceDate!);
                        } else {
                          cubit.clearDateFilters();
                        }
                      },
                    ),
                  ],
                  const SizedBox(width: 8),
                  OutlinedButton.icon(
                    key: const Key('attendance_date_picker_button'),
                    icon: const Icon(Icons.event, size: 16),
                    label: Text(
                      state.selectedDate != null
                          ? _formatDate(state.selectedDate!)
                          : 'Pick Date',
                    ),
                    onPressed: _pickDateFilter,
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton.icon(
                    key: const Key('attendance_date_range_button'),
                    icon: const Icon(Icons.date_range_outlined, size: 16),
                    label: Text(
                      state.hasDateRange
                          ? '${_formatDate(state.startDate!)} – ${_formatDate(state.endDate!)}'
                          : 'Date Range',
                    ),
                    onPressed: _pickDateRangeFilter,
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton.icon(
                    key: const Key('attendance_sort_button'),
                    icon: const Icon(Icons.swap_vert, size: 16),
                    label: Text(
                      state.sortOrder == AttendanceSortOrder.newestFirst
                          ? 'Newest first'
                          : 'Oldest first',
                    ),
                    onPressed: () {
                      context.read<AttendanceListCubit>().toggleSortOrder();
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),

            // Status Filter Chips & Reset
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final status in _statuses)
                    Padding(
                      padding: const EdgeInsets.only(right: 8.0),
                      child: FilterChip(
                        key: Key('attendance_filter_chip_$status'),
                        label: Text(status),
                        selected: status == 'All'
                            ? state.selectedStatus == null
                            : state.selectedStatus == status,
                        onSelected: (selected) {
                          context.read<AttendanceListCubit>().setStatusFilter(
                            status == 'All' || !selected ? null : status,
                          );
                        },
                      ),
                    ),
                  if (state.hasActiveFilters) ...[
                    const SizedBox(width: 4),
                    TextButton.icon(
                      key: const Key('attendance_reset_filters_button'),
                      icon: const Icon(Icons.close, size: 16),
                      label: const Text('Reset'),
                      onPressed: () {
                        _searchController.clear();
                        context.read<AttendanceListCubit>().resetFilters();
                      },
                    ),
                  ],
                ],
              ),
            ),
            if (state.isLoaded) ...[
              const SizedBox(height: 8),
              Text(
                'Showing ${state.filteredRecords.length} of ${state.records.length} records',
                key: const Key('attendance_results_summary'),
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildBody(
    BuildContext context,
    AttendanceListState state,
    ThemeData theme,
    ColorScheme colorScheme, {
    bool isInsideScrollable = false,
  }) {
    if (state.isLoading) {
      return const Center(
        child: CircularProgressIndicator(
          key: Key('attendance_loading_indicator'),
        ),
      );
    }

    if (state.isFailure) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.error_outline,
                size: 48,
                color: Colors.redAccent,
              ),
              const SizedBox(height: 12),
              Text(
                state.errorMessage ?? 'An error occurred loading attendance.',
                style: const TextStyle(fontSize: 16),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              ElevatedButton.icon(
                key: const Key('attendance_retry_button'),
                icon: const Icon(Icons.refresh),
                label: const Text('Retry'),
                onPressed: () => context.read<AttendanceListCubit>().refresh(),
              ),
            ],
          ),
        ),
      );
    }

    if (state.viewMode == AttendanceViewMode.calendar) {
      return _buildCalendarView(
        context,
        state,
        theme,
        colorScheme,
        isInsideScrollable: isInsideScrollable,
      );
    }

    if (state.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.event_note_outlined,
                size: 48,
                color: Colors.grey,
              ),
              const SizedBox(height: 12),
              const Text(
                'No attendance records found',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 6),
              const Text(
                'Try adjusting search or filter options.',
                style: TextStyle(color: Colors.grey),
              ),
            ],
          ),
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        return constraints.maxWidth >= 600
            ? _buildDesktopTable(
                context,
                state.filteredRecords,
                colorScheme,
                isInsideScrollable: isInsideScrollable,
              )
            : _buildMobileList(
                context,
                state.filteredRecords,
                isInsideScrollable: isInsideScrollable,
              );
      },
    );
  }

  Widget _buildMobileList(
    BuildContext context,
    List<AttendanceRecord> records, {
    bool isInsideScrollable = false,
  }) {
    return ListView.separated(
      key: const Key('attendance_mobile_list'),
      shrinkWrap: isInsideScrollable,
      physics: isInsideScrollable ? const NeverScrollableScrollPhysics() : null,
      padding: const EdgeInsets.all(16.0),
      itemCount: records.length,
      separatorBuilder: (_, _) => const SizedBox(height: 12),
      itemBuilder: (context, index) {
        final r = records[index];
        return _AttendanceCard(
          key: Key('attendance_card_${r.id}'),
          record: r,
          onTap: () => _openDetails(r),
        );
      },
    );
  }

  Widget _buildDesktopTable(
    BuildContext context,
    List<AttendanceRecord> records,
    ColorScheme colorScheme, {
    bool isInsideScrollable = false,
  }) {
    return SingleChildScrollView(
      key: const Key('attendance_desktop_table_scroll'),
      physics: isInsideScrollable ? const NeverScrollableScrollPhysics() : null,
      padding: const EdgeInsets.all(16.0),
      child: Card(
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: colorScheme.outlineVariant),
        ),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: DataTable(
            columns: const [
              DataColumn(label: Text('Date')),
              DataColumn(label: Text('Employee ID')),
              DataColumn(label: Text('Status')),
              DataColumn(label: Text('Check In')),
              DataColumn(label: Text('Check Out')),
              DataColumn(label: Text('Remarks')),
              DataColumn(label: Text('Action')),
            ],
            rows: [
              for (final r in records)
                DataRow(
                  key: ValueKey('attendance_row_${r.id}'),
                  cells: [
                    DataCell(
                      Text(
                        r.formattedDate,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                    DataCell(Text(r.employeeId)),
                    DataCell(AttendanceStatusBadge(status: r.attendanceStatus)),
                    DataCell(Text(r.formattedCheckIn ?? '—')),
                    DataCell(Text(r.formattedCheckOut ?? '—')),
                    DataCell(Text(r.remarks ?? '—')),
                    DataCell(
                      TextButton(
                        key: Key('attendance_details_button_${r.id}'),
                        child: const Text('Details'),
                        onPressed: () => _openDetails(r),
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCalendarView(
    BuildContext context,
    AttendanceListState state,
    ThemeData theme,
    ColorScheme colorScheme, {
    bool isInsideScrollable = false,
  }) {
    final year = _calendarMonth.year;
    final month = _calendarMonth.month;
    final daysInMonth = DateTime(year, month + 1, 0).day;
    final firstWeekday = DateTime(year, month, 1).weekday % 7; // Sunday = 0

    final monthName = _monthName(month);
    final jumpTarget = state.selectedDate ?? widget.referenceDate;
    final showJumpButton =
        jumpTarget != null &&
        (jumpTarget.year != year || jumpTarget.month != month);

    final calendarPanel = ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 400),
      child: Column(
        key: const Key('attendance_calendar_panel'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          // Month Header
          Card(
            elevation: 0,
            margin: EdgeInsets.zero,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: BorderSide(color: colorScheme.outlineVariant),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: 8.0,
                vertical: 4.0,
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  IconButton(
                    key: const Key('calendar_prev_month_button'),
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(Icons.chevron_left),
                    onPressed: () {
                      setState(() {
                        _calendarMonth = DateTime.utc(
                          month == 1 ? year - 1 : year,
                          month == 1 ? 12 : month - 1,
                          1,
                        );
                      });
                    },
                  ),
                  Expanded(
                    child: Center(
                      child: Text(
                        '$monthName $year',
                        key: const Key('calendar_month_title'),
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                  if (showJumpButton)
                    TextButton(
                      key: const Key('calendar_jump_selected_button'),
                      style: TextButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                      ),
                      onPressed: () => _syncCalendarMonth(jumpTarget),
                      child: const Text('Selected'),
                    ),
                  IconButton(
                    key: const Key('calendar_next_month_button'),
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(Icons.chevron_right),
                    onPressed: () {
                      setState(() {
                        _calendarMonth = DateTime.utc(
                          month == 12 ? year + 1 : year,
                          month == 12 ? 1 : month + 1,
                          1,
                        );
                      });
                    },
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),

          // Compact Calendar Grid Card
          Card(
            key: const Key('attendance_calendar_grid_card'),
            elevation: 0,
            margin: EdgeInsets.zero,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: BorderSide(color: colorScheme.outlineVariant),
            ),
            child: Padding(
              padding: const EdgeInsets.all(10.0),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Row(
                    children: [
                      _WeekdayLabel('Sun'),
                      _WeekdayLabel('Mon'),
                      _WeekdayLabel('Tue'),
                      _WeekdayLabel('Wed'),
                      _WeekdayLabel('Thu'),
                      _WeekdayLabel('Fri'),
                      _WeekdayLabel('Sat'),
                    ],
                  ),
                  const Divider(height: 12),
                  GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 7,
                          mainAxisExtent: 38,
                          mainAxisSpacing: 4,
                          crossAxisSpacing: 4,
                        ),
                    itemCount: firstWeekday + daysInMonth,
                    itemBuilder: (context, index) {
                      if (index < firstWeekday) {
                        return const SizedBox.shrink();
                      }
                      final dayNum = index - firstWeekday + 1;
                      final date = DateTime.utc(year, month, dayNum);
                      final hasRecords = state.hasRecordsOnDay(date);
                      final isSelected =
                          state.selectedDate != null &&
                          state.selectedDate!.isAtSameMomentAs(date);
                      final isInRange =
                          state.hasDateRange &&
                          (state.startDate == null ||
                              !date.isBefore(state.startDate!)) &&
                          (state.endDate == null ||
                              !date.isAfter(state.endDate!));

                      return InkWell(
                        onTap: () {
                          context.read<AttendanceListCubit>().setSelectedDate(
                            isSelected ? null : date,
                          );
                        },
                        borderRadius: BorderRadius.circular(8),
                        child: Container(
                          decoration: BoxDecoration(
                            color: isSelected
                                ? colorScheme.primaryContainer
                                : isInRange
                                ? colorScheme.secondaryContainer.withValues(
                                    alpha: 0.6,
                                  )
                                : hasRecords
                                ? colorScheme.surfaceContainerHighest
                                      .withValues(alpha: 0.5)
                                : null,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: isSelected
                                  ? colorScheme.primary
                                  : isInRange
                                  ? colorScheme.secondary
                                  : Colors.transparent,
                              width: 1.5,
                            ),
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                '$dayNum',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight:
                                      isSelected || isInRange || hasRecords
                                      ? FontWeight.bold
                                      : FontWeight.normal,
                                  color: isSelected
                                      ? colorScheme.onPrimaryContainer
                                      : null,
                                ),
                              ),
                              if (hasRecords) ...[
                                const SizedBox(height: 1),
                                Container(
                                  key: Key('calendar_day_badge_$dayNum'),
                                  width: 5,
                                  height: 5,
                                  decoration: BoxDecoration(
                                    color: isSelected
                                        ? colorScheme.primary
                                        : colorScheme.secondary,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );

    final recordsPanel = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                state.selectedDate != null
                    ? 'Records for ${_formatDate(state.selectedDate!)}'
                    : state.hasDateRange
                    ? 'Records for ${_formatDate(state.startDate!)} – ${_formatDate(state.endDate!)}'
                    : 'All Filtered Records',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            if (state.selectedDate != null || state.hasDateRange)
              TextButton(
                key: const Key('calendar_clear_day_button'),
                onPressed: () {
                  context.read<AttendanceListCubit>().clearDateFilters();
                },
                child: const Text('Show all'),
              ),
          ],
        ),
        const SizedBox(height: 8),
        if (state.filteredRecords.isEmpty)
          Card(
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: BorderSide(color: colorScheme.outlineVariant),
            ),
            child: const Padding(
              padding: EdgeInsets.all(24.0),
              child: Center(
                child: Text(
                  'No attendance records found for this selection.',
                  style: TextStyle(color: Colors.grey),
                ),
              ),
            ),
          )
        else
          for (final r in state.filteredRecords)
            Padding(
              padding: const EdgeInsets.only(bottom: 8.0),
              child: _AttendanceCard(
                key: Key('calendar_attendance_card_${r.id}'),
                record: r,
                onTap: () => _openDetails(r),
              ),
            ),
      ],
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= 840 && !isInsideScrollable;
        if (isWide) {
          return Padding(
            padding: const EdgeInsets.all(16.0),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SingleChildScrollView(
                  child: SizedBox(width: 360, child: calendarPanel),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: SingleChildScrollView(child: recordsPanel),
                ),
              ],
            ),
          );
        }

        final content = Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(child: calendarPanel),
              const SizedBox(height: 16),
              recordsPanel,
            ],
          ),
        );

        return isInsideScrollable
            ? content
            : SingleChildScrollView(child: content);
      },
    );
  }

  String _monthName(int month) {
    const names = [
      'January',
      'February',
      'March',
      'April',
      'May',
      'June',
      'July',
      'August',
      'September',
      'October',
      'November',
      'December',
    ];
    return names[month - 1];
  }
}

class _WeekdayLabel extends StatelessWidget {
  final String text;

  const _WeekdayLabel(this.text);

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Center(
        child: Text(
          text,
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.bold,
            color: Colors.grey,
          ),
        ),
      ),
    );
  }
}

class _AttendanceCard extends StatelessWidget {
  final AttendanceRecord record;
  final VoidCallback onTap;

  const _AttendanceCard({super.key, required this.record, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: colorScheme.outlineVariant),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      record.formattedDate,
                      style: const TextStyle(fontWeight: FontWeight.bold),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 8),
                  AttendanceStatusBadge(status: record.attendanceStatus),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                'Employee: ${record.employeeId}',
                style: TextStyle(
                  color: colorScheme.onSurfaceVariant,
                  fontSize: 13,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 16,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.login, size: 14, color: colorScheme.primary),
                      const SizedBox(width: 4),
                      Text(
                        'In: ${record.formattedCheckIn ?? '—'}',
                        style: const TextStyle(fontSize: 12),
                      ),
                    ],
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.logout,
                        size: 14,
                        color: colorScheme.secondary,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        'Out: ${record.formattedCheckOut ?? '—'}',
                        style: const TextStyle(fontSize: 12),
                      ),
                    ],
                  ),
                ],
              ),
              if (record.remarks != null &&
                  record.remarks!.trim().isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  record.remarks!,
                  style: TextStyle(
                    fontStyle: FontStyle.italic,
                    fontSize: 12,
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
