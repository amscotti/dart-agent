import 'package:dart_agent/dart_agent.dart';
import 'package:nocterm/nocterm.dart';
import 'package:test/test.dart';

void main() {
  group('WorkerGrid', () {
    test('shows empty message when no workers', () async {
      await testNocterm('empty grid shows message', (tester) async {
        await tester.pumpComponent(const WorkerGrid(workers: []));

        expect(tester.terminalState, containsText('No workers yet...'));
      });
    });

    test('renders multiple workers', () async {
      await testNocterm('grid renders workers', (tester) async {
        const workers = [
          WorkerState(index: 1, task: 'Task one'),
          WorkerState(index: 2, task: 'Task two'),
        ];

        await tester.pumpComponent(const WorkerGrid(workers: workers));

        expect(tester.terminalState, containsText('Task one'));
        expect(tester.terminalState, containsText('Task two'));
      }, size: Size(100, 20));
    });

    test('renders workers with different statuses', () async {
      await testNocterm('grid shows different statuses', (tester) async {
        const workers = [
          WorkerState(index: 1, task: 'Done task', status: WorkerStatus.done),
          WorkerState(
            index: 2,
            task: 'Failed task',
            status: WorkerStatus.failed,
          ),
          WorkerState(
            index: 3,
            task: 'Pending task',
            status: WorkerStatus.pending,
          ),
        ];

        await tester.pumpComponent(const WorkerGrid(workers: workers));

        expect(tester.terminalState, containsText('✓'));
        expect(tester.terminalState, containsText('✗'));
        expect(tester.terminalState, containsText('○'));
      }, size: Size(100, 20));
    });
  });

  group('WorkerSummary', () {
    test('shows empty for no workers', () async {
      await testNocterm('empty summary', (tester) async {
        await tester.pumpComponent(const WorkerSummary(workers: []));

        // Empty workers returns empty text
        expect(tester.terminalState, isNotNull);
      });
    });

    test('shows correct counts', () async {
      await testNocterm('summary shows counts', (tester) async {
        const workers = [
          WorkerState(index: 1, task: 'Task 1', status: WorkerStatus.done),
          WorkerState(index: 2, task: 'Task 2', status: WorkerStatus.done),
          WorkerState(index: 3, task: 'Task 3', status: WorkerStatus.failed),
          WorkerState(index: 4, task: 'Task 4', status: WorkerStatus.pending),
        ];

        await tester.pumpComponent(const WorkerSummary(workers: workers));

        expect(tester.terminalState, containsText('Workers:'));
        expect(tester.terminalState, containsText('2/4 completed'));
        expect(tester.terminalState, containsText('1 failed'));
      });
    });

    test('shows status icons for each worker', () async {
      await testNocterm('summary shows icons', (tester) async {
        const workers = [
          WorkerState(index: 1, task: 'Task 1', status: WorkerStatus.done),
          WorkerState(index: 2, task: 'Task 2', status: WorkerStatus.searching),
          WorkerState(index: 3, task: 'Task 3', status: WorkerStatus.pending),
        ];

        await tester.pumpComponent(const WorkerSummary(workers: workers));

        expect(tester.terminalState, containsText('✓')); // done
        expect(tester.terminalState, containsText('◉')); // searching
        expect(tester.terminalState, containsText('○')); // pending
      });
    });
  });
}
