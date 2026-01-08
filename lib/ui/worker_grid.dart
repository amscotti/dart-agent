import 'package:nocterm/nocterm.dart';

import 'research_state.dart';
import 'worker_card.dart';

/// Grid of worker cards that auto-fits to terminal width.
class WorkerGrid extends StatelessComponent {
  final List<WorkerState> workers;
  final int cardWidth;
  final int cardSpacing;

  const WorkerGrid({
    super.key,
    required this.workers,
    this.cardWidth = 28,
    this.cardSpacing = 1,
  });

  @override
  Component build(BuildContext context) {
    if (workers.isEmpty) {
      return Center(
        child: Text('No workers yet...', style: TextStyle(color: Colors.gray)),
      );
    }

    // Build rows of cards using LayoutBuilder to get available width
    return LayoutBuilder(
      builder: (context, constraints) {
        final availableWidth = constraints.maxWidth;
        final cardTotalWidth = cardWidth + cardSpacing;
        final columns = (availableWidth / cardTotalWidth).floor().clamp(1, 6);

        final rows = <Component>[];
        for (var i = 0; i < workers.length; i += columns) {
          final rowWorkers = workers.skip(i).take(columns).toList();
          rows.add(
            Row(
              children: [
                for (var j = 0; j < rowWorkers.length; j++) ...[
                  WorkerCard(worker: rowWorkers[j], cardWidth: cardWidth),
                  if (j < rowWorkers.length - 1)
                    SizedBox(width: cardSpacing.toDouble()),
                ],
              ],
            ),
          );
          if (i + columns < workers.length) {
            rows.add(SizedBox(height: 1));
          }
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: rows,
        );
      },
    );
  }
}

/// Summary bar showing worker completion status.
class WorkerSummary extends StatelessComponent {
  final List<WorkerState> workers;

  const WorkerSummary({super.key, required this.workers});

  @override
  Component build(BuildContext context) {
    if (workers.isEmpty) return Text('');

    final doneCount = workers
        .where((w) => w.status == WorkerStatus.done)
        .length;
    final failedCount = workers
        .where((w) => w.status == WorkerStatus.failed)
        .length;
    final total = workers.length;

    return Row(
      children: [
        Text('Workers: ', style: TextStyle(color: Colors.gray)),
        // Color-coded status icons
        for (final w in workers)
          Text(
            switch (w.status) {
              WorkerStatus.pending => '○',
              WorkerStatus.searching => '◉',
              WorkerStatus.done => '✓',
              WorkerStatus.failed => '✗',
            },
            style: TextStyle(
              color: switch (w.status) {
                WorkerStatus.pending => Colors.gray,
                WorkerStatus.searching => Colors.yellow,
                WorkerStatus.done => Colors.green,
                WorkerStatus.failed => Colors.red,
              },
            ),
          ),
        Text(' ', style: TextStyle(color: Colors.gray)),
        Text(
          '($doneCount/$total completed${failedCount > 0 ? ', $failedCount failed' : ''})',
          style: TextStyle(color: Colors.gray),
        ),
      ],
    );
  }
}
