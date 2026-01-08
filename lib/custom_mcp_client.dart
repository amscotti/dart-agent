import 'dart:async';
import 'dart:io' as io;

import 'package:dartantic_ai/dartantic_ai.dart';
import 'package:json_schema/json_schema.dart';
import 'package:mcp_dart/mcp_dart.dart' as mcp;

/// Custom MCP client with configurable request timeout.
class CustomMcpClient {
  final String name;
  final String command;
  final List<String> args;
  final Map<String, String> environment;
  final String? workingDirectory;
  final Duration requestTimeout;

  mcp.McpClient? _client;
  mcp.StdioClientTransport? _transport;

  CustomMcpClient({
    required this.name,
    required this.command,
    this.args = const [],
    this.environment = const {},
    this.workingDirectory,
    this.requestTimeout = const Duration(minutes: 3), // Default 3 minutes
  });

  bool get isConnected => _client != null;

  Future<void> _connect() async {
    if (isConnected) return;

    _transport = mcp.StdioClientTransport(
      mcp.StdioServerParameters(
        command: command,
        args: args,
        environment: environment,
        workingDirectory: workingDirectory,
        // Use normal mode to capture stderr instead of inheriting (pollutes UI)
        stderrMode: io.ProcessStartMode.normal,
      ),
    );

    _client = mcp.McpClient(
      const mcp.Implementation(name: 'dart_agent', version: '1.0.0'),
    );

    await _client!.connect(_transport!);
  }

  Future<Map<String, dynamic>> _call(
    String toolName, [
    Map<String, dynamic>? arguments,
  ]) async {
    if (!isConnected) await _connect();

    final result = await _client!.callTool(
      mcp.CallToolRequest(name: toolName, arguments: arguments ?? const {}),
      options: mcp.RequestOptions(timeout: requestTimeout),
    );

    final resultText = result.content
        .whereType<mcp.TextContent>()
        .map((c) => c.text)
        .join('');

    return {if (resultText.isNotEmpty) 'result': resultText};
  }

  Future<List<Tool>> listTools() async {
    if (!isConnected) await _connect();

    final result = await _client!.listTools(
      options: mcp.RequestOptions(timeout: requestTimeout),
    );

    final tools = <Tool>[];
    for (final tool in result.tools) {
      tools.add(
        Tool<Map<String, dynamic>>(
          name: tool.name,
          description: tool.description == null
              ? ''
              : '$name: ${tool.description}',
          inputSchema: JsonSchema.create(tool.inputSchema.toJson()),
          onCall: (args) => _call(tool.name, args),
        ),
      );
    }

    return tools;
  }

  void dispose() {
    unawaited(_transport?.close());
    _client = null;
    _transport = null;
  }
}
