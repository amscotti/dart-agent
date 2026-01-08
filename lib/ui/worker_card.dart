import 'dart:async';

import 'package:nocterm/nocterm.dart';

import 'research_state.dart';

/// A card displaying a single worker's status.
class WorkerCard extends StatefulComponent {
  final WorkerState worker;
  final int cardWidth;

  const WorkerCard({super.key, required this.worker, this.cardWidth = 28});

  @override
  State<WorkerCard> createState() => _WorkerCardState();
}

class _WorkerCardState extends State<WorkerCard> {
  Timer? _animationTimer;
  int _animationFrame = 0;

  @override
  void initState() {
    super.initState();
    _startAnimationIfNeeded();
  }

  @override
  void didUpdateComponent(WorkerCard oldComponent) {
    super.didUpdateComponent(oldComponent);
    _startAnimationIfNeeded();
  }

  void _startAnimationIfNeeded() {
    if (component.worker.status == WorkerStatus.searching) {
      _animationTimer ??= Timer.periodic(
        const Duration(milliseconds: 300),
        (_) => setState(() => _animationFrame = (_animationFrame + 1) % 5),
      );
    } else {
      _animationTimer?.cancel();
      _animationTimer = null;
      _animationFrame = 0;
    }
  }

  @override
  void dispose() {
    _animationTimer?.cancel();
    super.dispose();
  }

  String _getAnimatedDots() {
    // Create a 5-dot animation where one dot "pulses" through
    const filled = '●';
    const empty = '○';
    final dots = List.generate(5, (i) => i == _animationFrame ? filled : empty);
    return dots.join(' ');
  }

  @override
  Component build(BuildContext context) {
    final worker = component.worker;
    final cardWidth = component.cardWidth;
    final statusIcon = switch (worker.status) {
      WorkerStatus.pending => '○',
      WorkerStatus.searching => '◉',
      WorkerStatus.done => '✓',
      WorkerStatus.failed => '✗',
    };

    final statusColor = switch (worker.status) {
      WorkerStatus.pending => Colors.gray,
      WorkerStatus.searching => Colors.yellow,
      WorkerStatus.done => Colors.green,
      WorkerStatus.failed => Colors.red,
    };

    final borderColor = switch (worker.status) {
      WorkerStatus.pending => Colors.gray,
      WorkerStatus.searching => Colors.cyan,
      WorkerStatus.done => Colors.green,
      WorkerStatus.failed => Colors.red,
    };

    // Simple status text - animated dots when searching
    final statusText = switch (worker.status) {
      WorkerStatus.pending => 'Waiting...',
      WorkerStatus.searching => _getAnimatedDots(),
      WorkerStatus.done => 'Complete',
      WorkerStatus.failed => worker.error ?? 'Failed',
    };

    final statusTextColor = switch (worker.status) {
      WorkerStatus.pending => Colors.gray,
      WorkerStatus.searching => Colors.cyan,
      WorkerStatus.done => Colors.green,
      WorkerStatus.failed => Colors.red,
    };

    return Container(
      width: cardWidth.toDouble(),
      decoration: BoxDecoration(border: BoxBorder.all(color: borderColor)),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Line 1: Task text (truncated)
          Text(
            worker.shortTask,
            style: TextStyle(color: Colors.white),
            overflow: TextOverflow.ellipsis,
          ),
          // Line 2: Status with icon
          Row(
            children: [
              Text(statusIcon, style: TextStyle(color: statusColor)),
              Text(' $statusText', style: TextStyle(color: statusTextColor)),
            ],
          ),
        ],
      ),
    );
  }
}
