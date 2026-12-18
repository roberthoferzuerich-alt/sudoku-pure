import 'dart:math';

class SudokuEngine {
  final Random _random = Random();

  // Generiert ein neues Spielfeld: Gibt eine Liste von 81 Werten zurück
  List<int> generateFullBoard() {
    List<int> board = List.filled(81, 0);
    _fillBoard(board);
    return board;
  }

  // Backtracking Algorithmus
  bool _fillBoard(List<int> board) {
    for (int i = 0; i < 81; i++) {
      if (board[i] == 0) {
        List<int> numbers = [1, 2, 3, 4, 5, 6, 7, 8, 9]..shuffle();
        for (int n in numbers) {
          if (_isValid(board, i, n)) {
            board[i] = n;
            if (_fillBoard(board)) return true;
            board[i] = 0; // Backtrack
          }
        }
        return false;
      }
    }
    return true;
  }

  // Prüft die Sudoku-Regeln
  bool _isValid(List<int> board, int index, int n) {
    int row = index ~/ 9;
    int col = index % 9;

    for (int i = 0; i < 9; i++) {
      // Zeile prüfen
      if (board[row * 9 + i] == n) return false;
      // Spalte prüfen
      if (board[i * 9 + col] == n) return false;
      // 3x3 Block prüfen
      int boxRow = (row ~/ 3) * 3 + i ~/ 3;
      int boxCol = (col ~/ 3) * 3 + i % 3;
      if (board[boxRow * 9 + boxCol] == n) return false;
    }
    return true;
  }

  // Erstellt das eigentliche Rätsel durch Entfernen von Zahlen
  List<int> createPuzzle(List<int> fullBoard, int emptyCells) {
    List<int> puzzle = List.from(fullBoard);
    int removed = 0;
    while (removed < emptyCells) {
      int idx = _random.nextInt(81);
      if (puzzle[idx] != 0) {
        puzzle[idx] = 0;
        removed++;
      }
    }
    return puzzle;
  }
}
