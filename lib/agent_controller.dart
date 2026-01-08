import 'dart:async';
import 'dart:isolate';

import 'agent_isolate.dart';

export 'agent_isolate.dart'
    show
        AgentConfig,
        AgentResponse,
        Reply,
        Error,
        Progress,
        BatchComplete,
        ToolCall;

/// Controller for managing an agent running in a separate isolate.
///
/// Use [AgentController.spawn] to create a new agent isolate.
class AgentController {
  final Isolate _isolate;
  SendPort _sendPort;
  final ReceivePort _receivePort;
  final StreamController<AgentResponse> _responseController =
      StreamController<AgentResponse>.broadcast();

  bool _isShutdown = false;

  AgentController._(this._isolate, this._sendPort, this._receivePort);

  /// Spawn a new agent isolate with the given configuration.
  static Future<AgentController> spawn(AgentConfig config) async {
    final receivePort = ReceivePort();
    final readyCompleter = Completer<SendPort>();

    final isolate = await Isolate.spawn(agentIsolateEntryPoint, [
      receivePort.sendPort,
      config,
    ]);

    // Create controller with placeholder SendPort (will be updated when Ready)
    final controller = AgentController._(
      isolate,
      receivePort.sendPort,
      receivePort,
    );

    // Single listener that handles all messages
    receivePort.listen((message) {
      if (message is AgentResponse) {
        if (message is Ready && !readyCompleter.isCompleted) {
          // Update the SendPort to the agent's port
          controller._sendPort = message.sendPort;
          readyCompleter.complete(message.sendPort);
        }
        controller._responseController.add(message);
        if (message is ShutdownComplete) {
          controller._cleanup();
        }
      }
    });

    // Wait for the agent to be ready with timeout
    try {
      await readyCompleter.future.timeout(
        const Duration(seconds: 60),
        onTimeout: () {
          isolate.kill(priority: Isolate.immediate);
          throw TimeoutException(
            'Isolate failed to become ready within 60 seconds',
          );
        },
      );
    } catch (e) {
      // Clean up on failure
      receivePort.close();
      isolate.kill(priority: Isolate.immediate);
      rethrow;
    }

    return controller;
  }

  /// Stream of responses from the agent.
  Stream<AgentResponse> get responses => _responseController.stream;

  /// Send a message to the agent and wait for the reply.
  Future<AgentResponse> send(String message) async {
    if (_isShutdown) {
      throw StateError('Agent has been shut down');
    }

    _sendPort.send(SendMessage(message));

    return await _responseController.stream.firstWhere(
      (response) => response is Reply || response is Error,
    );
  }

  /// Send a message without waiting for a response.
  void sendAsync(String message) {
    if (_isShutdown) {
      throw StateError('Agent has been shut down');
    }
    _sendPort.send(SendMessage(message));
  }

  /// Process a list of items with the given task prompt.
  /// Returns a stream of Progress updates, ending with BatchComplete.
  Stream<AgentResponse> processItems({
    required String taskPrompt,
    required List<String> items,
  }) {
    if (_isShutdown) {
      throw StateError('Agent has been shut down');
    }

    _sendPort.send(ProcessItems(taskPrompt: taskPrompt, items: items));

    // Return a filtered stream of just Progress and BatchComplete
    return _responseController.stream.where(
      (r) => r is Progress || r is BatchComplete,
    );
  }

  /// Wait for batch processing to complete.
  Future<BatchComplete> waitForBatchComplete() async {
    return await _responseController.stream.firstWhere(
          (r) => r is BatchComplete,
        )
        as BatchComplete;
  }

  /// Shutdown the agent isolate.
  Future<void> shutdown() async {
    if (_isShutdown) return;

    _sendPort.send(const Shutdown());

    await _responseController.stream.firstWhere(
      (response) => response is ShutdownComplete,
    );
  }

  void _cleanup() {
    _isShutdown = true;
    _receivePort.close();
    _responseController.close();
    _isolate.kill();
  }
}
