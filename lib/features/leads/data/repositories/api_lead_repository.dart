import 'package:dio/dio.dart';

import '../../domain/entities/lead.dart';
import '../../domain/entities/lead_assignee.dart';
import '../../domain/entities/lead_assignment_request.dart';
import '../../domain/entities/lead_draft.dart';
import '../../domain/entities/lead_export.dart';
import '../../domain/entities/lead_import.dart';
import '../../domain/entities/lead_page.dart';
import '../../domain/entities/lead_query.dart';
import '../../domain/entities/lead_source.dart';
import '../../domain/entities/lead_status.dart';
import '../../domain/entities/lead_summary.dart';
import '../../domain/repositories/lead_repository.dart';

/// Live REST API implementation of [LeadRepository] backed by NestJS + Neon PostgreSQL.
class ApiLeadRepository implements LeadRepository {
  final Dio dio;

  ApiLeadRepository({required this.dio});

  LeadSource _parseSource(String? raw) {
    for (final s in LeadSource.values) {
      if (s.name.toLowerCase() == (raw ?? '').toLowerCase()) return s;
    }
    return LeadSource.manual;
  }

  Lead _mapLead(Map<String, dynamic> json) {
    final rawStatus = json['status'] as String?;
    final rawMeta = json['metadata'];
    Map<String, String>? meta;
    if (rawMeta is Map) {
      meta = rawMeta.map((k, v) => MapEntry(k.toString(), v.toString()));
    }

    return Lead(
      id: (json['id'] ?? '').toString(),
      name: json['name'] as String?,
      businessName: json['businessName'] as String?,
      phone: json['phone'] as String?,
      email: json['email'] as String?,
      city: json['city'] as String?,
      state: json['state'] as String?,
      status: rawStatus != null ? LeadStatus.fromString(rawStatus) : null,
      source: _parseSource(json['source'] as String?),
      assignedUserId: json['assignedUserId'] as String?,
      assignedUserName: json['assignedUserName'] as String?,
      createdAt: DateTime.tryParse((json['createdAt'] ?? '').toString()),
      updatedAt: DateTime.tryParse((json['updatedAt'] ?? '').toString()),
      metadata: meta,
    );
  }

  @override
  Future<LeadPage> getLeads([LeadQuery query = const LeadQuery()]) async {
    final res = await dio.get<Map<String, dynamic>>(
      '/leads',
      queryParameters: {
        'page': query.page,
        'limit': query.pageSize,
        if (query.status != null) 'status': query.status!.value,
        if (query.source != null) 'source': query.source!.name,
        if (query.assignedUserId != null)
          'assignedUserId': query.assignedUserId,
        if (query.isAssigned == false) 'unassignedOnly': 'true',
        if (query.searchText != null && query.searchText!.trim().isNotEmpty)
          'search': query.searchText!.trim(),
      },
    );
    final data = res.data ?? const {};
    final items = (data['items'] as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(_mapLead)
        .toList(growable: false);
    final total = (data['total'] as num?)?.toInt() ?? items.length;
    final page = (data['page'] as num?)?.toInt() ?? query.page;
    final limit = (data['limit'] as num?)?.toInt() ?? query.pageSize;

    return LeadPage(
      items: items,
      currentPage: page,
      pageSize: limit,
      totalItems: total,
      hasNext: page * limit < total,
    );
  }

  @override
  Future<LeadSummary> getLeadSummary() async {
    final res = await dio.get<Map<String, dynamic>>('/leads/summary');
    final data = res.data ?? const {};
    return LeadSummary(
      totalLeads: (data['totalLeads'] as num?)?.toInt() ?? 0,
      assignedLeads: (data['assignedLeads'] as num?)?.toInt() ?? 0,
      unassignedLeads: (data['unassignedLeads'] as num?)?.toInt() ?? 0,
      manualLeads: 0,
      excelLeads: 0,
      csvLeads: 0,
    );
  }

  @override
  Future<Lead?> getLeadById(String leadId) async {
    try {
      final res = await dio.get<Map<String, dynamic>>('/leads/$leadId');
      return res.data == null ? null : _mapLead(res.data!);
    } on DioException catch (e) {
      if (e.response?.statusCode == 404) return null;
      rethrow;
    }
  }

  @override
  Future<Lead> createLead(CreateLeadInput input) async {
    final d = input.draft;
    final res = await dio.post<Map<String, dynamic>>(
      '/leads',
      data: {
        'name': d.name,
        'businessName': d.businessName,
        'phone': d.phone,
        'email': d.email,
        'city': d.city,
        'state': d.state,
        'source': d.source?.name ?? 'manual',
        'status': d.status?.value ?? 'New',
        if (d.metadata != null) 'metadata': d.metadata,
      },
    );
    return _mapLead(res.data!);
  }

  @override
  Future<Lead> updateLead(UpdateLeadInput input) async {
    final d = input.draft;
    final res = await dio.patch<Map<String, dynamic>>(
      '/leads/${input.leadId}',
      data: {
        if (d.name != null) 'name': d.name,
        if (d.businessName != null) 'businessName': d.businessName,
        if (d.phone != null) 'phone': d.phone,
        if (d.email != null) 'email': d.email,
        if (d.city != null) 'city': d.city,
        if (d.state != null) 'state': d.state,
        if (d.source != null) 'source': d.source!.name,
        if (d.status != null) 'status': d.status!.value,
        if (d.metadata != null) 'metadata': d.metadata,
      },
    );
    return _mapLead(res.data!);
  }

  @override
  Future<void> assignLead({
    required String leadId,
    required String assigneeId,
  }) async {
    await dio.patch<void>(
      '/leads/$leadId/assign',
      data: {'assigneeId': assigneeId},
    );
  }

  @override
  Future<void> assignLeads(LeadAssignmentRequest request) async {
    await dio.post<void>(
      '/leads/assign-bulk',
      data: {'leadIds': request.leadIds, 'assigneeId': request.assigneeId},
    );
  }

  @override
  Future<void> reassignLead(LeadReassignmentRequest request) async {
    await assignLead(
      leadId: request.leadId,
      assigneeId: request.newAssigneeId,
    );
  }

  @override
  Future<List<LeadAssignee>> getAssignableUsers() async {
    final res = await dio.get<List<dynamic>>('/leads/assignees');
    return (res.data ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(
          (e) => LeadAssignee(
            id: (e['id'] ?? '').toString(),
            displayName: (e['fullName'] ?? '').toString(),
          ),
        )
        .toList(growable: false);
  }

  @override
  Future<LeadImportResult> importLeads(LeadImportRequest request) async {
    int imported = 0;
    int failed = 0;
    for (final draft in request.drafts) {
      try {
        await createLead(CreateLeadInput(draft: draft));
        imported++;
      } catch (_) {
        failed++;
      }
    }
    return LeadImportResult(
      totalRows: request.drafts.length,
      importedRows: imported,
      skippedRows: 0,
      failedRows: failed,
      duplicateRows: 0,
    );
  }

  @override
  Future<LeadExportResult> exportLeads(LeadExportRequest request) {
    throw UnimplementedError(
      'Server-side lead export is scheduled for the next release.',
    );
  }

  /// Permanently deletes a lead (and cascades comments/call activities/follow-ups).
  Future<void> deleteLead(String leadId) async {
    await dio.delete<void>('/leads/$leadId');
  }
}
