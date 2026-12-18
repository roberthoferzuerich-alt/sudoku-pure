import 'dart:math';
import '../models/multi_sudoku_models.dart';

class MultiSudokuEngine {
  final Random _random = Random();

  static const List<SubgridOffset> _baseNodes = [
    SubgridOffset(id: 0, rowOffset: 12, colOffset: 12, name: 'Zentrum'),
    SubgridOffset(id: 1, rowOffset: 6, colOffset: 6, name: 'Nord-West'),
    SubgridOffset(id: 2, rowOffset: 18, colOffset: 18, name: 'Süd-Ost'),
    SubgridOffset(id: 3, rowOffset: 6, colOffset: 18, name: 'Nord-Ost'),
    SubgridOffset(id: 4, rowOffset: 18, colOffset: 6, name: 'Süd-West'),
    SubgridOffset(id: 5, rowOffset: 0, colOffset: 0, name: 'Flügel NW'),
    SubgridOffset(id: 6, rowOffset: 24, colOffset: 24, name: 'Flügel SO'),
    SubgridOffset(id: 7, rowOffset: 0, colOffset: 24, name: 'Flügel NO'),
    SubgridOffset(id: 8, rowOffset: 24, colOffset: 0, name: 'Flügel SW'),
  ];

  static const Map<int, String> layoutNames = {
    0: 'Klassisch 9×9',
    1: 'Zwilling (Gattai-2)',
    2: '3er-Diagonale (Gattai-3)',
    3: '4er-Kleeblatt (Gattai-4)',
    4: 'Samurai (Klassisch)',
    5: 'Erweiterter Samurai (6er)',
    6: 'Samurai-Diagonale (7er)',
    7: 'Samurai-Stern (8er)',
    8: 'Mega-Samurai (9er-Kreuz)',
    9: 'Heft-Variante 3×6 (15×12)',
    10: 'Heft-Variante 6×3 Vertikal (12×15)',
    11: 'Schmetterling (Butterfly 12×12)',
    12: 'Windmühle (Windmill 21×21)',
    13: 'Blume (Flower 15×15)',
  };

  static const Map<int, List<SubgridOffset>> _specialLayouts = {
    9: [
      SubgridOffset(id: 0, rowOffset: 0, colOffset: 0, name: 'Oben-Links'),
      SubgridOffset(id: 1, rowOffset: 6, colOffset: 3, name: 'Unten-Rechts'),
    ],
    10: [
      SubgridOffset(id: 0, rowOffset: 0, colOffset: 0, name: 'Links-Oben'),
      SubgridOffset(id: 1, rowOffset: 3, colOffset: 6, name: 'Rechts-Unten'),
    ],
    11: [
      SubgridOffset(id: 0, rowOffset: 0, colOffset: 0, name: 'Flügel NW'),
      SubgridOffset(id: 1, rowOffset: 0, colOffset: 3, name: 'Flügel NO'),
      SubgridOffset(id: 2, rowOffset: 3, colOffset: 0, name: 'Flügel SW'),
      SubgridOffset(id: 3, rowOffset: 3, colOffset: 3, name: 'Flügel SO'),
    ],
    12: [
      SubgridOffset(id: 0, rowOffset: 6, colOffset: 6, name: 'Zentrum'),
      SubgridOffset(id: 1, rowOffset: 0, colOffset: 3, name: 'Flügel Nord'),
      SubgridOffset(id: 2, rowOffset: 3, colOffset: 12, name: 'Flügel Ost'),
      SubgridOffset(id: 3, rowOffset: 12, colOffset: 9, name: 'Flügel Süd'),
      SubgridOffset(id: 4, rowOffset: 9, colOffset: 0, name: 'Flügel West'),
    ],
    13: [
      SubgridOffset(id: 0, rowOffset: 3, colOffset: 3, name: 'Blütenmitte'),
      SubgridOffset(id: 1, rowOffset: 0, colOffset: 3, name: 'Blatt Nord'),
      SubgridOffset(id: 2, rowOffset: 6, colOffset: 3, name: 'Blatt Süd'),
      SubgridOffset(id: 3, rowOffset: 3, colOffset: 0, name: 'Blatt West'),
      SubgridOffset(id: 4, rowOffset: 3, colOffset: 6, name: 'Blatt Ost'),
    ],
  };

  static MultiSudokuLayoutConfig getLayoutConfig(int overlaps) {
    if (overlaps <= 0) {
      final cellSubgrids = <String, List<int>>{};
      for (int r = 0; r < 9; r++) {
        for (int c = 0; c < 9; c++) {
          cellSubgrids['$r,$c'] = [0];
        }
      }
      return MultiSudokuLayoutConfig(
        overlaps: 0,
        sudokuCount: 1,
        title: layoutNames[0]!,
        rows: 9,
        cols: 9,
        subgrids: const [
          SubgridOffset(id: 0, rowOffset: 0, colOffset: 0, name: '9×9'),
        ],
        cellSubgrids: cellSubgrids,
        totalCells: 81,
        overlapCells: 0,
      );
    }

    final bool isSpecial = _specialLayouts.containsKey(overlaps);
    final int level = isSpecial ? overlaps : overlaps.clamp(1, 8);
    final raw = isSpecial
        ? _specialLayouts[level]!
        : _baseNodes.sublist(0, level + 1);

    int minR = 999;
    int minC = 999;
    for (final n in raw) {
      if (n.rowOffset < minR) minR = n.rowOffset;
      if (n.colOffset < minC) minC = n.colOffset;
    }

    final subgrids = <SubgridOffset>[];
    int maxR = 0;
    int maxC = 0;
    for (int i = 0; i < raw.length; i++) {
      final rOff = raw[i].rowOffset - minR;
      final cOff = raw[i].colOffset - minC;
      subgrids.add(
        SubgridOffset(
          id: i,
          rowOffset: rOff,
          colOffset: cOff,
          name: raw[i].name,
        ),
      );
      if (rOff + 9 > maxR) maxR = rOff + 9;
      if (cOff + 9 > maxC) maxC = cOff + 9;
    }

    final cellSubgrids = <String, List<int>>{};
    for (final sg in subgrids) {
      for (int r = 0; r < 9; r++) {
        for (int c = 0; c < 9; c++) {
          final key = '${sg.rowOffset + r},${sg.colOffset + c}';
          cellSubgrids.putIfAbsent(key, () => <int>[]).add(sg.id);
        }
      }
    }

    final overlapCells =
        cellSubgrids.values.where((list) => list.length > 1).length;

    return MultiSudokuLayoutConfig(
      overlaps: level,
      sudokuCount: subgrids.length,
      title: layoutNames[level]!,
      rows: maxR,
      cols: maxC,
      subgrids: subgrids,
      cellSubgrids: cellSubgrids,
      totalCells: cellSubgrids.length,
      overlapCells: overlapCells,
    );
  }

  bool _isValid9x9(List<int> board, int row, int col, int num) {
    for (int i = 0; i < 9; i++) {
      if (board[row * 9 + i] == num) return false;
      if (board[i * 9 + col] == num) return false;
      final br = (row ~/ 3) * 3 + (i ~/ 3);
      final bc = (col ~/ 3) * 3 + (i % 3);
      if (board[br * 9 + bc] == num) return false;
    }
    return true;
  }

  bool _fillBoard9x9(List<int> board) {
    int bestIdx = -1;
    List<int>? bestCands;

    for (int i = 0; i < 81; i++) {
      if (board[i] != 0) continue;
      final r = i ~/ 9;
      final c = i % 9;
      final cands = <int>[];
      for (int n = 1; n <= 9; n++) {
        if (_isValid9x9(board, r, c, n)) cands.add(n);
      }
      if (cands.isEmpty) return false;
      if (bestCands == null || cands.length < bestCands.length) {
        bestIdx = i;
        bestCands = cands;
        if (cands.length == 1) break;
      }
    }

    if (bestIdx == -1) return true;
    bestCands!.shuffle(_random);

    for (final n in bestCands) {
      board[bestIdx] = n;
      if (_fillBoard9x9(board)) return true;
      board[bestIdx] = 0;
    }
    return false;
  }

  MultiSudokuGame generateMultiSudoku({
    int overlaps = 4,
    String difficulty = 'Mittel',
  }) {
    final config = getLayoutConfig(overlaps);
    late Map<String, int> solutionMap;

    if (config.overlaps == 11 || config.overlaps == 13) {
      Map<String, int>? solved;
      for (int attempt = 0; attempt < 8 && solved == null; attempt++) {
        solved = solveMultiSudoku(
          config.overlaps,
          const {},
          randomize: true,
          maxSteps: 180000,
        );
      }
      if (solved == null) {
        return generateMultiSudoku(overlaps: overlaps, difficulty: difficulty);
      }
      solutionMap = solved;
    } else {
      solutionMap = <String, int>{};
      for (final sg in config.subgrids) {
        final preFilled = List<int>.filled(81, 0);
        for (int r = 0; r < 9; r++) {
          for (int c = 0; c < 9; c++) {
            final key = '${sg.rowOffset + r},${sg.colOffset + c}';
            if (solutionMap.containsKey(key)) {
              preFilled[r * 9 + c] = solutionMap[key]!;
            }
          }
        }
        if (!_fillBoard9x9(preFilled)) {
          return generateMultiSudoku(
            overlaps: overlaps,
            difficulty: difficulty,
          );
        }
        for (int r = 0; r < 9; r++) {
          for (int c = 0; c < 9; c++) {
            final key = '${sg.rowOffset + r},${sg.colOffset + c}';
            solutionMap[key] = preFilled[r * 9 + c];
          }
        }
      }
    }

    final double holeRatio = difficulty == 'Einfach'
        ? 0.48
        : difficulty == 'Mittel'
            ? 0.62
            : difficulty == 'Schwer'
                ? 0.70
                : difficulty == 'Experte'
                    ? 0.75
                    : 0.62;

    final allKeys = solutionMap.keys.toList();
    final overlapKeys =
        allKeys.where((k) => config.cellSubgrids[k]!.length > 1).toList()
          ..shuffle(_random);
    final normalKeys =
        allKeys.where((k) => config.cellSubgrids[k]!.length == 1).toList()
          ..shuffle(_random);

    final keys = (difficulty == 'Schwer' || difficulty == 'Experte')
        ? [...overlapKeys, ...normalKeys]
        : (allKeys..shuffle(_random));

    final targetHoles = (allKeys.length * holeRatio).floor();
    final minGivensPerSubgrid = difficulty == 'Experte'
        ? 18
        : difficulty == 'Schwer'
            ? 21
            : 24;
    final subgridGivens = List<int>.filled(config.subgrids.length, 81);

    final puzzleMap = Map<String, int>.from(solutionMap);
    int removed = 0;
    for (final key in keys) {
      if (removed >= targetHoles) break;
      final sgs = config.cellSubgrids[key]!;
      if (sgs.any((id) => subgridGivens[id] <= minGivensPerSubgrid)) continue;
      puzzleMap[key] = 0;
      for (final id in sgs) {
        subgridGivens[id]--;
      }
      removed++;
    }

    final cells = <String, MultiSudokuCell>{};
    for (final entry in solutionMap.entries) {
      final parts = entry.key.split(',');
      final r = int.parse(parts[0]);
      final c = int.parse(parts[1]);
      final given = puzzleMap[entry.key] == 0 ? null : puzzleMap[entry.key];
      cells[entry.key] = MultiSudokuCell(
        row: r,
        col: c,
        actualValue: entry.value,
        userValue: given,
        isLocked: given != null,
        subgrids: config.cellSubgrids[entry.key]!,
      );
    }

    return MultiSudokuGame(
      mode: overlaps <= 0 ? 'classic' : 'multi',
      overlaps: config.overlaps,
      title: config.title,
      difficulty: difficulty,
      rows: config.rows,
      cols: config.cols,
      subgrids: config.subgrids,
      cells: cells,
    );
  }

  Map<String, int>? solveMultiSudoku(
    int overlaps,
    Map<String, int> givensMap, {
    bool randomize = false,
    int maxSteps = 120000,
  }) {
    final config = getLayoutConfig(overlaps);
    final allKeys = config.cellSubgrids.keys.toList();
    final values = <String, int>{
      for (final k in allKeys) k: givensMap[k] ?? 0,
    };

    final peers = <String, List<String>>{};
    for (final k in allKeys) {
      final parts = k.split(',');
      final r = int.parse(parts[0]);
      final c = int.parse(parts[1]);
      final peerSet = <String>{};
      for (final sgId in config.cellSubgrids[k]!) {
        final sg = config.subgrids[sgId];
        final lr = r - sg.rowOffset;
        final lc = c - sg.colOffset;
        final br = (lr ~/ 3) * 3;
        final bc = (lc ~/ 3) * 3;
        for (int i = 0; i < 9; i++) {
          peerSet.add('${sg.rowOffset + lr},${sg.colOffset + i}');
          peerSet.add('${sg.rowOffset + i},${sg.colOffset + lc}');
          peerSet.add(
            '${sg.rowOffset + br + (i ~/ 3)},${sg.colOffset + bc + (i % 3)}',
          );
        }
      }
      peerSet.remove(k);
      peers[k] = peerSet.toList();
    }

    for (final k in allKeys) {
      final v = values[k]!;
      if (v == 0) continue;
      if (v < 1 || v > 9) return null;
      for (final p in peers[k]!) {
        if (values[p] == v) return null;
      }
    }

    int steps = 0;

    bool backtrack() {
      if (++steps > maxSteps) return false;
      String? bestKey;
      List<int>? bestCands;

      for (final k in allKeys) {
        if (values[k] != 0) continue;
        final used = List<bool>.filled(10, false);
        for (final p in peers[k]!) {
          final pv = values[p]!;
          if (pv > 0) used[pv] = true;
        }
        final cands = <int>[];
        for (int n = 1; n <= 9; n++) {
          if (!used[n]) cands.add(n);
        }
        if (cands.isEmpty) return false;
        if (bestCands == null || cands.length < bestCands.length) {
          bestKey = k;
          bestCands = cands;
          if (cands.length == 1) break;
        }
      }

      if (bestKey == null) return true;
      if (randomize) bestCands!.shuffle(_random);
      for (final n in bestCands!) {
        values[bestKey] = n;
        if (backtrack()) return true;
        values[bestKey] = 0;
      }
      return false;
    }

    return backtrack() ? values : null;
  }

  MultiSudokuGame? buildGameFromGivens(
    int overlaps,
    Map<String, int> givensMap, {
    String difficulty = 'Gescannt',
  }) {
    final solution = solveMultiSudoku(overlaps, givensMap);
    if (solution == null) return null;

    final config = getLayoutConfig(overlaps);
    final cells = <String, MultiSudokuCell>{};
    for (final key in config.cellSubgrids.keys) {
      final parts = key.split(',');
      final r = int.parse(parts[0]);
      final c = int.parse(parts[1]);
      final given = givensMap[key];
      cells[key] = MultiSudokuCell(
        row: r,
        col: c,
        actualValue: solution[key]!,
        userValue: given,
        isLocked: given != null,
        subgrids: config.cellSubgrids[key]!,
      );
    }

    return MultiSudokuGame(
      mode: overlaps <= 0 ? 'classic' : 'multi',
      overlaps: config.overlaps,
      title: config.title,
      difficulty: difficulty,
      rows: config.rows,
      cols: config.cols,
      subgrids: config.subgrids,
      cells: cells,
    );
  }
}
