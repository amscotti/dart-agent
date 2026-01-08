import 'dart:io';

import 'package:dart_agent/dart_agent.dart';
import 'package:dotenv/dotenv.dart';
import 'package:logging/logging.dart' as logging;
import 'package:mcp_dart/mcp_dart.dart' as mcp;
import 'package:nocterm/nocterm.dart';

void main(List<String> arguments) async {
  // Suppress all framework logs
  logging.Logger.root.level = logging.Level.OFF;
  mcp.Logger.setHandler((name, level, msg) {}); // Suppress mcp_dart logs

  // Load environment variables
  final env = DotEnv(includePlatformEnvironment: true)..load();

  final environment = <String, String>{
    ...Platform.environment,
    if (env['ANTHROPIC_API_KEY'] != null)
      'ANTHROPIC_API_KEY': env['ANTHROPIC_API_KEY']!,
    if (env['BRAVE_API_KEY'] != null) 'BRAVE_API_KEY': env['BRAVE_API_KEY']!,
    if (env['TAVILY_API_KEY'] != null) 'TAVILY_API_KEY': env['TAVILY_API_KEY']!,
  };

  // Configure MCP servers for workers
  final mcpServers = <McpServerConfig>[
    if (env['BRAVE_API_KEY'] != null &&
        env['BRAVE_API_KEY'] != 'your-brave-api-key-here')
      LocalMcpServer.braveSearch(apiKey: env['BRAVE_API_KEY']),
    if (env['TAVILY_API_KEY'] != null &&
        env['TAVILY_API_KEY'] != 'your-tavily-api-key-here')
      LocalMcpServer.tavily(apiKey: env['TAVILY_API_KEY']),
    LocalMcpServer.fetch(),
  ];

  // Create supervisor agent
  final supervisor = await SupervisorAgent.create(
    model: 'anthropic:claude-sonnet-4-20250514',
    environment: environment,
    workerMcpServers: mcpServers,
  );

  // Run the UI
  await runApp(AgentApp(supervisor: supervisor));
}
