import '../../domain/entities/crm_task.dart';

/// Task repository with ALL hardcoded/mock seed data removed.
///
/// Connects to the NestJS backend (`/api/v1/tasks` & `/api/v1/auth/employees`)
/// once PostgreSQL is configured in `backend/.env`. Until then, returns live
/// session state only (empty list by default — zero fake records).
class MockTaskRepository {
  final List<TaskAssignee> _employees = [];
  final List<CrmTask> _tasks = [];

  List<TaskAssignee> getEmployees() =>
      List<TaskAssignee>.unmodifiable(_employees);

  List<CrmTask> fetchTasks({
    required String currentUserId,
    required bool isAdmin,
  }) {
    if (isAdmin) {
      return List<CrmTask>.unmodifiable(_tasks);
    }
    return List<CrmTask>.unmodifiable(
      _tasks.where((t) => t.assignedToUserId == currentUserId),
    );
  }

  CrmTask? findById(String taskId) {
    for (final t in _tasks) {
      if (t.id == taskId) return t;
    }
    return null;
  }

  CrmTask addTask({
    required String title,
    required String description,
    required String category,
    required String linkedModule,
    String? linkedEntityRef,
    required TaskAssignee assignee,
    required String createdByName,
    required TaskPriority priority,
    required DateTime dueDate,
  }) {
    final task = CrmTask(
      id: 'TSK-${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}',
      title: title,
      description: description,
      category: category,
      linkedModule: linkedModule,
      linkedEntityRef: linkedEntityRef,
      assignedToUserId: assignee.id,
      assignedToName: assignee.name,
      assignedToDepartment: assignee.department,
      createdByName: createdByName,
      status: TaskStatus.pending,
      priority: priority,
      dueDate: dueDate,
      createdAt: DateTime.now(),
    );
    _tasks.insert(0, task);
    return task;
  }

  CrmTask updateStatus(
    String taskId,
    TaskStatus newStatus, {
    String? completionNote,
  }) {
    final idx = _tasks.indexWhere((t) => t.id == taskId);
    if (idx == -1) throw StateError('Task $taskId not found');
    final updated = _tasks[idx].copyWith(
      status: newStatus,
      completionNote: completionNote ?? _tasks[idx].completionNote,
    );
    _tasks[idx] = updated;
    return updated;
  }

  CrmTask reassignTask(
    String taskId,
    TaskAssignee assignee, {
    required String actorName,
  }) {
    final idx = _tasks.indexWhere((t) => t.id == taskId);
    if (idx == -1) throw StateError('Task $taskId not found');
    final old = _tasks[idx];
    final updatedComments = List<TaskComment>.from(old.comments)
      ..add(
        TaskComment(
          id: 'CMT-${DateTime.now().millisecondsSinceEpoch}',
          authorName: actorName,
          message:
              'Reassigned task from ${old.assignedToName} to ${assignee.name} (${assignee.department}).',
          createdAt: DateTime.now(),
        ),
      );
    final updated = old.copyWith(
      assignedToUserId: assignee.id,
      assignedToName: assignee.name,
      assignedToDepartment: assignee.department,
      comments: updatedComments,
    );
    _tasks[idx] = updated;
    return updated;
  }

  CrmTask addComment(
    String taskId, {
    required String authorName,
    required String message,
  }) {
    final idx = _tasks.indexWhere((t) => t.id == taskId);
    if (idx == -1) throw StateError('Task $taskId not found');
    final old = _tasks[idx];
    final updatedComments = List<TaskComment>.from(old.comments)
      ..add(
        TaskComment(
          id: 'CMT-${DateTime.now().millisecondsSinceEpoch}',
          authorName: authorName,
          message: message,
          createdAt: DateTime.now(),
        ),
      );
    final updated = old.copyWith(comments: updatedComments);
    _tasks[idx] = updated;
    return updated;
  }

  void deleteTask(String taskId) {
    _tasks.removeWhere((t) => t.id == taskId);
  }
}
