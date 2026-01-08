import 'package:dart_agent/dart_agent.dart';
import 'package:nocterm/nocterm.dart';
import 'package:nocterm/nocterm_test.dart';
import 'package:test/test.dart';

void main() {
  group('WorkerCard', () {
    test('renders task text', () async {
      await testNocterm('worker card renders task', (tester) async {
        const worker = WorkerState(index: 1, task: 'Search for news');

        await tester.pumpComponent(WorkerCard(worker: worker));

        expect(tester.terminalState, containsText('Search for news'));
      });
    });

    test('renders pending status with waiting text', () async {
      await testNocterm('pending worker shows waiting', (tester) async {
        const worker = WorkerState(
          index: 1,
          task: 'Test task',
          status: WorkerStatus.pending,
        );

        await tester.pumpComponent(WorkerCard(worker: worker));

        expect(tester.terminalState, containsText('Waiting...'));
        expect(tester.terminalState, containsText('○'));
      });
    });

    test('renders done status with complete text', () async {
      await testNocterm('done worker shows complete', (tester) async {
        const worker = WorkerState(
          index: 1,
          task: 'Test task',
          status: WorkerStatus.done,
        );

        await tester.pumpComponent(WorkerCard(worker: worker));

        expect(tester.terminalState, containsText('Complete'));
        expect(tester.terminalState, containsText('✓'));
      });
    });

    test('renders failed status with error text', () async {
      await testNocterm('failed worker shows error', (tester) async {
        const worker = WorkerState(
          index: 1,
          task: 'Test task',
          status: WorkerStatus.failed,
          error: 'Connection timeout',
        );

        await tester.pumpComponent(WorkerCard(worker: worker));

        expect(tester.terminalState, containsText('Connection timeout'));
        expect(tester.terminalState, containsText('✗'));
      });
    });

    test('renders searching status with animated dots', () async {
      await testNocterm('searching worker shows dots', (tester) async {
        const worker = WorkerState(
          index: 1,
          task: 'Test task',
          status: WorkerStatus.searching,
        );

        await tester.pumpComponent(WorkerCard(worker: worker));

        expect(tester.terminalState, containsText('◉'));
        // Should contain animated dots (at least one filled dot)
        expect(tester.terminalState, containsText('●'));
      });
    });

    test('truncates long task text', () async {
      await testNocterm('worker card truncates long task', (tester) async {
        const worker = WorkerState(
          index: 1,
          task: 'This is a very long task description that should be truncated',
        );

        await tester.pumpComponent(WorkerCard(worker: worker));

        // Should show truncated text with ellipsis
        expect(tester.terminalState, containsText('...'));
      });
    });
  });
}
