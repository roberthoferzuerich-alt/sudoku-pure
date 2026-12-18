import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:provider/provider.dart';
import '../../providers/multi_game_provider.dart';
import 'multi_game_screen.dart';

class DocsScreen extends StatelessWidget {
  final String title;
  final String assetPath;
  final bool showCoursePracticeBar;

  const DocsScreen({
    super.key,
    required this.title,
    required this.assetPath,
    this.showCoursePracticeBar = false,
  });

  factory DocsScreen.manual() => const DocsScreen(
        title: 'Benutzerhandbuch',
        assetPath: 'assets/docs/benutzerhandbuch.md',
        showCoursePracticeBar: false,
      );

  factory DocsScreen.course() => const DocsScreen(
        title: 'Multi-Sudoku-Lehrgang',
        assetPath: 'assets/docs/multi_sudoku_lehrgang.md',
        showCoursePracticeBar: true,
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: Column(
        children: [
          Expanded(
            child: FutureBuilder<String>(
              future: rootBundle.loadString(assetPath),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snapshot.hasError) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Text('Dokument konnte nicht geladen werden: ${snapshot.error}'),
                    ),
                  );
                }
                return Markdown(
                  data: snapshot.data ?? '',
                  padding: const EdgeInsets.all(18),
                  styleSheet: MarkdownStyleSheet(
                    h1: TextStyle(
                      color: Colors.blue.shade900,
                      fontWeight: FontWeight.bold,
                      fontSize: 22,
                    ),
                    h2: TextStyle(
                      color: Colors.blue.shade700,
                      fontWeight: FontWeight.bold,
                      fontSize: 18,
                    ),
                    p: const TextStyle(fontSize: 15, height: 1.5),
                  ),
                );
              },
            ),
          ),
          if (showCoursePracticeBar)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surfaceContainerHighest,
                border: Border(
                  top: BorderSide(color: Colors.grey.shade300),
                ),
              ),
              child: SafeArea(
                top: false,
                child: Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  alignment: WrapAlignment.center,
                  children: [
                    _practiceChip(context, 'Übung: Zwilling', 1, 'Einfach'),
                    _practiceChip(context, 'Übung: Samurai', 4, 'Mittel'),
                    _practiceChip(context, 'Meister: 9er Mega', 8, 'Mittel'),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _practiceChip(
    BuildContext context,
    String label,
    int overlaps,
    String difficulty,
  ) {
    return ElevatedButton.icon(
      onPressed: () {
        context.read<MultiGameProvider>().startNewMultiGame(
              overlaps: overlaps,
              difficulty: difficulty,
            );
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const MultiGameScreen()),
        );
      },
      icon: const Icon(Icons.play_arrow, size: 16),
      label: Text(label, style: const TextStyle(fontSize: 12)),
      style: ElevatedButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      ),
    );
  }
}
