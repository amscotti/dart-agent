/// Configuration for an MCP server that can be passed to isolates.
/// This is just data - the actual connection is established within each isolate.
sealed class McpServerConfig {
  const McpServerConfig();
}

/// Configuration for a local MCP server (stdio transport via npx/command).
class LocalMcpServer extends McpServerConfig {
  final String name;
  final String command;
  final List<String> args;
  final Map<String, String> environment;
  final String? workingDirectory;

  const LocalMcpServer({
    required this.name,
    required this.command,
    this.args = const [],
    this.environment = const {},
    this.workingDirectory,
  });

  /// Brave Search MCP server configuration.
  /// Requires BRAVE_API_KEY in environment.
  factory LocalMcpServer.braveSearch({String? apiKey}) {
    return LocalMcpServer(
      name: 'brave-search',
      command: 'npx',
      args: ['-y', '@brave/brave-search-mcp-server'],
      environment: {if (apiKey != null) 'BRAVE_API_KEY': apiKey},
    );
  }

  /// Tavily MCP server configuration.
  /// Requires TAVILY_API_KEY in environment.
  factory LocalMcpServer.tavily({String? apiKey}) {
    return LocalMcpServer(
      name: 'tavily',
      command: 'npx',
      args: ['-y', 'tavily-mcp@latest'],
      environment: {if (apiKey != null) 'TAVILY_API_KEY': apiKey},
    );
  }

  /// Fetch MCP server (official, Python-based via uvx).
  /// Fetches URLs and converts HTML to markdown.
  factory LocalMcpServer.fetch() {
    return LocalMcpServer(
      name: 'fetch',
      command: 'uvx',
      args: ['mcp-server-fetch'],
    );
  }
}

/// Configuration for a remote MCP server (HTTP transport).
class RemoteMcpServer extends McpServerConfig {
  final String name;
  final String url;
  final Map<String, String> headers;

  const RemoteMcpServer({
    required this.name,
    required this.url,
    this.headers = const {},
  });
}
