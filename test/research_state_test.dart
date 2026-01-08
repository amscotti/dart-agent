import 'package:dart_agent/dart_agent.dart';
import 'package:test/test.dart';

void main() {
  group('WorkerState', () {
    test('can be created with required parameters', () {
      const state = WorkerState(index: 1, task: 'Test task');

      expect(state.index, 1);
      expect(state.task, 'Test task');
      expect(state.status, WorkerStatus.pending);
      expect(state.lastToolName, isNull);
      expect(state.lastQuery, isNull);
      expect(state.error, isNull);
    });

    test('copyWith creates new instance with updated fields', () {
      const original = WorkerState(index: 1, task: 'Test task');

      final updated = original.copyWith(
        status: WorkerStatus.searching,
        lastToolName: 'brave:search',
        lastQuery: 'test query',
      );

      expect(updated.index, 1); // unchanged
      expect(updated.task, 'Test task'); // unchanged
      expect(updated.status, WorkerStatus.searching);
      expect(updated.lastToolName, 'brave:search');
      expect(updated.lastQuery, 'test query');
    });

    test('shortTask returns full task when under 25 characters', () {
      const state = WorkerState(index: 1, task: 'Short task');
      expect(state.shortTask, 'Short task');
    });

    test('shortTask truncates long tasks to 25 characters', () {
      const state = WorkerState(
        index: 1,
        task: 'This is a very long task description that should be truncated',
      );
      expect(state.shortTask, 'This is a very long ta...');
      expect(state.shortTask.length, 25);
    });
  });

  group('ResearchState', () {
    test('default state has correct initial values', () {
      const state = ResearchState();

      expect(state.phase, AppPhase.initial);
      expect(state.query, isNull);
      expect(state.workers, isEmpty);
      expect(state.synthesis, isNull);
      expect(state.statusMessage, isNull);
      expect(state.errorMessage, isNull);
    });

    test('copyWith creates new instance with updated fields', () {
      const original = ResearchState();

      final updated = original.copyWith(
        phase: AppPhase.researching,
        query: 'Test query',
        statusMessage: 'Processing...',
      );

      expect(updated.phase, AppPhase.researching);
      expect(updated.query, 'Test query');
      expect(updated.statusMessage, 'Processing...');
    });

    test('completedCount returns correct count', () {
      final state = ResearchState(
        workers: [
          const WorkerState(
            index: 1,
            task: 'Task 1',
            status: WorkerStatus.done,
          ),
          const WorkerState(
            index: 2,
            task: 'Task 2',
            status: WorkerStatus.searching,
          ),
          const WorkerState(
            index: 3,
            task: 'Task 3',
            status: WorkerStatus.failed,
          ),
          const WorkerState(
            index: 4,
            task: 'Task 4',
            status: WorkerStatus.pending,
          ),
        ],
      );

      expect(state.completedCount, 2); // done + failed
    });

    test('activeCount returns correct count', () {
      final state = ResearchState(
        workers: [
          const WorkerState(
            index: 1,
            task: 'Task 1',
            status: WorkerStatus.done,
          ),
          const WorkerState(
            index: 2,
            task: 'Task 2',
            status: WorkerStatus.searching,
          ),
          const WorkerState(
            index: 3,
            task: 'Task 3',
            status: WorkerStatus.failed,
          ),
          const WorkerState(
            index: 4,
            task: 'Task 4',
            status: WorkerStatus.pending,
          ),
        ],
      );

      expect(state.activeCount, 2); // pending + searching
    });

    test('successCount returns count of done workers', () {
      final state = ResearchState(
        workers: [
          const WorkerState(
            index: 1,
            task: 'Task 1',
            status: WorkerStatus.done,
          ),
          const WorkerState(
            index: 2,
            task: 'Task 2',
            status: WorkerStatus.done,
          ),
          const WorkerState(
            index: 3,
            task: 'Task 3',
            status: WorkerStatus.failed,
          ),
        ],
      );

      expect(state.successCount, 2);
    });

    test('failedCount returns count of failed workers', () {
      final state = ResearchState(
        workers: [
          const WorkerState(
            index: 1,
            task: 'Task 1',
            status: WorkerStatus.done,
          ),
          const WorkerState(
            index: 2,
            task: 'Task 2',
            status: WorkerStatus.failed,
          ),
          const WorkerState(
            index: 3,
            task: 'Task 3',
            status: WorkerStatus.failed,
          ),
        ],
      );

      expect(state.failedCount, 2);
    });
  });

  group('WorkerStatus', () {
    test('has correct enum values', () {
      expect(WorkerStatus.values, hasLength(4));
      expect(WorkerStatus.values, contains(WorkerStatus.pending));
      expect(WorkerStatus.values, contains(WorkerStatus.searching));
      expect(WorkerStatus.values, contains(WorkerStatus.done));
      expect(WorkerStatus.values, contains(WorkerStatus.failed));
    });
  });

  group('AppPhase', () {
    test('has correct enum values', () {
      expect(AppPhase.values, hasLength(6));
      expect(AppPhase.values, contains(AppPhase.initial));
      expect(AppPhase.values, contains(AppPhase.decomposing));
      expect(AppPhase.values, contains(AppPhase.researching));
      expect(AppPhase.values, contains(AppPhase.synthesizing));
      expect(AppPhase.values, contains(AppPhase.complete));
      expect(AppPhase.values, contains(AppPhase.error));
    });
  });
}
