import 'package:dio/dio.dart';

import '../../domain/entities/call_outcome.dart';
import '../../domain/entities/follow_up_event.dart';
import '../../domain/entities/follow_up_status.dart';
import '../../domain/entities/lead_call_activity.dart';
import '../../domain/entities/lead_follow_up.dart';
import '../../domain/repositories/lead_call_activity_repository.dart';
import '../../domain/repositories/lead_follow_up_repository.dart';

CallOutcome _parseOutcome(String? raw) {
  for (final o in CallOutcome.values) {
    if (o.name.toLowerCase() == (raw ?? '').toLowerCase()) return o;
  }
  return CallOutcome.followUp;
}

FollowUpStatus _parseFollowUpStatus(String? raw) {
  for (final s in FollowUpStatus.values) {
    if (s.name.toLowerCase() == (raw ?? '').toLowerCase()) return s;
  }
  return FollowUpStatus.pending;
}

FollowUpEventType _parseEventType(String? raw) {
  for (final t in FollowUpEventType.values) {
    if (t.name.toLowerCase() == (raw ?? '').toLowerCase()) return t;
  }
  return FollowUpEventType.created;
}

LeadCallActivity _mapActivity(Map<String, dynamic> j) => LeadCallActivity(
  id: (j['id'] ?? '').toString(),
  leadId: (j['leadId'] ?? '').toString(),
  performedByUserId: (j['performedByUserId'] ?? '').toString(),
  outcome: _parseOutcome(j['outcome'] as String?),
  rescheduleAt: j['rescheduleAt'] != null
      ? DateTime.tryParse(j['rescheduleAt'].toString())
      : null,
  createdAt:
      DateTime.tryParse((j['createdAt'] ?? '').toString()) ?? DateTime.now(),
);

LeadFollowUp _mapFollowUp(Map<String, dynamic> j) => LeadFollowUp(
  id: (j['id'] ?? '').toString(),
  leadId: (j['leadId'] ?? '').toString(),
  sourceCallActivityId: (j['sourceCallActivityId'] ?? '').toString(),
  scheduledAt:
      DateTime.tryParse((j['scheduledAt'] ?? '').toString()) ?? DateTime.now(),
  status: _parseFollowUpStatus(j['status'] as String?),
  createdAt:
      DateTime.tryParse((j['createdAt'] ?? '').toString()) ?? DateTime.now(),
  updatedAt:
      DateTime.tryParse((j['updatedAt'] ?? '').toString()) ?? DateTime.now(),
  completedAt: j['completedAt'] != null
      ? DateTime.tryParse(j['completedAt'].toString())
      : null,
  cancelledAt: j['cancelledAt'] != null
      ? DateTime.tryParse(j['cancelledAt'].toString())
      : null,
);

/// Live REST API implementation of [LeadCallActivityRepository].
class ApiLeadCallActivityRepository implements LeadCallActivityRepository {
  final Dio dio;

  ApiLeadCallActivityRepository({required this.dio});

  @override
  Future<List<LeadCallActivity>> getActivitiesForLead(String leadId) async {
    final res = await dio.get<List<dynamic>>(
      '/calling/activities',
      queryParameters: {'leadId': leadId},
    );
    return (res.data ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(_mapActivity)
        .toList(growable: false);
  }

  @override
  Future<List<LeadCallActivity>> getScheduledActivitiesForLeadIds(
    Set<String> leadIds,
  ) async {
    if (leadIds.isEmpty) return const [];
    final res = await dio.get<List<dynamic>>(
      '/calling/activities/scheduled',
      queryParameters: {'leadIds': leadIds.join(',')},
    );
    return (res.data ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(_mapActivity)
        .toList(growable: false);
  }

  @override
  Future<LeadCallActivity> recordActivity({
    required String leadId,
    required String performedByUserId,
    required CallOutcome outcome,
    DateTime? rescheduleAt,
  }) async {
    final res = await dio.post<Map<String, dynamic>>(
      '/calling/activities',
      data: {
        'leadId': leadId,
        'outcome': outcome.name,
        if (rescheduleAt != null)
          'rescheduleAt': rescheduleAt.toUtc().toIso8601String(),
      },
    );
    return _mapActivity(res.data!);
  }
}

/// Live REST API implementation of [LeadFollowUpRepository].
class ApiLeadFollowUpRepository implements LeadFollowUpRepository {
  final Dio dio;

  ApiLeadFollowUpRepository({required this.dio});

  @override
  Future<LeadFollowUp> createFollowUp({
    required String leadId,
    required String sourceCallActivityId,
    required DateTime scheduledAt,
    required String performedByUserId,
  }) async {
    final res = await dio.post<Map<String, dynamic>>(
      '/calling/follow-ups',
      data: {
        'leadId': leadId,
        'sourceCallActivityId': sourceCallActivityId,
        'scheduledAt': scheduledAt.toUtc().toIso8601String(),
      },
    );
    return _mapFollowUp(res.data!);
  }

  @override
  Future<List<LeadFollowUp>> getFollowUpsForLeadIds(
    Set<String> leadIds,
  ) async {
    if (leadIds.isEmpty) return const [];
    final res = await dio.get<List<dynamic>>(
      '/calling/follow-ups',
      queryParameters: {'leadIds': leadIds.join(',')},
    );
    return (res.data ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(_mapFollowUp)
        .toList(growable: false);
  }

  @override
  Future<LeadFollowUp?> getFollowUpById(String id) async {
    try {
      final res = await dio.get<Map<String, dynamic>>('/calling/follow-ups/$id');
      return res.data == null ? null : _mapFollowUp(res.data!);
    } on DioException catch (e) {
      if (e.response?.statusCode == 404) return null;
      rethrow;
    }
  }

  @override
  Future<LeadFollowUp> completeFollowUp({
    required String followUpId,
    required String performedByUserId,
  }) async {
    final res = await dio.patch<Map<String, dynamic>>(
      '/calling/follow-ups/$followUpId/complete',
    );
    return _mapFollowUp(res.data!);
  }

  @override
  Future<LeadFollowUp> cancelFollowUp({
    required String followUpId,
    required String performedByUserId,
  }) async {
    final res = await dio.patch<Map<String, dynamic>>(
      '/calling/follow-ups/$followUpId/cancel',
    );
    return _mapFollowUp(res.data!);
  }

  @override
  Future<LeadFollowUp> rescheduleFollowUp({
    required String followUpId,
    required DateTime scheduledAt,
    required String performedByUserId,
  }) async {
    final res = await dio.patch<Map<String, dynamic>>(
      '/calling/follow-ups/$followUpId/reschedule',
      data: {'scheduledAt': scheduledAt.toUtc().toIso8601String()},
    );
    return _mapFollowUp(res.data!);
  }

  @override
  Future<List<FollowUpEvent>> getEventsForFollowUp(String followUpId) async {
    final res = await dio.get<List<dynamic>>(
      '/calling/follow-ups/$followUpId/events',
    );
    return (res.data ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(
          (j) => FollowUpEvent(
            id: (j['id'] ?? '').toString(),
            followUpId: (j['followUpId'] ?? '').toString(),
            type: _parseEventType(j['type'] as String?),
            performedByUserId: (j['performedByUserId'] ?? '').toString(),
            createdAt:
                DateTime.tryParse((j['createdAt'] ?? '').toString()) ??
                DateTime.now(),
            previousScheduledAt: j['previousScheduledAt'] != null
                ? DateTime.tryParse(j['previousScheduledAt'].toString())
                : null,
            newScheduledAt: j['newScheduledAt'] != null
                ? DateTime.tryParse(j['newScheduledAt'].toString())
                : null,
          ),
        )
        .toList(growable: false);
  }
}
