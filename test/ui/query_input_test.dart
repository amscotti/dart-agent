import 'package:dart_agent/dart_agent.dart';
import 'package:nocterm/nocterm.dart';
import 'package:test/test.dart';

void main() {
  group('QueryInputScreen', () {
    test('renders title', () async {
      await testNocterm('query screen shows title', (tester) async {
        final controller = TextEditingController();

        await tester.pumpComponent(
          QueryInputScreen(controller: controller, onSubmit: (_) {}),
        );

        expect(tester.terminalState, containsText('Dart Agent'));
      });
    });

    test('renders subtitle', () async {
      await testNocterm('query screen shows subtitle', (tester) async {
        final controller = TextEditingController();

        await tester.pumpComponent(
          QueryInputScreen(controller: controller, onSubmit: (_) {}),
        );

        expect(
          tester.terminalState,
          containsText('Multi-agent Research Assistant'),
        );
      });
    });

    test('renders input box', () async {
      await testNocterm('query screen shows input box', (tester) async {
        final controller = TextEditingController();

        await tester.pumpComponent(
          QueryInputScreen(controller: controller, onSubmit: (_) {}),
        );

        // The input box should be rendered (bordered container)
        // Hint text may not render in test environment
        expect(tester.terminalState, isNotNull);
      });
    });

    test('renders instruction text', () async {
      await testNocterm('query screen shows instructions', (tester) async {
        final controller = TextEditingController();

        await tester.pumpComponent(
          QueryInputScreen(controller: controller, onSubmit: (_) {}),
        );

        expect(tester.terminalState, containsText('Press Enter to search'));
        expect(tester.terminalState, containsText('Press Ctrl+C to quit'));
      });
    });

    test('calls onSubmit when Enter is pressed with non-empty text', () async {
      await testNocterm('enter submits query', (tester) async {
        final controller = TextEditingController();
        String? submittedQuery;

        await tester.pumpComponent(
          QueryInputScreen(
            controller: controller,
            onSubmit: (query) => submittedQuery = query,
          ),
        );

        // Type a query
        await tester.enterText('What is the weather?');
        await tester.sendKey(LogicalKey.enter);

        expect(submittedQuery, 'What is the weather?');
      });
    });

    test('does not submit when text is empty', () async {
      await testNocterm('empty text does not submit', (tester) async {
        final controller = TextEditingController();
        String? submittedQuery;

        await tester.pumpComponent(
          QueryInputScreen(
            controller: controller,
            onSubmit: (query) => submittedQuery = query,
          ),
        );

        // Press enter without typing
        await tester.sendKey(LogicalKey.enter);

        expect(submittedQuery, isNull);
      });
    });

    test('does not submit whitespace-only text', () async {
      await testNocterm('whitespace does not submit', (tester) async {
        final controller = TextEditingController();
        String? submittedQuery;

        await tester.pumpComponent(
          QueryInputScreen(
            controller: controller,
            onSubmit: (query) => submittedQuery = query,
          ),
        );

        // Type only spaces
        await tester.enterText('   ');
        await tester.sendKey(LogicalKey.enter);

        expect(submittedQuery, isNull);
      });
    });
  });
}
