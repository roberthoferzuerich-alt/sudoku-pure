import 'dart:math';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../models/multi_sudoku_models.dart';
import '../../providers/multi_game_provider.dart';
import '../../services/multi_sudoku_engine.dart';
import 'multi_game_screen.dart';
import 'print_studio_screen.dart';

class MultiSudokuSetupScreen extends StatefulWidget {
  const MultiSudokuSetupScreen({super.key});

  @override
  State<MultiSudokuSetupScreen> createState() => _MultiSudokuSetupScreenState();
}

class _MultiSudokuSetupScreenState extends State<MultiSudokuSetupScreen> {
  int _overlaps = 4;
  String _difficulty = 'Mittel';

  @override
  Widget build(BuildContext context) {
    final cfg = MultiSudokuEngine.getLayoutConfig(_overlaps);
    final multiProvider = context.watch<MultiGameProvider>();

    return Scaffold(
      appBar: AppBar(title: const Text('Multi-Sudoku konfigurieren')),
      body: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Card(
              elevation: 2,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    Text(
                      _overlaps >= 9
                          ? '${cfg.title} · ${cfg.sudokuCount} Sudokus'
                          : '${cfg.overlaps} Verschachtelung${cfg.overlaps > 1 ? 'en' : ''} · ${cfg.sudokuCount} Sudokus',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Colors.blue.shade800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      cfg.title,
                      style: const TextStyle(color: Colors.grey),
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      height: 220,
                      width: 220,
                      child: CustomPaint(
                        painter: _MultiLayoutPreviewPainter(cfg),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '${cfg.rows}×${cfg.cols} Raster · ${cfg.totalCells} Felder · ${cfg.overlapCells} überlappende Felder',
                      style: const TextStyle(fontSize: 12, color: Colors.grey),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),
            const Text(
              'Verschachtelungen (Schieberegler):',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
            ),
            Slider(
              value: _overlaps.clamp(1, 8).toDouble(),
              min: 1,
              max: 8,
              divisions: 7,
              label: '${_overlaps.clamp(1, 8)}',
              onChanged: (v) => setState(() => _overlaps = v.round()),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: const [
                Text('1 (Zwilling)', style: TextStyle(fontSize: 11)),
                Text('4 (Samurai)', style: TextStyle(fontSize: 11)),
                Text('8 (9er Mega)', style: TextStyle(fontSize: 11)),
              ],
            ),
            const SizedBox(height: 14),
            const Text(
              'Oder Heft-Sonderform:',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: const [
                (9, '3×6 Heft'),
                (10, '6×3 Vertikal'),
                (11, '🦋 Schmetterling'),
                (12, '🌬️ Windmühle'),
                (13, '🌸 Blume'),
              ].map((item) {
                final selected = _overlaps == item.$1;
                return ChoiceChip(
                  label: Text(item.$2),
                  selected: selected,
                  onSelected: (_) => setState(() => _overlaps = item.$1),
                );
              }).toList(),
            ),
            const SizedBox(height: 20),
            const Text(
              'Schwierigkeit:',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: ['Einfach', 'Mittel', 'Schwer', 'Experte'].map((level) {
                final selected = _difficulty == level;
                return ChoiceChip(
                  label: Text(level),
                  selected: selected,
                  onSelected: (_) => setState(() => _difficulty = level),
                );
              }).toList(),
            ),
            const SizedBox(height: 24),
            if (multiProvider.hasActiveGame) ...[
              OutlinedButton.icon(
                onPressed: () {
                  multiProvider.startTimer();
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const MultiGameScreen()),
                  );
                },
                icon: const Icon(Icons.play_arrow),
                label: Text(
                  'Aktives Multi-Sudoku fortsetzen (${multiProvider.game?.title ?? ''})',
                ),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
              ),
              const SizedBox(height: 12),
            ],
            ElevatedButton.icon(
              onPressed: () {
                multiProvider.startNewMultiGame(
                  overlaps: _overlaps,
                  difficulty: _difficulty,
                );
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const MultiGameScreen()),
                );
              },
              icon: const Icon(Icons.grid_view_rounded, color: Colors.white),
              label: const Text(
                'Multi-Sudoku starten',
                style: TextStyle(color: Colors.white, fontSize: 16),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.blue.shade700,
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => PrintStudioScreen(
                      initialOverlaps: _overlaps,
                      initialDifficulty: _difficulty,
                    ),
                  ),
                );
              },
              icon: const Icon(Icons.print),
              label: const Text('Direkt als Heft drucken'),
              style: OutlinedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
            ),
          ],
        ),
      ),
      ),
    );
  }
}

class _MultiLayoutPreviewPainter extends CustomPainter {
  final MultiSudokuLayoutConfig config;
  _MultiLayoutPreviewPainter(this.config);

  @override
  void paint(Canvas canvas, Size size) {
    final cellSize = min(size.width / config.cols, size.height / config.rows);
    final ox = (size.width - config.cols * cellSize) / 2;
    final oy = (size.height - config.rows * cellSize) / 2;

    final normalFill = Paint()..color = Colors.white;
    final overlapFill = Paint()..color = Colors.blue.shade100;
    final thinStroke = Paint()
      ..color = Colors.grey.shade300
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.5;
    final outerStroke = Paint()
      ..color = Colors.blue.shade900
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6;

    for (final entry in config.cellSubgrids.entries) {
      final parts = entry.key.split(',');
      final r = int.parse(parts[0]);
      final c = int.parse(parts[1]);
      final rect = Rect.fromLTWH(
        ox + c * cellSize,
        oy + r * cellSize,
        cellSize,
        cellSize,
      );
      canvas.drawRect(rect, entry.value.length > 1 ? overlapFill : normalFill);
      canvas.drawRect(rect, thinStroke);
    }

    for (final sg in config.subgrids) {
      final rect = Rect.fromLTWH(
        ox + sg.colOffset * cellSize,
        oy + sg.rowOffset * cellSize,
        9 * cellSize,
        9 * cellSize,
      );
      canvas.drawRect(rect, outerStroke);
    }
  }

  @override
  bool shouldRepaint(covariant _MultiLayoutPreviewPainter oldDelegate) =>
      oldDelegate.config.overlaps != config.overlaps;
}
