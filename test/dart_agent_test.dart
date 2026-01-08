import 'package:dart_agent/dart_agent.dart';
import 'package:test/test.dart';

void main() {
  test('AgentConfig can be created', () {
    final config = AgentConfig(
      model: 'anthropic:claude-sonnet-4-20250514',
      systemPrompt: 'Test prompt',
    );

    expect(config.model, 'anthropic:claude-sonnet-4-20250514');
    expect(config.systemPrompt, 'Test prompt');
  });
}
