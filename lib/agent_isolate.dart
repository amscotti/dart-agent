import 'dart:async';
import 'dart:isolate';

import 'package:dartantic_ai/dartantic_ai.dart';
import 'package:logging/logging.dart';
import 'package:mcp_dart/mcp_dart.dart' as mcp;

import 'custom_mcp_client.dart';
import 'mcp_config.dart';

/// Configuration for creating an AgentIsolate
class AgentConfig {
  /// The model string in format "provider:model" (e.g., "anthropic:claude-sonnet-4-20250514")
  final String model;
  final String? systemPrompt;

  /// Environment variables to pass to the agent (e.g., API keys)
  final Map<String, String> environment;

  /// MCP servers to connect to for tools
  final List<McpServerConfig> mcpServers;

  const AgentConfig({
    required this.model,
    this.systemPrompt,
    this.environment = const {},
    this.mcpServers = const [],
  });
}

/// Messages sent to the agent isolate
sealed class AgentRequest {
  const AgentRequest();
}

class SendMessage extends AgentRequest {
  final String content;
  const SendMessage(this.content);
}

/// Process a list of items autonomously, reporting progress on each
class ProcessItems extends AgentRequest {
  final String taskPrompt;
  final List<String> items;
  const ProcessItems({required this.taskPrompt, required this.items});
}

class Shutdown extends AgentRequest {
  const Shutdown();
}

/// Messages sent back from the agent isolate
sealed class AgentResponse {
  const AgentResponse();
}

class Ready extends AgentResponse {
  final SendPort sendPort;
  const Ready(this.sendPort);
}

class Reply extends AgentResponse {
  final String content;
  const Reply(this.content);
}

class Error extends AgentResponse {
  final String message;
  const Error(this.message);
}

/// Progress update while processing items
class Progress extends AgentResponse {
  final int current;
  final int total;
  final String item;
  final String result;
  const Progress({
    required this.current,
    required this.total,
    required this.item,
    required this.result,
  });
}

/// Batch processing complete
class BatchComplete extends AgentResponse {
  final int totalProcessed;
  const BatchComplete(this.totalProcessed);
}

class ShutdownComplete extends AgentResponse {
  const ShutdownComplete();
}

/// Notification when a tool is called
class ToolCall extends AgentResponse {
  final String toolName;
  final String query;
  const ToolCall({required this.toolName, required this.query});
}

/// Entry point for the agent isolate
void agentIsolateEntryPoint(List<dynamic> args) {
  final sendPort = args[0] as SendPort;
  final config = args[1] as AgentConfig;

  _AgentIsolateRunner(sendPort, config).run();
}

class _AgentIsolateRunner {
  final SendPort _sendPort;
  final AgentConfig _config;
  final ReceivePort _receivePort = ReceivePort();
  final List<ChatMessage> _history = [];
  final List<CustomMcpClient> _mcpClients = [];

  late final Agent _agent;

  _AgentIsolateRunner(this._sendPort, this._config);

  Future<void> run() async {
    // Suppress ALL logs in this isolate
    // Must be done BEFORE creating any MCP clients

    // Suppress mcp_dart's own logging (uses its own Logger class, not Dart's)
    mcp.Logger.setHandler((loggerName, level, message) {}); // No-op handler

    // Suppress Dart logging package (used by dartantic_ai)
    hierarchicalLoggingEnabled = true;
    Logger.root.level = Level.OFF;
    Agent.loggingOptions = LoggingOptions(
      level: Level.OFF,
      onRecord: (_) {}, // No-op handler
    );

    // Set environment variables for the agent (API keys, etc.)
    if (_config.environment.isNotEmpty) {
      Agent.environment = _config.environment;
    }

    // Connect to MCP servers and collect tools
    final tools = <Tool>[];
    for (final serverConfig in _config.mcpServers) {
      try {
        final serverName = switch (serverConfig) {
          LocalMcpServer(:final name) => name,
          RemoteMcpServer(:final name) => name,
        };
        final client = _createMcpClient(serverConfig);
        _mcpClients.add(client);

        // 30-second timeout for initial tool listing
        final serverTools = await client.listTools().timeout(
          const Duration(seconds: 30),
          onTimeout: () {
            // Return empty list on timeout - agent can still work
            return <Tool>[];
          },
        );

        // Wrap each tool to report calls back to main thread
        for (final tool in serverTools) {
          tools.add(_wrapToolWithLogging(tool, serverName));
        }
      } catch (e) {
        // Log error but continue - agent can work without tools
        _sendPort.send(Error('Failed to connect to MCP server: $e'));
      }
    }

    // Create agent with tools (if any)
    _agent = Agent(_config.model, tools: tools.isEmpty ? null : tools);

    if (_config.systemPrompt != null) {
      _history.add(ChatMessage.system(_config.systemPrompt!));
    }

    _sendPort.send(Ready(_receivePort.sendPort));

    await for (final message in _receivePort) {
      if (message is! AgentRequest) continue;

      switch (message) {
        case SendMessage(:final content):
          await _handleSendMessage(content);
        case ProcessItems(:final taskPrompt, :final items):
          await _handleProcessItems(taskPrompt, items);
        case Shutdown():
          _cleanup();
          _sendPort.send(const ShutdownComplete());
          _receivePort.close();
          return;
      }
    }
  }

  CustomMcpClient _createMcpClient(McpServerConfig config) {
    return switch (config) {
      LocalMcpServer(
        :final name,
        :final command,
        :final args,
        :final environment,
        :final workingDirectory,
      ) =>
        CustomMcpClient(
          name: name,
          command: command,
          args: args,
          environment: {..._config.environment, ...environment},
          workingDirectory: workingDirectory,
          requestTimeout: const Duration(minutes: 3), // 3 min timeout
        ),
      // Remote servers not yet supported with custom timeout
      RemoteMcpServer() => throw UnimplementedError(
        'Remote MCP servers not yet supported with custom timeout',
      ),
    };
  }

  Tool _wrapToolWithLogging(Tool original, String serverName) {
    return Tool<Map<String, dynamic>>(
      name: original.name,
      description: original.description,
      inputSchema: original.inputSchema,
      onCall: (args) async {
        // Extract query from common argument patterns
        final query =
            args['query'] as String? ??
            args['q'] as String? ??
            args['search_query'] as String? ??
            args.toString();

        // Report tool call back to main thread
        _sendPort.send(
          ToolCall(toolName: '$serverName:${original.name}', query: query),
        );

        // Execute the actual tool
        return await original.call(args);
      },
    );
  }

  void _cleanup() {
    for (final client in _mcpClients) {
      client.dispose();
    }
    _mcpClients.clear();
  }

  Future<void> _handleSendMessage(String content) async {
    try {
      final result = await _agent.send(content, history: _history);

      final output = result.output;
      // Add the new messages from the result to our history
      _history.addAll(result.messages);

      _sendPort.send(Reply(output));
    } catch (e) {
      _sendPort.send(Error(e.toString()));
    }
  }

  Future<void> _handleProcessItems(
    String taskPrompt,
    List<String> items,
  ) async {
    final total = items.length;

    for (var i = 0; i < items.length; i++) {
      final item = items[i];
      try {
        // Build the prompt for this item
        final prompt = '$taskPrompt\n\nItem: $item';

        final result = await _agent.send(prompt, history: _history);
        final output = result.output;
        _history.addAll(result.messages);

        // Report progress
        _sendPort.send(
          Progress(current: i + 1, total: total, item: item, result: output),
        );
      } catch (e) {
        _sendPort.send(
          Progress(
            current: i + 1,
            total: total,
            item: item,
            result: 'Error: $e',
          ),
        );
      }
    }

    _sendPort.send(BatchComplete(total));
  }
}
