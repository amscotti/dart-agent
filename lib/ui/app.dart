import 'dart:async';
import 'dart:io';

import 'package:nocterm/nocterm.dart';

import '../supervisor_agent.dart';
import 'query_input.dart';
import 'research_state.dart';
import 'synthesis_view.dart';
import 'worker_grid.dart';

/// Main application component for the Dart Agent UI.
class AgentApp extends StatefulComponent {
  final SupervisorAgent supervisor;

  const AgentApp({super.key, required this.supervisor});

  @override
  State<AgentApp> createState() => _AgentAppState();
}

class _AgentAppState extends State<AgentApp> {
  final TextEditingController _queryController = TextEditingController();
  ResearchState _state = const ResearchState();
  StreamSubscription<SupervisorEvent>? _eventSubscription;

  @override
  void dispose() {
    _eventSubscription?.cancel();
    _queryController.dispose();
    super.dispose();
  }

  void _startResearch(String query) {
    setState(() {
      _state = ResearchState(
        phase: AppPhase.decomposing,
        query: query,
        statusMessage: 'Analyzing query...',
      );
    });

    // Start listening to supervisor events
    _eventSubscription?.cancel();
    _eventSubscription = component.supervisor
        .process(query)
        .listen(
          _handleEvent,
          onError: (error) {
            setState(() {
              _state = _state.copyWith(
                phase: AppPhase.error,
                errorMessage: error.toString(),
              );
            });
          },
          onDone: () {
            // Stream completed
          },
        );
  }

  void _handleEvent(SupervisorEvent event) {
    setState(() {
      switch (event) {
        case SupervisorThinking(:final message):
          _state = _state.copyWith(statusMessage: message);

        case SupervisorDecomposed(:final tasks):
          final workers = <WorkerState>[
            for (var i = 0; i < tasks.length; i++)
              WorkerState(index: i + 1, task: tasks[i]),
          ];
          _state = _state.copyWith(
            phase: AppPhase.researching,
            workers: workers,
            statusMessage: 'Spawning workers...',
          );

        case SupervisorWorkersSpawned(:final count):
          _state = _state.copyWith(
            statusMessage: 'Researching with $count workers...',
          );

        case WorkerToolCall(:final workerIndex, :final toolName, :final query):
          final workers = List<WorkerState>.from(_state.workers);
          final idx = workerIndex - 1;
          if (idx >= 0 && idx < workers.length) {
            workers[idx] = workers[idx].copyWith(
              status: WorkerStatus.searching,
              lastToolName: toolName,
              lastQuery: query,
            );
            _state = _state.copyWith(workers: workers);
          }

        case WorkerCompleted(:final workerIndex, task: _, result: _):
          final workers = List<WorkerState>.from(_state.workers);
          final idx = workerIndex - 1;
          if (idx >= 0 && idx < workers.length) {
            workers[idx] = workers[idx].copyWith(status: WorkerStatus.done);
            _state = _state.copyWith(
              workers: workers,
              statusMessage:
                  '${_state.completedCount + 1}/${workers.length} workers completed',
            );
          }

        case WorkerFailed(:final workerIndex, task: _, :final error):
          final workers = List<WorkerState>.from(_state.workers);
          final idx = workerIndex - 1;
          if (idx >= 0 && idx < workers.length) {
            workers[idx] = workers[idx].copyWith(
              status: WorkerStatus.failed,
              error: error,
            );
            _state = _state.copyWith(workers: workers);
          }

        case SupervisorComplete(:final synthesis):
          _state = _state.copyWith(
            phase: AppPhase.complete,
            synthesis: synthesis,
            statusMessage: 'Complete',
          );

        case SupervisorError(:final message):
          _state = _state.copyWith(
            phase: AppPhase.error,
            errorMessage: message,
          );
      }
    });
  }

  void _resetToInitial() {
    _eventSubscription?.cancel();
    _queryController.clear();
    setState(() {
      _state = const ResearchState();
    });
  }

  Future<void> _saveOutput() async {
    if (_state.synthesis == null) return;

    final now = DateTime.now();
    final timestamp =
        '${now.year}${now.month.toString().padLeft(2, '0')}${now.day.toString().padLeft(2, '0')}_${now.hour.toString().padLeft(2, '0')}${now.minute.toString().padLeft(2, '0')}${now.second.toString().padLeft(2, '0')}';
    final filename = 'output_$timestamp.md';

    final content =
        '''# Research Query
${_state.query ?? 'Unknown query'}

# Answer
${_state.synthesis}
''';

    await File(filename).writeAsString(content);
    setState(() {
      _state = _state.copyWith(statusMessage: 'Saved to $filename');
    });
  }

  @override
  Component build(BuildContext context) {
    return Focusable(
      focused: _state.phase != AppPhase.initial,
      onKeyEvent: (event) {
        if (event.logicalKey == LogicalKey.keyQ) {
          shutdownApp();
          return true;
        }
        if (event.logicalKey == LogicalKey.keyN &&
            (_state.phase == AppPhase.complete ||
                _state.phase == AppPhase.error)) {
          _resetToInitial();
          return true;
        }
        if (event.logicalKey == LogicalKey.keyS &&
            _state.phase == AppPhase.complete) {
          _saveOutput();
          return true;
        }
        return false;
      },
      child: Container(
        decoration: BoxDecoration(color: Color(0x1a1a2e)),
        child: switch (_state.phase) {
          AppPhase.initial => QueryInputScreen(
            controller: _queryController,
            onSubmit: _startResearch,
          ),
          AppPhase.decomposing ||
          AppPhase.researching ||
          AppPhase.synthesizing => _buildResearchingView(),
          AppPhase.complete => SynthesisView(state: _state),
          AppPhase.error => _buildErrorView(),
        },
      ),
    );
  }

  Component _buildResearchingView() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Query header
        Container(
          width: double.infinity,
          padding: EdgeInsets.symmetric(horizontal: 1, vertical: 0),
          decoration: BoxDecoration(
            border: BoxBorder(bottom: BorderSide(color: Colors.gray)),
          ),
          child: Text(
            'Query: ${_state.query ?? ""}',
            style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white),
          ),
        ),
        SizedBox(height: 1),
        // Status message
        Container(
          padding: EdgeInsets.symmetric(horizontal: 1),
          child: Row(
            children: [
              Text('◉ ', style: TextStyle(color: Colors.yellow)),
              Text(
                _state.statusMessage ?? 'Processing...',
                style: TextStyle(color: Colors.cyan),
              ),
            ],
          ),
        ),
        SizedBox(height: 1),
        // Worker grid
        Expanded(
          child: Container(
            padding: EdgeInsets.symmetric(horizontal: 1),
            child: WorkerGrid(workers: _state.workers),
          ),
        ),
        // Footer
        Container(
          width: double.infinity,
          padding: EdgeInsets.symmetric(horizontal: 1),
          decoration: BoxDecoration(
            border: BoxBorder(top: BorderSide(color: Colors.gray)),
          ),
          child: Text(
            "Press 'q' to quit",
            style: TextStyle(color: Colors.brightBlack),
          ),
        ),
      ],
    );
  }

  Component _buildErrorView() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            '✗ Error',
            style: TextStyle(fontWeight: FontWeight.bold, color: Colors.red),
          ),
          SizedBox(height: 1),
          Text(
            _state.errorMessage ?? 'An unknown error occurred',
            style: TextStyle(color: Colors.red),
          ),
          SizedBox(height: 2),
          Text(
            "Press 'n' for new search, 'q' to quit",
            style: TextStyle(color: Colors.brightBlack),
          ),
        ],
      ),
    );
  }
}
