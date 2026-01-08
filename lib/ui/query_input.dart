import 'package:nocterm/nocterm.dart';

/// Initial query input screen with centered search box (Google-style).
class QueryInputScreen extends StatelessComponent {
  final TextEditingController controller;
  final void Function(String query) onSubmit;

  const QueryInputScreen({
    super.key,
    required this.controller,
    required this.onSubmit,
  });

  @override
  Component build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          // Title
          Text(
            'Dart Agent',
            style: TextStyle(fontWeight: FontWeight.bold, color: Colors.cyan),
          ),
          SizedBox(height: 1),
          Text(
            'Multi-agent Research Assistant',
            style: TextStyle(color: Colors.gray),
          ),
          SizedBox(height: 2),
          // Search box - multi-line with text wrapping
          Container(
            width: 60,
            height: 5, // 3 lines of text + 2 for border
            decoration: BoxDecoration(
              border: BoxBorder.all(color: Colors.cyan),
            ),
            padding: EdgeInsets.symmetric(horizontal: 1),
            child: TextField(
              controller: controller,
              focused: true,
              maxLines: 3,
              onSubmitted: (text) {
                final query = text.trim();
                if (query.isNotEmpty) {
                  onSubmit(query);
                }
              },
              decoration: InputDecoration(hintText: 'Enter your question...'),
            ),
          ),
          SizedBox(height: 2),
          Text(
            'Press Enter to search',
            style: TextStyle(color: Colors.brightBlack),
          ),
          SizedBox(height: 1),
          Text(
            'Press Ctrl+C to quit',
            style: TextStyle(color: Colors.brightBlack),
          ),
        ],
      ),
    );
  }
}
