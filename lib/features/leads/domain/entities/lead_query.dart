import 'package:flutter/foundation.dart';

import 'lead_sort.dart';
import 'lead_source.dart';
import 'lead_status.dart';

class LeadQuery {
  final String? searchText;
  final LeadStatus? status;
  final LeadSource? source;
  final Set<LeadSource>? sources;
  final String? category;
  final String? priority;
  final String? state;
  final String? assignedUserId;
  final bool? isAssigned;
  final LeadSort? sort;
  final int page;
  final int pageSize;

  const LeadQuery({
    this.searchText,
    this.status,
    this.source,
    this.sources,
    this.category,
    this.priority,
    this.state,
    this.assignedUserId,
    this.isAssigned,
    this.sort,
    this.page = 1,
    this.pageSize = 20,
  });

  static const LeadQuery empty = LeadQuery();

  bool get isEmpty =>
      (searchText == null || searchText!.trim().isEmpty) &&
      status == null &&
      source == null &&
      (sources == null || sources!.isEmpty) &&
      (category == null || category!.trim().isEmpty) &&
      (priority == null || priority!.trim().isEmpty) &&
      (state == null || state!.trim().isEmpty) &&
      assignedUserId == null &&
      isAssigned == null &&
      sort == null &&
      page == 1;

  LeadQuery copyWith({
    String? searchText,
    LeadStatus? status,
    LeadSource? source,
    Set<LeadSource>? sources,
    String? category,
    String? priority,
    String? state,
    String? assignedUserId,
    bool? isAssigned,
    LeadSort? sort,
    int? page,
    int? pageSize,
    bool clearSearch = false,
    bool clearStatus = false,
    bool clearSource = false,
    bool clearSources = false,
    bool clearCategory = false,
    bool clearPriority = false,
    bool clearState = false,
    bool clearAssignedUser = false,
    bool clearIsAssigned = false,
    bool clearSort = false,
  }) {
    return LeadQuery(
      searchText: clearSearch ? null : (searchText ?? this.searchText),
      status: clearStatus ? null : (status ?? this.status),
      source: clearSource ? null : (source ?? this.source),
      sources: clearSources ? null : (sources ?? this.sources),
      category: clearCategory ? null : (category ?? this.category),
      priority: clearPriority ? null : (priority ?? this.priority),
      state: clearState ? null : (state ?? this.state),
      assignedUserId: clearAssignedUser
          ? null
          : (assignedUserId ?? this.assignedUserId),
      isAssigned: clearIsAssigned ? null : (isAssigned ?? this.isAssigned),
      sort: clearSort ? null : (sort ?? this.sort),
      page: page ?? this.page,
      pageSize: pageSize ?? this.pageSize,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is LeadQuery &&
          runtimeType == other.runtimeType &&
          searchText == other.searchText &&
          status == other.status &&
          source == other.source &&
          setEquals(sources, other.sources) &&
          category == other.category &&
          priority == other.priority &&
          state == other.state &&
          assignedUserId == other.assignedUserId &&
          isAssigned == other.isAssigned &&
          sort == other.sort &&
          page == other.page &&
          pageSize == other.pageSize;

  @override
  int get hashCode => Object.hash(
    searchText,
    status,
    source,
    sources == null ? null : Object.hashAllUnordered(sources!),
    category,
    priority,
    state,
    assignedUserId,
    isAssigned,
    sort,
    page,
    pageSize,
  );

  @override
  String toString() =>
      'LeadQuery(search: $searchText, status: $status, source: $source, sources: $sources, category: $category, priority: $priority, state: $state, assignedUserId: $assignedUserId, isAssigned: $isAssigned, sort: $sort, page: $page)';
}
