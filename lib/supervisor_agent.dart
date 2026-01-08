import 'dart:async';
import 'dart:convert';

import 'package:dartantic_ai/dartantic_ai.dart';

import 'agent_controller.dart';
import 'mcp_config.dart';

/// A supervisor agent that decomposes queries and orchestrates worker agents.
class SupervisorAgent {
  final Agent _agent;
  final Map<String, String> _environment;
  final String _workerModel;
  final List<McpServerConfig> _workerMcpServers;

  SupervisorAgent._({
    required Agent agent,
    required Map<String, String> environment,
    required String workerModel,
    required List<McpServerConfig> workerMcpServers,
  }) : _agent = agent,
       _environment = environment,
       _workerModel = workerModel,
       _workerMcpServers = workerMcpServers;

  /// Create a supervisor agent.
  ///
  /// [model] - The model for the supervisor agent.
  /// [environment] - Environment variables (API keys, etc.).
  /// [workerModel] - Model for worker agents (defaults to supervisor model).
  /// [workerMcpServers] - MCP servers for workers to use for research tools.
  static Future<SupervisorAgent> create({
    required String model,
    required Map<String, String> environment,
    String? workerModel,
    List<McpServerConfig> workerMcpServers = const [],
  }) async {
    Agent.environment = environment;

    final agent = Agent(model);

    return SupervisorAgent._(
      agent: agent,
      environment: environment,
      workerModel: workerModel ?? model,
      workerMcpServers: workerMcpServers,
    );
  }

  /// Process a user query by decomposing it, dispatching to workers, and synthesizing results.
  Stream<SupervisorEvent> process(String userQuery) async* {
    yield SupervisorThinking(
      'Analyzing query and identifying research tasks...',
    );

    // Step 1: Decompose the query into sub-tasks
    final subTasks = await _decomposeQuery(userQuery);

    yield SupervisorDecomposed(subTasks);

    if (subTasks.isEmpty) {
      yield SupervisorError('Could not decompose query into research tasks');
      return;
    }

    // Step 2: Spawn worker agents concurrently
    final hasTools = _workerMcpServers.isNotEmpty;
    yield SupervisorThinking(
      'Spawning ${subTasks.length} worker agents${hasTools ? ' with search tools' : ''}...',
    );

    // Spawn workers with individual error handling and overall timeout
    Future<AgentController?> spawnWorker(int index) async {
      try {
        return await AgentController.spawn(
          AgentConfig(
            model: _workerModel,
            systemPrompt: hasTools
                ? '''You are Research Worker ${index + 1} with access to web search and fetch tools.

IMPORTANT: You MUST use your tools to find current information. Do NOT rely on your training data.

Available tools:
- brave_web_search / tavily-search: Search the web for information
- fetch: Retrieve full page content from a URL (use this to read articles from search results)

Workflow: Search first, then use fetch to read promising URLs for more detail.

After researching, synthesize the results into a focused 3-5 sentence response.
Focus only on your assigned research topic.'''
                : '''You are Research Worker ${index + 1}.
Your task is to provide a focused, informative response on the specific topic assigned to you.
Be thorough but concise (3-5 sentences). Focus only on your assigned topic.''',
            environment: _environment,
            mcpServers: _workerMcpServers,
          ),
        );
      } catch (e) {
        // Return null for failed spawns
        return null;
      }
    }

    final workerFutures = <Future<AgentController?>>[];
    for (var i = 0; i < subTasks.length; i++) {
      workerFutures.add(spawnWorker(i));
    }

    List<AgentController?> workerResults;
    try {
      workerResults = await Future.wait(workerFutures).timeout(
        const Duration(seconds: 90),
        onTimeout: () {
          throw TimeoutException('Worker spawning timed out after 90 seconds');
        },
      );
    } catch (e) {
      yield SupervisorError('Failed to spawn workers: $e');
      return;
    }

    // Filter out failed spawns
    final workers = workerResults.whereType<AgentController>().toList();
    final failedCount = workerResults.length - workers.length;

    if (workers.isEmpty) {
      yield SupervisorError('All workers failed to spawn');
      return;
    }

    if (failedCount > 0) {
      yield SupervisorThinking(
        '${workers.length} workers ready ($failedCount failed to spawn)',
      );
    }

    yield SupervisorWorkersSpawned(subTasks.length);

    // Step 3: Dispatch tasks to all workers concurrently
    // Using StreamController to aggregate tool calls from all workers
    final eventController = StreamController<SupervisorEvent>();
    final completers = <int, Completer<void>>{};
    final results = <String, String>{};
    final subscriptions = <StreamSubscription<AgentResponse>>[];

    for (var i = 0; i < workers.length; i++) {
      final workerIndex = i + 1;
      final task = subTasks[i];
      completers[i] = Completer<void>();

      // Listen to all responses from this worker and store the subscription
      final subscription = workers[i].responses.listen((response) {
        if (response is ToolCall) {
          eventController.add(
            WorkerToolCall(
              workerIndex: workerIndex,
              toolName: response.toolName,
              query: response.query,
            ),
          );
        } else if (response is Reply) {
          results[task] = response.content;
          eventController.add(
            WorkerCompleted(
              workerIndex: workerIndex,
              task: task,
              result: response.content,
            ),
          );
          if (!completers[i]!.isCompleted) completers[i]!.complete();
        } else if (response is Error) {
          eventController.add(
            WorkerFailed(
              workerIndex: workerIndex,
              task: task,
              error: response.message,
            ),
          );
          if (!completers[i]!.isCompleted) completers[i]!.complete();
        }
      });
      subscriptions.add(subscription);

      // Send task to worker (non-blocking)
      final taskPrompt = hasTools
          ? 'Search the web and research this topic: $task'
          : 'Research this topic: $task';
      workers[i].sendAsync(taskPrompt);
    }

    // Step 4: Yield events as they come in, until all workers complete
    final allDone = Future.wait(completers.values.map((c) => c.future));

    await for (final event in eventController.stream) {
      yield event;

      // Check if all workers are done
      if (completers.values.every((c) => c.isCompleted)) {
        break;
      }
    }

    // Cleanup: Cancel subscriptions and close controller
    for (final sub in subscriptions) {
      await sub.cancel();
    }
    await eventController.close();

    // Ensure all workers complete
    await allDone;

    // Step 5: Shutdown workers
    await Future.wait(workers.map((w) => w.shutdown()));
    yield SupervisorThinking('Workers completed. Synthesizing findings...');

    // Step 6: Synthesize results
    final synthesis = await _synthesizeResults(userQuery, results);
    yield SupervisorComplete(synthesis);
  }

  Future<List<String>> _decomposeQuery(String query) async {
    final prompt =
        '''
Analyze this user query and break it down into 2-10 independent research tasks.
Each task should be a specific, focused question that can be researched separately.

User query: "$query"

Respond with a JSON array of strings, each being a research task.
Example: ["What is X?", "How does Y work?", "What are the benefits of Z?"]

Return ONLY the JSON array, no other text.
''';

    final result = await _agent.send(prompt);
    final output = result.output.trim();

    try {
      // Extract JSON array from response
      final jsonMatch = RegExp(r'\[.*\]', dotAll: true).firstMatch(output);
      if (jsonMatch != null) {
        final list = jsonDecode(jsonMatch.group(0)!) as List;
        return list.cast<String>();
      }
    } catch (e) {
      // Fall back to splitting by newlines if JSON parsing fails
    }

    return [];
  }

  Future<String> _synthesizeResults(
    String originalQuery,
    Map<String, String> results,
  ) async {
    final prompt =
        '''
The user asked: "$originalQuery"

Your research team investigated these aspects and found:

${results.entries.map((e) => '## ${e.key}\n${e.value}').join('\n\n')}

Based on all these findings, provide a comprehensive answer to the user's original question.
Synthesize the information into a clear, well-organized response.
''';

    final result = await _agent.send(prompt);
    return result.output;
  }
}

/// Events emitted by the supervisor during processing.
sealed class SupervisorEvent {}

class SupervisorThinking extends SupervisorEvent {
  final String message;
  SupervisorThinking(this.message);
}

class SupervisorDecomposed extends SupervisorEvent {
  final List<String> tasks;
  SupervisorDecomposed(this.tasks);
}

class SupervisorWorkersSpawned extends SupervisorEvent {
  final int count;
  SupervisorWorkersSpawned(this.count);
}

class WorkerCompleted extends SupervisorEvent {
  final int workerIndex;
  final String task;
  final String result;
  WorkerCompleted({
    required this.workerIndex,
    required this.task,
    required this.result,
  });
}

class WorkerFailed extends SupervisorEvent {
  final int workerIndex;
  final String task;
  final String error;
  WorkerFailed({
    required this.workerIndex,
    required this.task,
    required this.error,
  });
}

class SupervisorComplete extends SupervisorEvent {
  final String synthesis;
  SupervisorComplete(this.synthesis);
}

class SupervisorError extends SupervisorEvent {
  final String message;
  SupervisorError(this.message);
}

class WorkerToolCall extends SupervisorEvent {
  final int workerIndex;
  final String toolName;
  final String query;
  WorkerToolCall({
    required this.workerIndex,
    required this.toolName,
    required this.query,
  });
}
