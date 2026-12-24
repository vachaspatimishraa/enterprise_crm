import 'package:dio/dio.dart';

import '../../../../core/services/employee_directory_service.dart';
import '../../domain/entities/crm_task.dart';

/// Live REST API client for Task Management (`/api/v1/tasks` & `/api/v1/auth/employees`).
///
/// Activated automatically when `AppConfig.dataSourceMode == DataSourceMode.api`
/// inside `createProductionApiDependencies(...)`.
class TaskApiRepository {
  static TaskApiRepository? active;

  final Dio dio;

  TaskApiRepository({required this.dio});

  TaskStatus _parseStatus(String? raw) => switch ((raw ?? '').toUpperCase()) {
    'IN_PROGRESS' => TaskStatus.inProgress,
    'COMPLETED' => TaskStatus.completed,
    'OVERDUE' => TaskStatus.overdue,
    _ => TaskStatus.pending,
  };

  String _encodeStatus(TaskStatus status) => switch (status) {
    TaskStatus.inProgress => 'IN_PROGRESS',
    TaskStatus.completed => 'COMPLETED',
    TaskStatus.overdue => 'OVERDUE',
    TaskStatus.pending => 'PENDING',
  };

  TaskPriority _parsePriority(String? raw) =>
      switch ((raw ?? '').toUpperCase()) {
        'LOW' => TaskPriority.low,
        'HIGH' => TaskPriority.high,
        'URGENT' => TaskPriority.urgent,
        _ => TaskPriority.medium,
      };

  String _encodePriority(TaskPriority priority) => switch (priority) {
    TaskPriority.low => 'LOW',
    TaskPriority.high => 'HIGH',
    TaskPriority.urgent => 'URGENT',
    TaskPriority.medium => 'MEDIUM',
  };

  CrmTask _mapTask(Map<String, dynamic> j) {
    final assigned = j['assignedTo'] as Map<String, dynamic>? ?? const {};
    final created = j['createdBy'] as Map<String, dynamic>? ?? const {};
    final rawComments = j['comments'] as List<dynamic>? ?? const [];

    return CrmTask(
      id: (j['id'] ?? '').toString(),
      title: (j['title'] ?? '').toString(),
      description: (j['description'] ?? '').toString(),
      category: (j['category'] ?? 'General').toString(),
      linkedModule: (j['linkedModule'] ?? 'Leads').toString(),
      linkedEntityRef: j['linkedEntityRef'] as String?,
      assignedToUserId: (j['assignedToId'] ?? assigned['id'] ?? '').toString(),
      assignedToName: (assigned['fullName'] ?? '').toString(),
      assignedToDepartment: (assigned['department'] ?? 'General').toString(),
      createdByName: (created['fullName'] ?? '').toString(),
      status: _parseStatus(j['status'] as String?),
      priority: _parsePriority(j['priority'] as String?),
      dueDate:
          DateTime.tryParse((j['dueDate'] ?? '').toString()) ?? DateTime.now(),
      createdAt:
          DateTime.tryParse((j['createdAt'] ?? '').toString()) ?? DateTime.now(),
      completionNote: j['completionNote'] as String?,
      comments: rawComments
          .whereType<Map<String, dynamic>>()
          .map(
            (c) => TaskComment(
              id: (c['id'] ?? '').toString(),
              authorName:
                  ((c['author'] as Map<String, dynamic>?)?['fullName'] ?? '')
                      .toString(),
              message: (c['message'] ?? '').toString(),
              createdAt:
                  DateTime.tryParse((c['createdAt'] ?? '').toString()) ??
                  DateTime.now(),
            ),
          )
          .toList(growable: false),
    );
  }

  Future<List<TaskAssignee>> syncEmployees() async {
    final res = await dio.get<List<dynamic>>('/auth/employees');
    final raw = (res.data ?? const []).whereType<Map<String, dynamic>>().toList();
    EmployeeDirectoryService.instance.replaceAll(
      raw
          .map(
            (e) => UnifiedEmployeeRecord(
              id: (e['id'] ?? '').toString(),
              fullName: (e['fullName'] ?? '').toString(),
              email: (e['email'] ?? '').toString(),
              phone: (e['phone'] ?? '').toString(),
              department: (e['department'] ?? 'General').toString(),
              role: (e['role'] ?? 'EMPLOYEE').toString(),
              isActive: e['isActive'] != false,
              mustChangePassword: false,
              createdAt: DateTime.now(),
            ),
          )
          .toList(growable: false),
    );
    return raw
        .map(
          (e) => TaskAssignee(
            id: (e['id'] ?? '').toString(),
            name: (e['fullName'] ?? '').toString(),
            email: (e['email'] ?? '').toString(),
            phone: (e['phone'] ?? '').toString(),
            department: (e['department'] ?? 'General').toString(),
            role: (e['role'] ?? 'EMPLOYEE').toString(),
          ),
        )
        .toList(growable: false);
  }

  Future<List<CrmTask>> fetchTasks() async {
    final res = await dio.get<List<dynamic>>('/tasks');
    return (res.data ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(_mapTask)
        .toList(growable: false);
  }

  Future<CrmTask> fetchTaskById(String taskId) async {
    final res = await dio.get<Map<String, dynamic>>('/tasks/$taskId');
    return _mapTask(res.data!);
  }

  Future<CrmTask> createTask({
    required String title,
    required String description,
    required String category,
    required String linkedModule,
    String? linkedEntityRef,
    required String assignedToId,
    required TaskPriority priority,
    required DateTime dueDate,
  }) async {
    final res = await dio.post<Map<String, dynamic>>(
      '/tasks',
      data: {
        'title': title,
        'description': description,
        'category': category,
        'linkedModule': linkedModule,
        'linkedEntityRef': ?linkedEntityRef,
        'assignedToId': assignedToId,
        'priority': _encodePriority(priority),
        'dueDate': dueDate.toUtc().toIso8601String(),
      },
    );
    return _mapTask(res.data!);
  }

  Future<void> updateStatus(
    String taskId,
    TaskStatus status, {
    String? completionNote,
  }) async {
    await dio.patch<void>(
      '/tasks/$taskId/status',
      data: {
        'status': _encodeStatus(status),
        'completionNote': ?completionNote,
      },
    );
  }

  Future<void> reassignTask(String taskId, String assignedToId) async {
    await dio.patch<void>(
      '/tasks/$taskId/assign',
      data: {'assignedToId': assignedToId},
    );
  }

  Future<void> addComment(String taskId, String message) async {
    await dio.post<void>(
      '/tasks/$taskId/comments',
      data: {'message': message},
    );
  }

  Future<void> deleteTask(String taskId) async {
    await dio.delete<void>('/tasks/$taskId');
  }
}
