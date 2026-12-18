import 'dart:async';
import 'package:flutter/material.dart';
import '../models/sudoku_cell.dart';
import '../services/sudoku_engine.dart';
import '../services/database_service.dart';

class GameProvider extends ChangeNotifier {
  final SudokuEngine _engine = SudokuEngine();
  final DatabaseService _dbService = DatabaseService.instance;

  List<SudokuCell> _cells = [];
  int? _selectedCellIndex;
  int? _currentGameId;
  int _errors = 0;
  bool _isGameOver = false;
  bool _isNotesMode = false;

  List<int> _celebratingIndices = <int>[];
  List<int> get celebratingIndices => _celebratingIndices;

  Timer? _timer;
  int _secondsElapsed = 0;
  final List<List<SudokuCell>> _history = [];

  Map<String, dynamic> _stats = {
    'wins': 0,
    'totalScore': 0,
    'bestTimeMittel': 0,
  };
  Map<String, dynamic> get stats => _stats;

  // Getter
  List<SudokuCell> get cells => _cells;
  int? get selectedCellIndex => _selectedCellIndex;
  int get errors => _errors;
  bool get isGameOver => _isGameOver;
  bool get isNotesMode => _isNotesMode;
  int get secondsElapsed => _secondsElapsed;

  String _currentDifficulty = 'Mittel';
  String get currentDifficulty => _currentDifficulty;

  String get formattedTime {
    final minutes = (_secondsElapsed ~/ 60).toString().padLeft(2, '0');
    final seconds = (_secondsElapsed % 60).toString().padLeft(2, '0');
    return "$minutes:$seconds";
  }

  int _currentScore = 0;
  int get currentScore => _currentScore;

  // --- TIMER LOGIK ---
  void _startTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      _secondsElapsed++;
      notifyListeners();
      if (_secondsElapsed % 10 == 0 && _currentGameId != null) {
        _dbService.updateTime(_currentGameId!, _secondsElapsed);
      }
    });
  }

  void _stopTimer() {
    _timer?.cancel();
  }

  Future<void> refreshStats() async {
    _stats = await _dbService.getGlobalStatistics();
    notifyListeners();
  }

  // --- SPIEL LOGIK ---
  // Diese Formel berechnet die Punkte während des Spiels
  void _updateScore() {
    // Basis-Punkte pro richtigem Feld
    int basePoints = 50;

    // Multiplikator für Schwierigkeit
    double multiplier = 1.0;
    if (_currentDifficulty == 'Mittel') multiplier = 1.5;
    if (_currentDifficulty == 'Schwer') multiplier = 2.5;
    if (_currentDifficulty == 'Experte') multiplier = 3.5;

    // Zeit-Bonus (sinkt langsam mit der Zeit)
    int timeBonus = (1000 - (_secondsElapsed ~/ 2)).clamp(0, 500);

    // Fehler-Abzug
    int penalty = _errors * 100;

    // Berechnung (Beispielhaft)
    int correctCells = _cells
        .where((c) => !c.isLocked && c.userValue == c.actualValue)
        .length;
    _currentScore =
        ((correctCells * basePoints * multiplier) + timeBonus - penalty)
            .toInt();

    if (_currentScore < 0) _currentScore = 0;
    notifyListeners();
  }

  Future<void> initNewGame({String difficulty = 'Mittel'}) async {
    _stopTimer();
    _currentDifficulty = difficulty;

    // Bestimme, wie viele Zahlen gelöscht werden
    int holes;
    switch (difficulty) {
      case 'Einfach':
        holes = 34;
        break;
      case 'Mittel':
        holes = 48;
        break;
      case 'Schwer':
        holes = 55;
        break;
      case 'Experte':
        holes = 60;
        break;
      default:
        holes = 48;
    }

    _isGameOver = false;
    _cells = [];
    _selectedCellIndex = null;
    _errors = 0;
    _secondsElapsed = 0;
    _history.clear();
    _celebratingIndices = <int>[];

    notifyListeners();

    final fullBoard = _engine.generateFullBoard();
    final puzzle = _engine.createPuzzle(
      fullBoard,
      holes,
    ); // Nutzt die 'holes' Variable

    // 2. Erstelle die temporäre Liste der Zellen (tempCells)
    final List<SudokuCell> tempCells = List.generate(81, (i) {
      return SudokuCell(
        gameId: 0, // Platzhalter, wird von DB vergeben
        rowIndex: i ~/ 9,
        colIndex: i % 9,
        actualValue: fullBoard[i],
        userValue: puzzle[i] == 0 ? null : puzzle[i],
        isLocked: puzzle[i] != 0,
      );
    });

    // 3. In Datenbank speichern
    _currentGameId = await _dbService.saveNewGame(difficulty, tempCells);

    // 4. Zellen mit der echten GameID mappen und dem Provider zuweisen
    _cells = tempCells
        .map(
          (c) => SudokuCell(
            gameId: _currentGameId!,
            rowIndex: c.rowIndex,
            colIndex: c.colIndex,
            actualValue: c.actualValue,
            userValue: c.userValue,
            isLocked: c.isLocked,
          ),
        )
        .toList();

    _startTimer();
    _currentScore = 0; // Score zurücksetzen
    notifyListeners();
  }

  bool get isWon =>
      _cells.isNotEmpty &&
      _cells.every(
        (cell) =>
            (cell.isLocked || cell.userValue != null) &&
            (cell.userValue == cell.actualValue || cell.isLocked),
      );

  Future<void> loadExistingGame() async {
    // 1. Versuchen, ein aktives Spiel aus der DB zu laden
    final activeData = await _dbService.loadActiveGameData();

    if (activeData != null) {
      _cells = activeData['cells'];
      _currentGameId = activeData['gameId'];
      _secondsElapsed = activeData['secondsElapsed'];
      _errors =
          activeData['errors']; // Du müsstest die Fehler auch in der games-Tabelle speichern

      _isGameOver = false;
      _history.clear();
      _startTimer();
      notifyListeners();
    } else {
      // Falls kein Spiel existiert, starte ein neues
      await initNewGame();
    }
  }

  void setNumber(int value) async {
    if (_selectedCellIndex == null || _isGameOver) return;

    final cell = _cells[_selectedCellIndex!];
    if (cell.isLocked) return;

    _saveToHistory();

    if (_isNotesMode && value != 0) {
      // DER ENTSCHEIDENDE FIX:
      // Wir erstellen eine neue, veränderbare Liste aus den bestehenden Notizen.
      // Das verhindert den "unmodifiable list" Fehler.
      cell.notes = List<int>.from(cell.notes);

      if (cell.notes.contains(value)) {
        cell.notes.remove(value);
      } else {
        cell.notes.add(value);
      }
    } else {
      // Eingabe-Logik
      if (value != 0 && value != cell.actualValue) {
        _errors++;
        if (_currentGameId != null) {
          _dbService.updateErrors(_currentGameId!, _errors);
        }

        if (_errors >= 3) {
          _isGameOver = true;
          _stopTimer();
          if (_currentGameId != null) {
            await _dbService.completeGame(_currentGameId!);
          }
        }
      }

      cell.userValue = (value == 0) ? null : value;

      if (cell.userValue == cell.actualValue) {
        _clearRelatedNotes(cell.rowIndex, cell.colIndex, value);
        _checkAreaCompletion(cell.rowIndex, cell.colIndex);
        _updateScore(); // Punkte aktualisieren
      }
    }

    notifyListeners();

    // In DB speichern
    if (_currentGameId != null) {
      await _dbService.updateCell(
        _currentGameId!,
        cell.rowIndex,
        cell.colIndex,
        cell.userValue,
      );
    }

    // Sieg prüfen
    if (isWon) {
      _isGameOver = true;
      _stopTimer();
      if (_currentGameId != null) {
        // Punkte speichern und Spiel als beendet markieren
        await _dbService.updateFinalScore(_currentGameId!, _currentScore);
        await _dbService.completeGame(_currentGameId!);
        // (Die doppelten Aufrufe von completeGame wurden hier entfernt)
      }
      notifyListeners();
    }
  }

  // --- HILFSMETHODEN ---
  void undo() {
    if (_history.isEmpty || _isGameOver) return;
    _cells = _history.removeLast();
    notifyListeners();
  }

  // lib/providers/game_provider.dart

  void _saveToHistory() {
    // Wir erstellen eine "Deep Copy" der aktuellen Zellen
    List<SudokuCell> snapshot = _cells.map((cell) {
      return SudokuCell(
        gameId: cell.gameId,
        rowIndex: cell.rowIndex,
        colIndex: cell.colIndex,
        actualValue: cell.actualValue,
        userValue: cell.userValue,
        isLocked: cell.isLocked,
        // DER FIX: List.from() erstellt eine flache Kopie,
        // aber wir stellen sicher, dass es eine neue Instanz ist.
        notes: cell.notes.toList(),
      );
    }).toList();

    _history.add(snapshot);

    // Verlauf auf 20 Schritte begrenzen
    if (_history.length > 20) {
      _history.removeAt(0);
    }
  }

  // Getter für die Highlighting-Logik im Grid
  int? get selectedCellValue {
    if (_selectedCellIndex == null) return null;
    return _cells[_selectedCellIndex!].userValue ??
        (_cells[_selectedCellIndex!].isLocked
            ? _cells[_selectedCellIndex!].actualValue
            : null);
  }

  // ... restliche Hilfsmethoden (toggleNotesMode, selectCell, getRemainingCount, _clearRelatedNotes) bleiben gleich
  void toggleNotesMode() {
    _isNotesMode = !_isNotesMode;
    notifyListeners();
  }

  void selectCell(int index) {
    _selectedCellIndex = index;
    notifyListeners();
  }

  int getRemainingCount(int number) {
    int placedCorrectly = _cells
        .where(
          (c) =>
              (c.isLocked && c.actualValue == number) ||
              (c.userValue == number && c.userValue == c.actualValue),
        )
        .length;
    return 9 - placedCorrectly;
  }

  void _clearRelatedNotes(int row, int col, int value) {
    for (var cell in _cells) {
      // Prüfen, ob die Zelle in derselben Reihe, Spalte oder demselben Block ist
      if (cell.rowIndex == row ||
          cell.colIndex == col ||
          (cell.rowIndex ~/ 3 == row ~/ 3 && cell.colIndex ~/ 3 == col ~/ 3)) {
        // DER FIX: Wir erstellen eine neue, garantiert veränderbare Liste
        // und weisen sie der Zelle zu.
        if (cell.notes.contains(value)) {
          final List<int> mutableNotes = List<int>.from(cell.notes);
          mutableNotes.remove(value);
          cell.notes =
              mutableNotes; // Hier wird die neue Liste zurückgeschrieben
        }
      }
    }
  }

  void _checkAreaCompletion(int row, int col) {
    List<int> newlyCompleted = [];

    // 1. Check Zeile (Row)
    var rowIndices = List.generate(9, (i) => row * 9 + i);
    if (rowIndices.every(
      (idx) =>
          _cells[idx].userValue == _cells[idx].actualValue ||
          _cells[idx].isLocked,
    )) {
      newlyCompleted.addAll(rowIndices);
    }

    // 2. Check Spalte (Column)
    var colIndices = List.generate(9, (i) => i * 9 + col);
    if (colIndices.every(
      (idx) =>
          _cells[idx].userValue == _cells[idx].actualValue ||
          _cells[idx].isLocked,
    )) {
      newlyCompleted.addAll(colIndices);
    }

    // 3. Check 3x3 Block
    int startRow = (row ~/ 3) * 3;
    int startCol = (col ~/ 3) * 3;
    List<int> blockIndices = [];
    for (int r = startRow; r < startRow + 3; r++) {
      for (int c = startCol; c < startCol + 3; c++) {
        blockIndices.add(r * 9 + c);
      }
    }
    if (blockIndices.every(
      (idx) =>
          _cells[idx].userValue == _cells[idx].actualValue ||
          _cells[idx].isLocked,
    )) {
      newlyCompleted.addAll(blockIndices);
    }

    // Wenn etwas vervollständigt wurde, starte die Wellen-Animation
    if (newlyCompleted.isNotEmpty) {
      _triggerCelebration(newlyCompleted.toSet().toList());
    }
  }

  void _triggerCelebration(List<int> indices) async {
    // Wir stellen sicher, dass wir auf einer veränderbaren Kopie arbeiten
    _celebratingIndices = List<int>.from(_celebratingIndices);

    for (int idx in indices) {
      if (!_celebratingIndices.contains(idx)) {
        _celebratingIndices.add(idx);
        notifyListeners();
        await Future.delayed(const Duration(milliseconds: 40));
      }
    }

    await Future.delayed(const Duration(seconds: 3));

    // DER FIX: Statt .clear() nutzen wir eine neue Zuweisung
    _celebratingIndices = <int>[];
    notifyListeners();
  }

  void fillAllPossibleNotes() {
    if (_isGameOver) return;

    _saveToHistory(); // Stand für Undo speichern

    for (int i = 0; i < _cells.length; i++) {
      final cell = _cells[i];

      // Nur leere Zellen bearbeiten
      if (cell.userValue == null && !cell.isLocked) {
        // DER FIX: Wir weisen eine komplett neue, leere Liste zu.
        // Das ist sicherer als .clear() auf einer potenziell geschützten Liste.
        List<int> newNotes = [];

        for (int n = 1; n <= 9; n++) {
          if (_isNumberPossible(cell.rowIndex, cell.colIndex, n)) {
            newNotes.add(n);
          }
        }

        cell.notes = newNotes; // Die frische Liste der Zelle zuweisen
      }
    }

    notifyListeners();
  }

  // Hilfsmethode: Prüft ob eine Zahl an dieser Position erlaubt ist
  bool _isNumberPossible(int row, int col, int value) {
    for (var cell in _cells) {
      // Wenn die Zahl bereits in Zeile, Spalte oder Block steht
      if ((cell.rowIndex == row ||
          cell.colIndex == col ||
          (cell.rowIndex ~/ 3 == row ~/ 3 && cell.colIndex ~/ 3 == col ~/ 3))) {
        final existingValue = cell.isLocked ? cell.actualValue : cell.userValue;
        if (existingValue == value) {
          return false;
        }
      }
    }
    return true;
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}
