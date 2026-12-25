import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/services/employee_directory_service.dart';
import '../../data/repositories/mock_task_repository.dart';
import '../../data/repositories/task_api_repository.dart';
import '../../domain/entities/crm_task.dart';

class TaskListState {
  final List<CrmTask> tasks;
  final List<TaskAssignee> employees;
  final TaskStatus? statusFilter;
  final String searchQuery;
  final String? moduleFilter;
  final bool isLoading;
  final String? error;

  const TaskListState({
    this.tasks = const [],
    this.employees = const [],
    this.statusFilter,
    this.searchQuery = '',
    this.moduleFilter,
    this.isLoading = false,
    this.error,
  });

  List<CrmTask> get filteredTasks {
    final q = searchQuery.trim().toLowerCase();
    return tasks.where((task) {
      if (statusFilter != null && task.status != statusFilter) return false;
      if (moduleFilter != null && task.linkedModule != moduleFilter) {
        return false;
      }
      if (q.isNotEmpty) {
        final haystack =
            '${task.id} ${task.title} ${task.assignedToName} ${task.assignedToDepartment} ${task.linkedModule} ${task.category}'
                .toLowerCase();
        if (!haystack.contains(q)) return false;
      }
      return true;
    }).toList(growable: false);
  }

  int countByStatus(TaskStatus status) =>
      tasks.where((t) => t.status == status).length;

  TaskListState copyWith({
    List<CrmTask>? tasks,
    List<TaskAssignee>? employees,
    TaskStatus? Function()? statusFilter,
    String? searchQuery,
    String? Function()? moduleFilter,
    bool? isLoading,
    String? Function()? error,
  }) {
    return TaskListState(
      tasks: tasks ?? this.tasks,
      employees: employees ?? this.employees,
      statusFilter: statusFilter != null ? statusFilter() : this.statusFilter,
      searchQuery: searchQuery ?? this.searchQuery,
      moduleFilter: moduleFilter != null ? moduleFilter() : this.moduleFilter,
      isLoading: isLoading ?? this.isLoading,
      error: error != null ? error() : this.error,
    );
  }
}

class TaskListCubit extends Cubit<TaskListState> {
  final MockTaskRepository repository;
  final String currentUserId;
  final bool isAdmin;
  final EmployeeDirectoryService _directory = EmployeeDirectoryService.instance;

  TaskListCubit({
    required this.repository,
    required this.currentUserId,
    required this.isAdmin,
  }) : super(const TaskListState()) {
    _directory.addListener(_onDirectoryChanged);
    load();
  }

  void _onDirectoryChanged() {
    if (!isClosed) {
      emit(state.copyWith(employees: _syncedEmployees()));
    }
  }

  List<TaskAssignee> _syncedEmployees() => _directory.activeEmployees
      .map(
        (e) => TaskAssignee(
          id: e.id,
          name: e.fullName,
          email: e.email,
          phone: e.phone,
          department: e.department,
          role: e.role,
        ),
      )
      .toList(growable: false);

  @override
  Future<void> close() {
    _directory.removeListener(_onDirectoryChanged);
    return super.close();
  }

  Future<void> load() async {
    final api = TaskApiRepository.active;
    if (api == null) {
      emit(
        state.copyWith(
          tasks: repository.fetchTasks(
            currentUserId: currentUserId,
            isAdmin: isAdmin,
          ),
          employees: _syncedEmployees(),
          isLoading: false,
          error: () => null,
        ),
      );
      return;
    }

    emit(state.copyWith(isLoading: true, error: () => null));
    try {
      final results = await Future.wait([
        api.fetchTasks(),
        api.syncEmployees(),
      ]);
      if (isClosed) return;
      emit(
        state.copyWith(
          tasks: results[0] as List<CrmTask>,
          employees: results[1] as List<TaskAssignee>,
          isLoading: false,
          error: () => null,
        ),
      );
    } catch (e) {
      if (isClosed) return;
      emit(
        state.copyWith(
          isLoading: false,
          error: () => 'Unable to load tasks from backend API.',
        ),
      );
    }
  }

  void setSearchQuery(String query) {
    emit(state.copyWith(searchQuery: query));
  }

  void setStatusFilter(TaskStatus? status) {
    emit(state.copyWith(statusFilter: () => status));
  }

  void setModuleFilter(String? module) {
    emit(state.copyWith(moduleFilter: () => module));
  }

  Future<void> createTask({
    required String title,
    required String description,
    required String category,
    required String linkedModule,
    String? linkedEntityRef,
    required TaskAssignee assignee,
    required String createdByName,
    required TaskPriority priority,
    required DateTime dueDate,
  }) async {
    final api = TaskApiRepository.active;
    if (api != null) {
      await api.createTask(
        title: title,
        description: description,
        category: category,
        linkedModule: linkedModule,
        linkedEntityRef: linkedEntityRef,
        assignedToId: assignee.id,
        priority: priority,
        dueDate: dueDate,
      );
      await load();
      return;
    }
    repository.addTask(
      title: title,
      description: description,
      category: category,
      linkedModule: linkedModule,
      linkedEntityRef: linkedEntityRef,
      assignee: assignee,
      createdByName: createdByName,
      priority: priority,
      dueDate: dueDate,
    );
    await load();
  }

  Future<void> updateStatus(
    String taskId,
    TaskStatus newStatus, {
    String? completionNote,
  }) async {
    final previousTasks = state.tasks;
    // Optimistic UI update (#9): reflect status immediately and roll back on error
    final optimisticTasks = previousTasks
        .map(
          (t) => t.id == taskId
              ? t.copyWith(
                  status: newStatus,
                  completionNote: completionNote ?? t.completionNote,
                )
              : t,
        )
        .toList(growable: false);
    emit(state.copyWith(tasks: optimisticTasks, error: () => null));

    final api = TaskApiRepository.active;
    if (api != null) {
      try {
        await api.updateStatus(
          taskId,
          newStatus,
          completionNote: completionNote,
        );
      } catch (_) {
        if (!isClosed) {
          emit(
            state.copyWith(
              tasks: previousTasks,
              error: () => 'Could not update task status. Reverted change.',
            ),
          );
        }
      }
      return;
    }
    repository.updateStatus(taskId, newStatus, completionNote: completionNote);
  }

  Future<void> reassignTask(
    String taskId,
    TaskAssignee assignee, {
    required String actorName,
  }) async {
    final api = TaskApiRepository.active;
    if (api != null) {
      await api.reassignTask(taskId, assignee.id);
      await load();
      return;
    }
    repository.reassignTask(taskId, assignee, actorName: actorName);
    await load();
  }

  Future<void> addComment(
    String taskId, {
    required String authorName,
    required String message,
  }) async {
    final api = TaskApiRepository.active;
    if (api != null) {
      await api.addComment(taskId, message);
      await load();
      return;
    }
    repository.addComment(taskId, authorName: authorName, message: message);
    await load();
  }

  Future<void> deleteTask(String taskId) async {
    final api = TaskApiRepository.active;
    if (api != null) {
      await api.deleteTask(taskId);
      await load();
      return;
    }
    repository.deleteTask(taskId);
    await load();
  }
}
