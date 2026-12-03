import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/entities/attendance_record.dart';
import '../../domain/repositories/attendance_repository.dart';
import 'attendance_list_state.dart';

/// Cubit managing attendance listing, calendar view, filtering, and search.
class AttendanceListCubit extends Cubit<AttendanceListState> {
  final AttendanceRepository _repository;
  final String? initialEmployeeId;
  final DateTime? initialDate;
  int _loadRequestId = 0;

  AttendanceListCubit(
    this._repository, {
    this.initialEmployeeId,
    this.initialDate,
    AttendanceViewMode initialViewMode = AttendanceViewMode.list,
  }) : super(
         AttendanceListState(
           selectedEmployeeId: initialEmployeeId,
           selectedDate: initialDate,
           viewMode: initialViewMode,
         ),
       );

  /// Loads attendance records from the repository.
  Future<void> loadAttendance() async {
    final requestId = ++_loadRequestId;
    emit(state.copyWith(status: AttendanceListStatus.loading));
    try {
      final records = await _repository.getAttendanceRecords(
        employeeId: state.selectedEmployeeId,
        startDate: initialDate,
        endDate: initialDate,
      );
      if (isClosed || requestId != _loadRequestId) return;

      final filtered = _applyFilters(
        records,
        query: state.searchQuery,
        status: state.selectedStatus,
        date: state.selectedDate,
        startDate: state.startDate,
        endDate: state.endDate,
        employeeId: state.selectedEmployeeId,
        sortOrder: state.sortOrder,
      );

      emit(
        state.copyWith(
          status: AttendanceListStatus.loaded,
          records: records,
          filteredRecords: filtered,
          errorMessage: () => null,
        ),
      );
    } on AttendanceException catch (e) {
      if (isClosed || requestId != _loadRequestId) return;
      emit(
        state.copyWith(
          status: AttendanceListStatus.failure,
          errorMessage: () => e.message,
        ),
      );
    } catch (_) {
      if (isClosed || requestId != _loadRequestId) return;
      emit(
        state.copyWith(
          status: AttendanceListStatus.failure,
          errorMessage: () =>
              'Failed to load attendance records. Please try again.',
        ),
      );
    }
  }

  /// Sets the search query and filters records locally.
  void setSearchQuery(String query) {
    final filtered = _applyFilters(
      state.records,
      query: query,
      status: state.selectedStatus,
      date: state.selectedDate,
      startDate: state.startDate,
      endDate: state.endDate,
      employeeId: state.selectedEmployeeId,
      sortOrder: state.sortOrder,
    );
    emit(state.copyWith(searchQuery: query, filteredRecords: filtered));
  }

  /// Sets the status filter (e.g. 'Present', 'Absent', 'Half-day', 'On Leave').
  void setStatusFilter(String? status) {
    final filtered = _applyFilters(
      state.records,
      query: state.searchQuery,
      status: status,
      date: state.selectedDate,
      startDate: state.startDate,
      endDate: state.endDate,
      employeeId: state.selectedEmployeeId,
      sortOrder: state.sortOrder,
    );
    emit(
      state.copyWith(selectedStatus: () => status, filteredRecords: filtered),
    );
  }

  /// Sets the selected calendar/filter date and clears any active range filter.
  void setSelectedDate(DateTime? date) {
    final normalized = date != null ? _normalizeUtcDate(date) : null;
    final filtered = _applyFilters(
      state.records,
      query: state.searchQuery,
      status: state.selectedStatus,
      date: normalized,
      startDate: null,
      endDate: null,
      employeeId: state.selectedEmployeeId,
      sortOrder: state.sortOrder,
    );
    emit(
      state.copyWith(
        selectedDate: () => normalized,
        startDate: () => null,
        endDate: () => null,
        filteredRecords: filtered,
      ),
    );
  }

  /// Sets an inclusive date range filter and clears any single selected date.
  void setDateRange(DateTime? start, DateTime? end) {
    final normalizedStart = start != null ? _normalizeUtcDate(start) : null;
    final normalizedEnd = end != null ? _normalizeUtcDate(end) : null;
    final filtered = _applyFilters(
      state.records,
      query: state.searchQuery,
      status: state.selectedStatus,
      date: null,
      startDate: normalizedStart,
      endDate: normalizedEnd,
      employeeId: state.selectedEmployeeId,
      sortOrder: state.sortOrder,
    );
    emit(
      state.copyWith(
        selectedDate: () => null,
        startDate: () => normalizedStart,
        endDate: () => normalizedEnd,
        filteredRecords: filtered,
      ),
    );
  }

  /// Clears single-date and date-range filters while keeping search/status filters.
  void clearDateFilters() {
    final fallbackDate = initialDate != null
        ? _normalizeUtcDate(initialDate!)
        : null;
    final filtered = _applyFilters(
      state.records,
      query: state.searchQuery,
      status: state.selectedStatus,
      date: fallbackDate,
      startDate: null,
      endDate: null,
      employeeId: state.selectedEmployeeId,
      sortOrder: state.sortOrder,
    );
    emit(
      state.copyWith(
        selectedDate: () => fallbackDate,
        startDate: () => null,
        endDate: () => null,
        filteredRecords: filtered,
      ),
    );
  }

  /// Sets employee filter.
  void setSelectedEmployeeId(String? employeeId) {
    final filtered = _applyFilters(
      state.records,
      query: state.searchQuery,
      status: state.selectedStatus,
      date: state.selectedDate,
      startDate: state.startDate,
      endDate: state.endDate,
      employeeId: employeeId,
      sortOrder: state.sortOrder,
    );
    emit(
      state.copyWith(
        selectedEmployeeId: () => employeeId,
        filteredRecords: filtered,
      ),
    );
  }

  /// Switches between list and calendar views.
  void setViewMode(AttendanceViewMode mode) {
    emit(state.copyWith(viewMode: mode));
  }

  /// Updates the chronological sort order of filtered attendance records.
  void setSortOrder(AttendanceSortOrder sortOrder) {
    final filtered = _applyFilters(
      state.records,
      query: state.searchQuery,
      status: state.selectedStatus,
      date: state.selectedDate,
      startDate: state.startDate,
      endDate: state.endDate,
      employeeId: state.selectedEmployeeId,
      sortOrder: sortOrder,
    );
    emit(state.copyWith(sortOrder: sortOrder, filteredRecords: filtered));
  }

  /// Toggles between newest-first and oldest-first sort order.
  void toggleSortOrder() {
    final next = state.sortOrder == AttendanceSortOrder.newestFirst
        ? AttendanceSortOrder.oldestFirst
        : AttendanceSortOrder.newestFirst;
    setSortOrder(next);
  }

  /// Clears active search and filter constraints.
  void resetFilters() {
    final filtered = _applyFilters(
      state.records,
      query: '',
      status: null,
      date: initialDate,
      startDate: null,
      endDate: null,
      employeeId: initialEmployeeId,
      sortOrder: state.sortOrder,
    );
    emit(
      state.copyWith(
        searchQuery: '',
        selectedStatus: () => null,
        selectedDate: () => initialDate,
        startDate: () => null,
        endDate: () => null,
        selectedEmployeeId: () => initialEmployeeId,
        filteredRecords: filtered,
      ),
    );
  }

  /// Refreshes attendance from repository while preserving current filters.
  Future<void> refresh() async {
    await loadAttendance();
  }

  DateTime _normalizeUtcDate(DateTime date) =>
      DateTime.utc(date.year, date.month, date.day);

  List<AttendanceRecord> _applyFilters(
    List<AttendanceRecord> all, {
    required String query,
    required String? status,
    required DateTime? date,
    required DateTime? startDate,
    required DateTime? endDate,
    required String? employeeId,
    required AttendanceSortOrder sortOrder,
  }) {
    final filtered = all.where((r) {
      if (employeeId != null && employeeId.trim().isNotEmpty) {
        if (r.employeeId != employeeId.trim()) return false;
      }

      if (status != null && status.trim().isNotEmpty) {
        if (r.attendanceStatus.trim().toLowerCase() !=
            status.trim().toLowerCase()) {
          return false;
        }
      }

      if (date != null) {
        if (!r.isSameDay(date)) return false;
      } else {
        if (startDate != null && r.date.isBefore(startDate)) {
          return false;
        }
        if (endDate != null && r.date.isAfter(endDate)) {
          return false;
        }
      }

      if (query.trim().isNotEmpty) {
        final q = query.trim().toLowerCase();
        final matchesEmployee = r.employeeId.toLowerCase().contains(q);
        final matchesStatus = r.attendanceStatus.toLowerCase().contains(q);
        final matchesRemarks = r.remarks?.toLowerCase().contains(q) ?? false;
        final matchesDate = r.formattedDate.contains(q);

        if (!matchesEmployee &&
            !matchesStatus &&
            !matchesRemarks &&
            !matchesDate) {
          return false;
        }
      }

      return true;
    }).toList();

    filtered.sort((a, b) {
      final dateCmp = sortOrder == AttendanceSortOrder.newestFirst
          ? b.date.compareTo(a.date)
          : a.date.compareTo(b.date);
      if (dateCmp != 0) return dateCmp;
      return a.employeeId.compareTo(b.employeeId);
    });

    return filtered;
  }
}
