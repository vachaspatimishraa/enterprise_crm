/// Status values for tasks across the TVE Enterprise CRM suite.
enum TaskStatus {
  pending('Pending'),
  inProgress('In Progress'),
  completed('Completed'),
  overdue('Overdue');

  final String label;
  const TaskStatus(this.label);
}

/// Priority values matching the TVE Task Manager reference.
enum TaskPriority {
  low('Low'),
  medium('Medium'),
  high('High'),
  urgent('Urgent');

  final String label;
  const TaskPriority(this.label);
}

/// Represents an enterprise employee eligible to be assigned a task.
class TaskAssignee {
  final String id;
  final String name;
  final String email;
  final String phone;
  final String department;
  final String role;

  const TaskAssignee({
    required this.id,
    required this.name,
    required this.email,
    required this.phone,
    required this.department,
    required this.role,
  });

  String get displayLabel => '$name ($department)';
}

/// Timestamped comment / update entry on a task.
class TaskComment {
  final String id;
  final String authorName;
  final String message;
  final DateTime createdAt;

  const TaskComment({
    required this.id,
    required this.authorName,
    required this.message,
    required this.createdAt,
  });
}

/// Domain entity representing an enterprise task linked to any CRM module.
class CrmTask {
  final String id;
  final String title;
  final String description;
  final String category;
  final String linkedModule;
  final String? linkedEntityRef;
  final String assignedToUserId;
  final String assignedToName;
  final String assignedToDepartment;
  final String createdByName;
  final TaskStatus status;
  final TaskPriority priority;
  final DateTime dueDate;
  final DateTime createdAt;
  final String? completionNote;
  final List<TaskComment> comments;

  const CrmTask({
    required this.id,
    required this.title,
    required this.description,
    required this.category,
    required this.linkedModule,
    this.linkedEntityRef,
    required this.assignedToUserId,
    required this.assignedToName,
    this.assignedToDepartment = 'General',
    required this.createdByName,
    required this.status,
    required this.priority,
    required this.dueDate,
    required this.createdAt,
    this.completionNote,
    this.comments = const [],
  });

  bool get isOverdue =>
      status != TaskStatus.completed && dueDate.isBefore(DateTime.now());

  CrmTask copyWith({
    String? title,
    String? description,
    String? category,
    String? linkedModule,
    String? linkedEntityRef,
    String? assignedToUserId,
    String? assignedToName,
    String? assignedToDepartment,
    TaskStatus? status,
    TaskPriority? priority,
    DateTime? dueDate,
    String? completionNote,
    List<TaskComment>? comments,
  }) {
    return CrmTask(
      id: id,
      title: title ?? this.title,
      description: description ?? this.description,
      category: category ?? this.category,
      linkedModule: linkedModule ?? this.linkedModule,
      linkedEntityRef: linkedEntityRef ?? this.linkedEntityRef,
      assignedToUserId: assignedToUserId ?? this.assignedToUserId,
      assignedToName: assignedToName ?? this.assignedToName,
      assignedToDepartment: assignedToDepartment ?? this.assignedToDepartment,
      createdByName: createdByName,
      status: status ?? this.status,
      priority: priority ?? this.priority,
      dueDate: dueDate ?? this.dueDate,
      createdAt: createdAt,
      completionNote: completionNote ?? this.completionNote,
      comments: comments ?? this.comments,
    );
  }
}
