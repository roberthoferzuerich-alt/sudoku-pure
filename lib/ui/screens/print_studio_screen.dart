import 'package:flutter/material.dart';
import '../../models/multi_sudoku_models.dart';
import '../../services/multi_sudoku_engine.dart';
import '../../services/print_service.dart';

class PrintStudioScreen extends StatefulWidget {
  final int initialOverlaps;
  final String initialDifficulty;

  const PrintStudioScreen({
    super.key,
    this.initialOverlaps = 4,
    this.initialDifficulty = 'Mittel',
  });

  @override
  State<PrintStudioScreen> createState() => _PrintStudioScreenState();
}

class _PrintStudioScreenState extends State<PrintStudioScreen> {
  final MultiSudokuEngine _engine = MultiSudokuEngine();
  final TextEditingController _titleCtrl =
      TextEditingController(text: 'Sudoku Pure – Rätselheft');

  String _source = 'multi'; // 'classic' oder 'multi'
  late int _overlaps;
  late String _difficulty;
  PrintPaperOption _paper = PrintPaperOption.a4Portrait;
  int _perPage = 1;
  int _count = 4;
  bool _includeQr = true;
  bool _includeCover = true;
  bool _includeSolutions = true;
  bool _isPrinting = false;

  @override
  void initState() {
    super.initState();
    _overlaps = widget.initialOverlaps;
    _difficulty = widget.initialDifficulty;
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    super.dispose();
  }

  Future<void> _startPrint() async {
    setState(() => _isPrinting = true);
    try {
      final puzzles = <MultiSudokuGame>[];
      const diffs = ['Einfach', 'Mittel', 'Schwer', 'Experte'];
      for (int i = 0; i < _count; i++) {
        final diff = _difficulty == 'Gemischt' ? diffs[i % 4] : _difficulty;
        puzzles.add(
          _engine.generateMultiSudoku(
            overlaps: _source == 'classic' ? 0 : _overlaps,
            difficulty: diff,
          ),
        );
      }

      await PrintService.printBooklet(
        puzzles: puzzles,
        paper: _paper,
        perPage: _perPage,
        title: _titleCtrl.text,
        includeQr: _includeQr,
        includeCover: _includeCover,
        includeSolutions: _includeSolutions,
        onlyGivens: true,
      );
    } finally {
      if (mounted) setState(() => _isPrinting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cfg = MultiSudokuEngine.getLayoutConfig(_overlaps);

    return Scaffold(
      appBar: AppBar(title: const Text('Druckstudio & Heft-Generator')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            DropdownButtonFormField<String>(
              initialValue: _source,
              decoration: const InputDecoration(
                labelText: 'Rätsel-Typ',
                border: OutlineInputBorder(),
              ),
              items: const [
                DropdownMenuItem(
                  value: 'multi',
                  child: Text('Multi-Sudoku-Heft (verschachtelt)'),
                ),
                DropdownMenuItem(
                  value: 'classic',
                  child: Text('Klassische 9×9-Sudokus'),
                ),
              ],
              onChanged: (v) => setState(() => _source = v ?? 'multi'),
            ),
            if (_source == 'multi') ...[
              const SizedBox(height: 16),
              Text(
                _overlaps == 9
                    ? 'Layout: Heft-Variante 3×6 (2 Sudokus, 15×12)'
                    : 'Verschachtelungen: $_overlaps (${cfg.sudokuCount} Sudokus – ${cfg.title})',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              Slider(
                value: _overlaps.toDouble(),
                min: 1,
                max: 9,
                divisions: 8,
                label: _overlaps == 9 ? '3×6 Heft' : '$_overlaps',
                onChanged: (v) => setState(() => _overlaps = v.round()),
              ),
            ],
            const SizedBox(height: 14),
            DropdownButtonFormField<PrintPaperOption>(
              initialValue: _paper,
              decoration: const InputDecoration(
                labelText: 'Papierformat',
                border: OutlineInputBorder(),
              ),
              items: PrintPaperOption.values
                  .map(
                    (p) => DropdownMenuItem(value: p, child: Text(p.label)),
                  )
                  .toList(),
              onChanged: (v) =>
                  setState(() => _paper = v ?? PrintPaperOption.a4Portrait),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<int>(
                    initialValue: _perPage,
                    decoration: const InputDecoration(
                      labelText: 'Rätsel pro Seite',
                      border: OutlineInputBorder(),
                    ),
                    items: const [
                      DropdownMenuItem(value: 1, child: Text('1 (Großdruck)')),
                      DropdownMenuItem(value: 2, child: Text('2 pro Seite')),
                      DropdownMenuItem(value: 4, child: Text('4 pro Seite')),
                    ],
                    onChanged: (v) => setState(() => _perPage = v ?? 1),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: DropdownButtonFormField<int>(
                    initialValue: _count,
                    decoration: const InputDecoration(
                      labelText: 'Anzahl Rätsel',
                      border: OutlineInputBorder(),
                    ),
                    items: [1, 2, 4, 6, 8, 12]
                        .map(
                          (c) => DropdownMenuItem(value: c, child: Text('$c')),
                        )
                        .toList(),
                    onChanged: (v) => setState(() => _count = v ?? 4),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            DropdownButtonFormField<String>(
              initialValue: _difficulty,
              decoration: const InputDecoration(
                labelText: 'Schwierigkeit',
                border: OutlineInputBorder(),
              ),
              items: const [
                DropdownMenuItem(value: 'Einfach', child: Text('Einfach')),
                DropdownMenuItem(value: 'Mittel', child: Text('Mittel')),
                DropdownMenuItem(value: 'Schwer', child: Text('Schwer')),
                DropdownMenuItem(value: 'Experte', child: Text('Experte')),
                DropdownMenuItem(
                  value: 'Gemischt',
                  child: Text('Gemischt (ansteigend)'),
                ),
              ],
              onChanged: (v) => setState(() => _difficulty = v ?? 'Mittel'),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _titleCtrl,
              decoration: const InputDecoration(
                labelText: 'Heft-Titel',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            SwitchListTile(
              title: const Text('QR-Code pro leerem Rätsel drucken'),
              subtitle: const Text('Zum schnellen Einscannen in Flutter & Web'),
              value: _includeQr,
              onChanged: (v) => setState(() => _includeQr = v),
            ),
            SwitchListTile(
              title: const Text('Deckblatt hinzufügen'),
              value: _includeCover,
              onChanged: (v) => setState(() => _includeCover = v),
            ),
            SwitchListTile(
              title: const Text('Lösungsseiten am Ende anhängen'),
              value: _includeSolutions,
              onChanged: (v) => setState(() => _includeSolutions = v),
            ),
            const SizedBox(height: 20),
            ElevatedButton.icon(
              onPressed: _isPrinting ? null : _startPrint,
              icon: _isPrinting
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.print, color: Colors.white),
              label: Text(
                _isPrinting
                    ? 'Erstelle Druck-PDF...'
                    : 'Drucken / Als PDF speichern',
                style: const TextStyle(color: Colors.white, fontSize: 16),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.blue.shade700,
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
