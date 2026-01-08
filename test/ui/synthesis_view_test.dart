import 'package:dart_agent/dart_agent.dart';
import 'package:nocterm/nocterm.dart';
import 'package:test/test.dart';

void main() {
  group('SynthesisView', () {
    test('renders query header', () async {
      await testNocterm('synthesis shows query', (tester) async {
        final state = ResearchState(
          phase: AppPhase.complete,
          query: 'What is the weather today?',
          synthesis: 'The weather is sunny.',
        );

        await tester.pumpComponent(SynthesisView(state: state));

        expect(
          tester.terminalState,
          containsText('Query: What is the weather today?'),
        );
      }, size: Size(80, 30));
    });

    test('renders synthesis content', () async {
      await testNocterm('synthesis shows answer', (tester) async {
        final state = ResearchState(
          phase: AppPhase.complete,
          query: 'Test query',
          synthesis: 'This is the synthesized answer from the research.',
        );

        await tester.pumpComponent(SynthesisView(state: state));

        expect(
          tester.terminalState,
          containsText('This is the synthesized answer'),
        );
      }, size: Size(80, 30));
    });

    test('renders final answer divider', () async {
      await testNocterm('synthesis shows divider', (tester) async {
        final state = ResearchState(
          phase: AppPhase.complete,
          query: 'Test',
          synthesis: 'Answer',
        );

        await tester.pumpComponent(SynthesisView(state: state));

        expect(tester.terminalState, containsText('Final Answer'));
      }, size: Size(80, 30));
    });

    test('renders footer with keyboard hints', () async {
      await testNocterm('synthesis shows footer', (tester) async {
        final state = ResearchState(
          phase: AppPhase.complete,
          query: 'Test',
          synthesis: 'Answer',
        );

        await tester.pumpComponent(SynthesisView(state: state));

        expect(tester.terminalState, containsText('scroll'));
        expect(tester.terminalState, containsText('save'));
        expect(tester.terminalState, containsText('new search'));
        expect(tester.terminalState, containsText('quit'));
      }, size: Size(80, 30));
    });

    test('renders worker summary', () async {
      await testNocterm('synthesis shows worker summary', (tester) async {
        final state = ResearchState(
          phase: AppPhase.complete,
          query: 'Test',
          synthesis: 'Answer',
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

        await tester.pumpComponent(SynthesisView(state: state));

        expect(tester.terminalState, containsText('Workers:'));
      }, size: Size(80, 30));
    });

    test('handles missing synthesis gracefully', () async {
      await testNocterm('missing synthesis shows default', (tester) async {
        final state = ResearchState(
          phase: AppPhase.complete,
          query: 'Test',
          synthesis: null,
        );

        await tester.pumpComponent(SynthesisView(state: state));

        expect(tester.terminalState, containsText('No synthesis available'));
      }, size: Size(80, 30));
    });
  });
}
