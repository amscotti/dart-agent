import 'package:nocterm/nocterm.dart';

import 'research_state.dart';
import 'worker_grid.dart';

/// View showing the final synthesized answer.
class SynthesisView extends StatefulComponent {
  final ResearchState state;
  final VoidCallback? onSave;

  const SynthesisView({super.key, required this.state, this.onSave});

  @override
  State<SynthesisView> createState() => _SynthesisViewState();
}

class _SynthesisViewState extends State<SynthesisView> {
  final ScrollController _scrollController = ScrollController();

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollBy(double delta) {
    final newOffset = (_scrollController.offset + delta).clamp(
      0.0,
      _scrollController.maxScrollExtent,
    );
    _scrollController.jumpTo(newOffset);
  }

  @override
  Component build(BuildContext context) {
    final state = component.state;

    return Focusable(
      focused: true,
      onKeyEvent: (event) {
        if (event.logicalKey == LogicalKey.arrowDown) {
          _scrollBy(3); // Scroll down 3 lines
          return true;
        }
        if (event.logicalKey == LogicalKey.arrowUp) {
          _scrollBy(-3); // Scroll up 3 lines
          return true;
        }
        if (event.logicalKey == LogicalKey.pageDown) {
          _scrollBy(10); // Scroll down 10 lines
          return true;
        }
        if (event.logicalKey == LogicalKey.pageUp) {
          _scrollBy(-10); // Scroll up 10 lines
          return true;
        }
        return false;
      },
      child: Column(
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
              'Query: ${state.query ?? ""}',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            ),
          ),
          SizedBox(height: 1),
          // Worker summary
          WorkerSummary(workers: state.workers),
          SizedBox(height: 1),
          // Divider
          Container(
            width: double.infinity,
            child: Center(
              child: Text(
                '─────────────── Final Answer ───────────────',
                style: TextStyle(color: Colors.cyan),
              ),
            ),
          ),
          SizedBox(height: 1),
          // Synthesis content (scrollable with keyboard support)
          Expanded(
            child: SingleChildScrollView(
              controller: _scrollController,
              child: Container(
                padding: EdgeInsets.symmetric(horizontal: 1),
                child: MarkdownText(
                  state.synthesis ?? 'No synthesis available.',
                ),
              ),
            ),
          ),
          SizedBox(height: 1),
          // Footer
          Container(
            width: double.infinity,
            padding: EdgeInsets.symmetric(horizontal: 1),
            decoration: BoxDecoration(
              border: BoxBorder(top: BorderSide(color: Colors.gray)),
            ),
            child: Text(
              "↑↓ scroll, 's' save, 'n' new search, 'q' quit",
              style: TextStyle(color: Colors.brightBlack),
            ),
          ),
        ],
      ),
    );
  }
}
