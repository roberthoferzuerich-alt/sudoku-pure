import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../models/multi_sudoku_models.dart';
import '../../providers/multi_game_provider.dart';
import '../../services/booklet_sync_service.dart';
import '../../services/multi_sudoku_engine.dart';
import '../../services/print_service.dart';
import '../../services/qr_codec.dart';
import 'spoiler_free_helper_screen.dart';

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
  static const String _savedBookletsKey = 'sudoku_pure_flutter_saved_booklets_v1';
  static const String _printCounterKey = 'sudoku_pure_flutter_print_counter_v1';

  final MultiSudokuEngine _engine = MultiSudokuEngine();
  final TextEditingController _titleCtrl =
      TextEditingController(text: 'Sudoku Pure – Rätselheft');
  final TextEditingController _searchCtrl = TextEditingController();

  String _source = 'multi';
  late int _overlaps;
  late String _difficulty;
  PrintPaperOption _paper = PrintPaperOption.a4Portrait;
  int _perPage = 1;
  int _count = 4;
  bool _includeQr = true;
  bool _includeCover = true;
  bool _includeSolutions = true;
  bool _saveOnPrint = true;
  bool _isPrinting = false;
  bool _remoteSynced = false;

  List<Map<String, dynamic>> _savedBooklets = [];

  @override
  void initState() {
    super.initState();
    _overlaps = widget.initialOverlaps;
    _difficulty = widget.initialDifficulty;
    _loadSavedBooklets();
    WidgetsBinding.instance.addPostFrameCallback((_) => _syncFromPi());
  }

  Future<void> _syncFromPi() async {
    final url = context.read<MultiGameProvider>().webAppUrl;
    final remote = await BookletSyncService.fetchBooklets(url);
    if (!mounted) return;
    if (remote != null) {
      setState(() {
        _savedBooklets = remote;
        _remoteSynced = true;
      });
      await _persistBooklets();
    } else {
      setState(() => _remoteSynced = false);
    }
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadSavedBooklets() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_savedBookletsKey);
    if (raw == null || raw.isEmpty) return;
    try {
      final decoded = jsonDecode(raw) as List<dynamic>;
      if (mounted) {
        setState(() {
          _savedBooklets =
              decoded.map((e) => Map<String, dynamic>.from(e as Map)).toList();
        });
      }
    } catch (_) {}
  }

  Future<void> _persistBooklets() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_savedBookletsKey, jsonEncode(_savedBooklets));
  }

  Future<String> _nextPrintNumber() async {
    final prefs = await SharedPreferences.getInstance();
    final next = (prefs.getInt(_printCounterKey) ?? 0) + 1;
    await prefs.setInt(_printCounterKey, next);
    return '#${next.toString().padLeft(3, '0')}';
  }

  Future<String> _saveBookletEntry(List<MultiSudokuGame> puzzles) async {
    final now = DateTime.now();
    final dateStr =
        '${now.day.toString().padLeft(2, '0')}.${now.month.toString().padLeft(2, '0')}.${now.year} ${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';

    final draft = <String, dynamic>{
      'id': 'bk_${now.millisecondsSinceEpoch}',
      'title': _titleCtrl.text.trim().isEmpty
          ? 'Sudoku Pure – Rätselheft'
          : _titleCtrl.text.trim(),
      'paper': _paper.name,
      'perPage': _perPage,
      'savedAt': dateStr,
      'difficulty': _difficulty,
      'count': puzzles.length,
      'overlaps': puzzles.first.overlaps,
      'mode': puzzles.first.mode,
      'codes': puzzles
          .map((g) => SudokuQrCodec.encodeGame(g, onlyGivens: true))
          .toList(),
    };

    final url = context.read<MultiGameProvider>().webAppUrl;
    final remoteSaved = await BookletSyncService.saveBooklet(url, draft);
    late final Map<String, dynamic> entry;
    if (remoteSaved != null) {
      entry = remoteSaved;
      _remoteSynced = true;
    } else {
      draft['printNo'] = await _nextPrintNumber();
      entry = draft;
      _remoteSynced = false;
    }

    if (mounted) {
      setState(() {
        _savedBooklets.removeWhere((b) => b['printNo'] == entry['printNo']);
        _savedBooklets.insert(0, entry);
        if (_savedBooklets.length > 50) {
          _savedBooklets = _savedBooklets.sublist(0, 50);
        }
      });
    }
    await _persistBooklets();
    return (entry['printNo'] as String?) ?? '';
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

      final String printNo = _saveOnPrint
          ? await _saveBookletEntry(puzzles)
          : await _nextPrintNumber();

      await PrintService.printBooklet(
        puzzles: puzzles,
        paper: _paper,
        perPage: _perPage,
        title: _titleCtrl.text,
        includeQr: _includeQr,
        includeCover: _includeCover,
        includeSolutions: _includeSolutions,
        onlyGivens: true,
        printNo: printNo,
      );
    } finally {
      if (mounted) setState(() => _isPrinting = false);
    }
  }

  Future<void> _reprintSaved(
    Map<String, dynamic> entry, {
    required bool withSolutions,
  }) async {
    setState(() => _isPrinting = true);
    try {
      final codes = (entry['codes'] as List<dynamic>).cast<String>();
      final puzzles = <MultiSudokuGame>[];
      for (final code in codes) {
        final dec = SudokuQrCodec.decodePayload(code);
        if (dec == null) continue;
        final g = _engine.buildGameFromGivens(
          dec.overlaps,
          dec.givensMap,
          difficulty: dec.difficulty,
        );
        if (g != null) puzzles.add(g);
      }
      if (puzzles.isEmpty) return;

      await PrintService.printBooklet(
        puzzles: puzzles,
        paper: _paper,
        perPage: _perPage,
        title: (entry['title'] as String?) ?? 'Sudoku Pure – Rätselheft',
        includeQr: _includeQr,
        includeCover: _includeCover,
        includeSolutions: withSolutions,
        onlyGivens: true,
        printNo: entry['printNo'] as String?,
      );
    } finally {
      if (mounted) setState(() => _isPrinting = false);
    }
  }

  void _openHelperForSaved(Map<String, dynamic> entry) {
    final codes = (entry['codes'] as List<dynamic>).cast<String>();
    final puzzles = <MultiSudokuGame>[];
    for (final code in codes) {
      final dec = SudokuQrCodec.decodePayload(code);
      if (dec == null) continue;
      final g = _engine.buildGameFromGivens(
        dec.overlaps,
        dec.givensMap,
        difficulty: dec.difficulty,
      );
      if (g != null) puzzles.add(g);
    }
    if (puzzles.isEmpty) return;

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => SpoilerFreeHelperScreen(
          title: (entry['title'] as String?) ?? 'Heft',
          printNo: (entry['printNo'] as String?) ?? '',
          puzzles: puzzles,
        ),
      ),
    );
  }

  Future<void> _deleteSaved(String id) async {
    final url = context.read<MultiGameProvider>().webAppUrl;
    setState(() {
      _savedBooklets.removeWhere((b) => b['id'] == id);
    });
    await _persistBooklets();
    await BookletSyncService.deleteBooklet(url, id);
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
                _overlaps >= 9
                    ? 'Sonderform: ${cfg.title} (${cfg.sudokuCount} Sudokus)'
                    : 'Verschachtelungen: $_overlaps (${cfg.sudokuCount} Sudokus – ${cfg.title})',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              Slider(
                value: _overlaps.toDouble(),
                min: 1,
                max: 13,
                divisions: 12,
                label: _overlaps >= 9 ? cfg.title : '$_overlaps',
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
            const SizedBox(height: 10),
            SwitchListTile(
              title: const Text('Heft für nochmaligen leeren Druck sichern'),
              subtitle: const Text('Speichert die generierten Rätsel lokal'),
              value: _saveOnPrint,
              onChanged: (v) => setState(() => _saveOnPrint = v),
            ),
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
            const SizedBox(height: 16),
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
            const SizedBox(height: 24),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Expanded(
                  child: Text(
                    '📚 Gesicherte Hefte',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                  ),
                ),
                Chip(
                  label: Text(
                    _remoteSynced ? '☁️ Pi-MySQL' : '💾 Lokal',
                    style: const TextStyle(fontSize: 11),
                  ),
                  visualDensity: VisualDensity.compact,
                ),
                IconButton(
                  tooltip: 'Mit Pi-MySQL synchronisieren',
                  icon: const Icon(Icons.sync, size: 20),
                  onPressed: _syncFromPi,
                ),
              ],
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _searchCtrl,
              decoration: const InputDecoration(
                hintText: 'Nach Druck-Nr. (#001) oder Titel suchen...',
                prefixIcon: Icon(Icons.search),
                border: OutlineInputBorder(),
                isDense: true,
              ),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 8),
            if (_savedBooklets.isEmpty)
              const Text(
                'Noch keine Hefte gesichert.',
                style: TextStyle(color: Colors.grey),
              )
            else
              ..._savedBooklets.where((entry) {
                final q = _searchCtrl.text.trim().toLowerCase();
                if (q.isEmpty) return true;
                final no = (entry['printNo'] as String? ?? '').toLowerCase();
                final t = (entry['title'] as String? ?? '').toLowerCase();
                return no.contains(q) || t.contains(q);
              }).map((entry) {
                final ov = entry['overlaps'] as int? ?? 0;
                final mode = entry['mode'] as String? ?? 'multi';
                final printNo = entry['printNo'] as String? ?? '';
                final typeText = mode == 'multi'
                    ? (ov == 9 ? '3×6 Heft' : '${ov}er Multi')
                    : '9×9 Klassisch';
                return Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: ListTile(
                    title: Text(
                      '${printNo.isNotEmpty ? '$printNo · ' : ''}${(entry['title'] as String?) ?? 'Heft'}',
                    ),
                    subtitle: Text(
                      '${entry['count']} Rätsel · $typeText · ${entry['difficulty']} · ${entry['savedAt']}',
                      style: const TextStyle(fontSize: 12),
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          tooltip: 'Anti-Spoiler-Helfer (einzelne Felder aufdecken)',
                          icon: const Icon(Icons.search, color: Colors.green),
                          onPressed: () => _openHelperForSaved(entry),
                        ),
                        IconButton(
                          tooltip: 'Erneut leer drucken (ohne Lösungen)',
                          icon: const Icon(Icons.print, color: Colors.blue),
                          onPressed: _isPrinting
                              ? null
                              : () => _reprintSaved(entry, withSolutions: false),
                        ),
                        IconButton(
                          tooltip: 'Mit Lösungen drucken',
                          icon: const Icon(Icons.key, color: Colors.teal),
                          onPressed: _isPrinting
                              ? null
                              : () => _reprintSaved(entry, withSolutions: true),
                        ),
                        IconButton(
                          tooltip: 'Löschen',
                          icon: const Icon(Icons.delete_outline, color: Colors.red),
                          onPressed: () => _deleteSaved(entry['id'] as String),
                        ),
                      ],
                    ),
                  ),
                );
              }),
          ],
        ),
      ),
    );
  }
}
