import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/multi_sudoku_models.dart';
import '../services/multi_sudoku_engine.dart';

class MultiGameProvider extends ChangeNotifier {
  static const String _activeKey = 'sudoku_pure_flutter_multi_active_v1';
  static const String _multiWinsKey = 'sudoku_pure_flutter_multi_wins_v1';
  static const String _webUrlKey = 'sudoku_pure_flutter_webapp_url_v1';

  final MultiSudokuEngine _engine = MultiSudokuEngine();

  MultiSudokuGame? _game;
  String? _selectedKey;
  int _errors = 0;
  int _maxErrors = 5;
  int _secondsElapsed = 0;
  int _score = 0;
  bool _isGameOver = false;
  bool _isWon = false;
  bool _isNotesMode = false;
  int _multiWins = 0;
  String _webAppUrl = 'https://rhz.internet-box.ch:8085';

  final List<Map<String, MultiSudokuCell>> _history = [];
  Set<String> _celebratingKeys = <String>{};
  Timer? _timer;

  MultiGameProvider() {
    _loadPrefs();
  }

  MultiSudokuGame? get game => _game;
  String? get selectedKey => _selectedKey;
  int get errors => _errors;
  int get maxErrors => _maxErrors;
  int get secondsElapsed => _secondsElapsed;
  int get score => _score;
  bool get isGameOver => _isGameOver;
  bool get isWon => _isWon;
  bool get isNotesMode => _isNotesMode;
  int get multiWins => _multiWins;
  String get webAppUrl => _webAppUrl;
  Set<String> get celebratingKeys => _celebratingKeys;
  bool get hasActiveGame => _game != null && !_isGameOver;

  String get formattedTime {
    final m = (_secondsElapsed ~/ 60).toString().padLeft(2, '0');
    final s = (_secondsElapsed % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  Future<void> _loadPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    _multiWins = prefs.getInt(_multiWinsKey) ?? 0;
    _webAppUrl =
        prefs.getString(_webUrlKey) ?? 'https://rhz.internet-box.ch:8085';

    final raw = prefs.getString(_activeKey);
    if (raw != null && raw.isNotEmpty) {
      try {
        final data = jsonDecode(raw) as Map<String, dynamic>;
        _game = MultiSudokuGame.fromJson(data['game'] as Map<String, dynamic>);
        _errors = (data['errors'] as int?) ?? 0;
        _maxErrors = (data['maxErrors'] as int?) ?? 5;
        _secondsElapsed = (data['secondsElapsed'] as int?) ?? 0;
        _score = (data['score'] as int?) ?? 0;
        _isGameOver = (data['isGameOver'] as bool?) ?? false;
        _isWon = (data['isWon'] as bool?) ?? false;
      } catch (_) {}
    }
    notifyListeners();
  }

  Future<void> setWebAppUrl(String url) async {
    final trimmed = url.trim();
    if (trimmed.isEmpty) return;
    _webAppUrl = trimmed;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_webUrlKey, _webAppUrl);
    notifyListeners();
  }

  Future<void> _persist() async {
    if (_game == null) return;
    final prefs = await SharedPreferences.getInstance();
    final payload = jsonEncode({
      'game': _game!.toJson(),
      'errors': _errors,
      'maxErrors': _maxErrors,
      'secondsElapsed': _secondsElapsed,
      'score': _score,
      'isGameOver': _isGameOver,
      'isWon': _isWon,
    });
    await prefs.setString(_activeKey, payload);
  }

  void startTimer() {
    _timer?.cancel();
    if (_isGameOver || _game == null) return;
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (_isGameOver) return;
      _secondsElapsed++;
      notifyListeners();
      if (_secondsElapsed % 10 == 0) _persist();
    });
  }

  void pauseTimer() {
    _timer?.cancel();
    _persist();
  }

  void startNewMultiGame({int overlaps = 4, String difficulty = 'Mittel'}) {
    final newGame = _engine.generateMultiSudoku(
      overlaps: overlaps,
      difficulty: difficulty,
    );
    loadGame(newGame);
  }

  void loadGame(MultiSudokuGame newGame) {
    _timer?.cancel();
    _game = newGame;
    _selectedKey = null;
    _errors = 0;
    _maxErrors = newGame.mode == 'multi' ? 5 : 3;
    _secondsElapsed = 0;
    _score = 0;
    _isGameOver = false;
    _isWon = false;
    _isNotesMode = false;
    _history.clear();
    _celebratingKeys = <String>{};
    _persist();
    startTimer();
    notifyListeners();
  }

  void selectCell(String key) {
    _selectedKey = key;
    notifyListeners();
  }

  void toggleNotesMode() {
    _isNotesMode = !_isNotesMode;
    notifyListeners();
  }

  List<String> getPeerKeys(String key) {
    final g = _game;
    if (g == null) return [];
    final cell = g.cells[key];
    if (cell == null) return [];

    final peers = <String>{};
    for (final sgId in cell.subgrids) {
      final sg = g.subgrids[sgId];
      final lr = cell.row - sg.rowOffset;
      final lc = cell.col - sg.colOffset;
      final br = (lr ~/ 3) * 3;
      final bc = (lc ~/ 3) * 3;
      for (int i = 0; i < 9; i++) {
        peers.add('${sg.rowOffset + lr},${sg.colOffset + i}');
        peers.add('${sg.rowOffset + i},${sg.colOffset + lc}');
        peers.add(
          '${sg.rowOffset + br + (i ~/ 3)},${sg.colOffset + bc + (i % 3)}',
        );
      }
    }
    peers.remove(key);
    return peers.toList();
  }

  void _saveHistory() {
    final g = _game;
    if (g == null) return;
    _history.add(g.cells.map((k, v) => MapEntry(k, v.copy())));
    if (_history.length > 20) _history.removeAt(0);
  }

  void undo() {
    if (_isGameOver || _history.isEmpty || _game == null) return;
    final prev = _history.removeLast();
    _game!.cells
      ..clear()
      ..addAll(prev);
    _persist();
    notifyListeners();
  }

  void _updateScore() {
    final g = _game;
    if (g == null) return;
    double mult = 1.0;
    if (g.difficulty == 'Mittel') mult = 1.5;
    if (g.difficulty == 'Schwer') mult = 2.5;
    if (g.difficulty == 'Experte') mult = 3.5;
    if (g.mode == 'multi') mult *= (1 + g.overlaps * 0.15);

    final timeBonus = (1000 - (_secondsElapsed ~/ 2)).clamp(0, 500);
    final penalty = _errors * 100;
    final correctCells = g.cells.values
        .where((c) => !c.isLocked && c.userValue == c.actualValue)
        .length;
    _score = ((correctCells * 50 * mult) + timeBonus - penalty).round();
    if (_score < 0) _score = 0;
  }

  void setNumber(int value) {
    final g = _game;
    if (g == null || _selectedKey == null || _isGameOver) return;
    final cell = g.cells[_selectedKey!];
    if (cell == null || cell.isLocked) return;

    _saveHistory();

    if (_isNotesMode && value != 0) {
      cell.userValue = null;
      if (cell.notes.contains(value)) {
        cell.notes.remove(value);
      } else {
        cell.notes.add(value);
        cell.notes.sort();
      }
    } else {
      if (value != 0 && value != cell.actualValue) {
        _errors++;
        if (_errors >= _maxErrors) {
          _isGameOver = true;
          _isWon = false;
          _timer?.cancel();
        }
      }

      cell.userValue = value == 0 ? null : value;
      if (value != 0) cell.notes.clear();

      if (cell.userValue == cell.actualValue) {
        for (final pk in getPeerKeys(_selectedKey!)) {
          g.cells[pk]?.notes.remove(value);
        }
        _checkAreaCompletion(_selectedKey!);
        _updateScore();
      }
    }

    if (g.cells.values.every((c) => c.isSolved)) {
      _isGameOver = true;
      _isWon = true;
      _timer?.cancel();
      _updateScore();
      _recordWin();
    }

    _persist();
    notifyListeners();
  }

  Future<void> _recordWin() async {
    _multiWins++;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_multiWinsKey, _multiWins);
    await prefs.remove(_activeKey);
    notifyListeners();
  }

  void fillAllPossibleNotes() {
    final g = _game;
    if (g == null || _isGameOver) return;
    _saveHistory();

    for (final entry in g.cells.entries) {
      final cell = entry.value;
      if (cell.isLocked || cell.userValue != null) continue;
      final used = <int>{};
      for (final pk in getPeerKeys(entry.key)) {
        final p = g.cells[pk];
        if (p == null) continue;
        final v = p.isLocked ? p.actualValue : p.userValue;
        if (v != null) used.add(v);
      }
      cell.notes = [
        for (int n = 1; n <= 9; n++)
          if (!used.contains(n)) n,
      ];
    }

    _persist();
    notifyListeners();
  }

  void giveHint() {
    final g = _game;
    if (g == null || _isGameOver) return;
    String? target = _selectedKey;
    if (target == null || (g.cells[target]?.isSolved ?? true)) {
      for (final entry in g.cells.entries) {
        if (!entry.value.isSolved) {
          target = entry.key;
          break;
        }
      }
    }
    if (target == null) return;
    _selectedKey = target;
    final prevNotes = _isNotesMode;
    _isNotesMode = false;
    setNumber(g.cells[target]!.actualValue);
    _isNotesMode = prevNotes;
    notifyListeners();
  }

  int getRemainingCount(int num) {
    final g = _game;
    if (g == null) return 0;
    int needed = 0;
    int placed = 0;
    for (final c in g.cells.values) {
      if (c.actualValue == num) {
        needed++;
        if (c.isLocked || c.userValue == num) placed++;
      }
    }
    return (needed - placed).clamp(0, needed);
  }

  void _checkAreaCompletion(String key) {
    final g = _game;
    if (g == null) return;
    final cell = g.cells[key];
    if (cell == null) return;

    final completed = <String>{};
    for (final sgId in cell.subgrids) {
      final sg = g.subgrids[sgId];
      final lr = cell.row - sg.rowOffset;
      final lc = cell.col - sg.colOffset;

      final rowKeys = List.generate(
        9,
        (i) => '${sg.rowOffset + lr},${sg.colOffset + i}',
      );
      if (rowKeys.every((k) => g.cells[k]?.isSolved ?? false)) {
        completed.addAll(rowKeys);
      }

      final colKeys = List.generate(
        9,
        (i) => '${sg.rowOffset + i},${sg.colOffset + lc}',
      );
      if (colKeys.every((k) => g.cells[k]?.isSolved ?? false)) {
        completed.addAll(colKeys);
      }

      final br = (lr ~/ 3) * 3;
      final bc = (lc ~/ 3) * 3;
      final boxKeys = <String>[];
      for (int r = 0; r < 3; r++) {
        for (int c = 0; c < 3; c++) {
          boxKeys.add('${sg.rowOffset + br + r},${sg.colOffset + bc + c}');
        }
      }
      if (boxKeys.every((k) => g.cells[k]?.isSolved ?? false)) {
        completed.addAll(boxKeys);
      }
    }

    if (completed.isNotEmpty) {
      _triggerWave(completed.toList());
    }
  }

  Future<void> _triggerWave(List<String> keys) async {
    for (final k in keys) {
      _celebratingKeys = Set<String>.from(_celebratingKeys)..add(k);
      notifyListeners();
      await Future.delayed(const Duration(milliseconds: 28));
    }
    await Future.delayed(const Duration(milliseconds: 1400));
    _celebratingKeys = <String>{};
    notifyListeners();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}
