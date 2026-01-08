// State management classes for the research UI.

/// Status of an individual worker.
enum WorkerStatus { pending, searching, done, failed }

/// State of an individual worker agent.
class WorkerState {
  final int index;
  final String task;
  final WorkerStatus status;
  final String? lastToolName;
  final String? lastQuery;
  final String? error;

  const WorkerState({
    required this.index,
    required this.task,
    this.status = WorkerStatus.pending,
    this.lastToolName,
    this.lastQuery,
    this.error,
  });

  WorkerState copyWith({
    WorkerStatus? status,
    String? lastToolName,
    String? lastQuery,
    String? error,
  }) {
    return WorkerState(
      index: index,
      task: task,
      status: status ?? this.status,
      lastToolName: lastToolName ?? this.lastToolName,
      lastQuery: lastQuery ?? this.lastQuery,
      error: error ?? this.error,
    );
  }

  /// Short display name for the task (truncated).
  String get shortTask {
    if (task.length <= 25) return task;
    return '${task.substring(0, 22)}...';
  }
}

/// Phase of the overall research process.
enum AppPhase {
  initial,
  decomposing,
  researching,
  synthesizing,
  complete,
  error,
}

/// Overall state of the research application.
class ResearchState {
  final AppPhase phase;
  final String? query;
  final List<WorkerState> workers;
  final String? synthesis;
  final String? statusMessage;
  final String? errorMessage;

  const ResearchState({
    this.phase = AppPhase.initial,
    this.query,
    this.workers = const [],
    this.synthesis,
    this.statusMessage,
    this.errorMessage,
  });

  ResearchState copyWith({
    AppPhase? phase,
    String? query,
    List<WorkerState>? workers,
    String? synthesis,
    String? statusMessage,
    String? errorMessage,
  }) {
    return ResearchState(
      phase: phase ?? this.phase,
      query: query ?? this.query,
      workers: workers ?? this.workers,
      synthesis: synthesis ?? this.synthesis,
      statusMessage: statusMessage ?? this.statusMessage,
      errorMessage: errorMessage ?? this.errorMessage,
    );
  }

  /// Count of workers that have completed (done or failed).
  int get completedCount => workers
      .where(
        (w) => w.status == WorkerStatus.done || w.status == WorkerStatus.failed,
      )
      .length;

  /// Count of workers still active (pending or searching).
  int get activeCount => workers
      .where(
        (w) =>
            w.status == WorkerStatus.pending ||
            w.status == WorkerStatus.searching,
      )
      .length;

  /// Count of workers that succeeded.
  int get successCount =>
      workers.where((w) => w.status == WorkerStatus.done).length;

  /// Count of workers that failed.
  int get failedCount =>
      workers.where((w) => w.status == WorkerStatus.failed).length;
}
