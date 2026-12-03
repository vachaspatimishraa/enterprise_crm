import '../../domain/entities/attendance_record.dart';

enum AttendanceListStatus { initial, loading, loaded, failure }

enum AttendanceViewMode { list, calendar }

enum AttendanceSortOrder { newestFirst, oldestFirst }

/// Immutable state for the Attendance Management workflow.
class AttendanceListState {
  final AttendanceListStatus status;
  final List<AttendanceRecord> records;
  final List<AttendanceRecord> filteredRecords;
  final String searchQuery;
  final String? selectedStatus;
  final DateTime? selectedDate;
  final DateTime? startDate;
  final DateTime? endDate;
  final String? selectedEmployeeId;
  final AttendanceViewMode viewMode;
  final AttendanceSortOrder sortOrder;
  final String? errorMessage;

  const AttendanceListState({
    this.status = AttendanceListStatus.initial,
    this.records = const [],
    this.filteredRecords = const [],
    this.searchQuery = '',
    this.selectedStatus,
    this.selectedDate,
    this.startDate,
    this.endDate,
    this.selectedEmployeeId,
    this.viewMode = AttendanceViewMode.list,
    this.sortOrder = AttendanceSortOrder.newestFirst,
    this.errorMessage,
  });

  bool get isInitial => status == AttendanceListStatus.initial;
  bool get isLoading => status == AttendanceListStatus.loading;
  bool get isLoaded => status == AttendanceListStatus.loaded;
  bool get isFailure => status == AttendanceListStatus.failure;
  bool get isEmpty => isLoaded && filteredRecords.isEmpty;

  bool get hasDateRange => startDate != null || endDate != null;

  bool get hasActiveFilters =>
      searchQuery.trim().isNotEmpty ||
      selectedStatus != null ||
      selectedDate != null ||
      hasDateRange ||
      selectedEmployeeId != null;

  /// Returns all records matching a specific calendar [day] (year, month, day).
  List<AttendanceRecord> recordsForDay(DateTime day) {
    return records.where((r) => r.isSameDay(day)).toList();
  }

  /// Returns true if there is at least one attendance record for [day].
  bool hasRecordsOnDay(DateTime day) {
    return records.any((r) => r.isSameDay(day));
  }

  AttendanceListState copyWith({
    AttendanceListStatus? status,
    List<AttendanceRecord>? records,
    List<AttendanceRecord>? filteredRecords,
    String? searchQuery,
    String? Function()? selectedStatus,
    DateTime? Function()? selectedDate,
    DateTime? Function()? startDate,
    DateTime? Function()? endDate,
    String? Function()? selectedEmployeeId,
    AttendanceViewMode? viewMode,
    AttendanceSortOrder? sortOrder,
    String? Function()? errorMessage,
  }) {
    return AttendanceListState(
      status: status ?? this.status,
      records: records ?? this.records,
      filteredRecords: filteredRecords ?? this.filteredRecords,
      searchQuery: searchQuery ?? this.searchQuery,
      selectedStatus: selectedStatus != null
          ? selectedStatus()
          : this.selectedStatus,
      selectedDate: selectedDate != null ? selectedDate() : this.selectedDate,
      startDate: startDate != null ? startDate() : this.startDate,
      endDate: endDate != null ? endDate() : this.endDate,
      selectedEmployeeId: selectedEmployeeId != null
          ? selectedEmployeeId()
          : this.selectedEmployeeId,
      viewMode: viewMode ?? this.viewMode,
      sortOrder: sortOrder ?? this.sortOrder,
      errorMessage: errorMessage != null ? errorMessage() : this.errorMessage,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is AttendanceListState &&
        other.status == status &&
        other.searchQuery == searchQuery &&
        other.selectedStatus == selectedStatus &&
        other.selectedDate == selectedDate &&
        other.startDate == startDate &&
        other.endDate == endDate &&
        other.selectedEmployeeId == selectedEmployeeId &&
        other.viewMode == viewMode &&
        other.sortOrder == sortOrder &&
        other.errorMessage == errorMessage;
  }

  @override
  int get hashCode => Object.hash(
    status,
    searchQuery,
    selectedStatus,
    selectedDate,
    startDate,
    endDate,
    selectedEmployeeId,
    viewMode,
    sortOrder,
    errorMessage,
  );
}
