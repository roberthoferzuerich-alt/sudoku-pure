import 'dart:math';

class VariantSizeConfig {
  final int size;
  final int boxR;
  final int boxC;
  final String label;
  final List<String> symbols;

  const VariantSizeConfig({
    required this.size,
    required this.boxR,
    required this.boxC,
    required this.label,
    required this.symbols,
  });
}

class VariantCell {
  final int row;
  final int col;
  final int actualValue;
  int? userValue;
  final bool isLocked;

  VariantCell({
    required this.row,
    required this.col,
    required this.actualValue,
    this.userValue,
    required this.isLocked,
  });

  bool get isSolved =>
      isLocked || (userValue != null && userValue == actualValue);
}

class VariantSudokuGame {
  final int size;
  final int boxR;
  final int boxC;
  final String variant; // 'classic', 'diagonal', 'hyper'
  final String difficulty;
  final String title;
  final List<VariantCell> cells;

  VariantSudokuGame({
    required this.size,
    required this.boxR,
    required this.boxC,
    required this.variant,
    required this.difficulty,
    required this.title,
    required this.cells,
  });
}

class VariantSudokuEngine {
  final Random _random = Random();

  static const Map<int, VariantSizeConfig> sizeConfigs = {
    4: VariantSizeConfig(
      size: 4,
      boxR: 2,
      boxC: 2,
      label: '4×4 Mini (2×2)',
      symbols: ['1', '2', '3', '4'],
    ),
    6: VariantSizeConfig(
      size: 6,
      boxR: 2,
      boxC: 3,
      label: '6×6 Kompakt (2×3)',
      symbols: ['1', '2', '3', '4', '5', '6'],
    ),
    9: VariantSizeConfig(
      size: 9,
      boxR: 3,
      boxC: 3,
      label: '9×9 Klassisch (3×3)',
      symbols: ['1', '2', '3', '4', '5', '6', '7', '8', '9'],
    ),
    12: VariantSizeConfig(
      size: 12,
      boxR: 3,
      boxC: 4,
      label: '12×12 Super (3×4)',
      symbols: ['1', '2', '3', '4', '5', '6', '7', '8', '9', 'A', 'B', 'C'],
    ),
    16: VariantSizeConfig(
      size: 16,
      boxR: 4,
      boxC: 4,
      label: '16×16 Hexadoku (4×4)',
      symbols: [
        '1', '2', '3', '4', '5', '6', '7', '8',
        '9', 'A', 'B', 'C', 'D', 'E', 'F', 'G',
      ],
    ),
  };

  static const List<({int r0, int c0})> hyperWindows = [
    (r0: 1, c0: 1),
    (r0: 1, c0: 5),
    (r0: 5, c0: 1),
    (r0: 5, c0: 5),
  ];

  static String valueToSymbol(int val, int size) {
    final cfg = sizeConfigs[size] ?? sizeConfigs[9]!;
    if (val < 1 || val > cfg.symbols.length) return '$val';
    return cfg.symbols[val - 1];
  }

  static int getHyperWindowIndex(int r, int c) {
    for (int i = 0; i < hyperWindows.length; i++) {
      final w = hyperWindows[i];
      if (r >= w.r0 && r < w.r0 + 3 && c >= w.c0 && c < w.c0 + 3) return i;
    }
    return -1;
  }

  bool _isValid(
    List<int> board,
    int r,
    int c,
    int num,
    VariantSizeConfig cfg,
    String variant,
  ) {
    final size = cfg.size;
    for (int i = 0; i < size; i++) {
      if (board[r * size + i] == num) return false;
      if (board[i * size + c] == num) return false;
    }
    final sr = (r ~/ cfg.boxR) * cfg.boxR;
    final sc = (c ~/ cfg.boxC) * cfg.boxC;
    for (int rr = sr; rr < sr + cfg.boxR; rr++) {
      for (int cc = sc; cc < sc + cfg.boxC; cc++) {
        if (board[rr * size + cc] == num) return false;
      }
    }
    if (variant == 'diagonal') {
      if (r == c) {
        for (int i = 0; i < size; i++) {
          if (board[i * size + i] == num) return false;
        }
      }
      if (r + c == size - 1) {
        for (int i = 0; i < size; i++) {
          if (board[i * size + (size - 1 - i)] == num) return false;
        }
      }
    }
    if (variant == 'hyper' && size == 9) {
      final wi = getHyperWindowIndex(r, c);
      if (wi != -1) {
        final w = hyperWindows[wi];
        for (int rr = w.r0; rr < w.r0 + 3; rr++) {
          for (int cc = w.c0; cc < w.c0 + 3; cc++) {
            if (board[rr * 9 + cc] == num) return false;
          }
        }
      }
    }
    return true;
  }

  List<int> _generateFastGeneralBoard(VariantSizeConfig cfg) {
    final size = cfg.size;
    final symbols = List.generate(size, (i) => i + 1)..shuffle(_random);

    final bands = List.generate(size ~/ cfg.boxR, (i) => i)..shuffle(_random);
    final rowOrder = <int>[];
    for (final b in bands) {
      final inner = List.generate(cfg.boxR, (i) => b * cfg.boxR + i)
        ..shuffle(_random);
      rowOrder.addAll(inner);
    }

    final stacks = List.generate(size ~/ cfg.boxC, (i) => i)..shuffle(_random);
    final colOrder = <int>[];
    for (final s in stacks) {
      final inner = List.generate(cfg.boxC, (i) => s * cfg.boxC + i)
        ..shuffle(_random);
      colOrder.addAll(inner);
    }

    final board = List<int>.filled(size * size, 0);
    for (int r = 0; r < size; r++) {
      final br = rowOrder[r];
      for (int c = 0; c < size; c++) {
        final bc = colOrder[c];
        final baseIdx = ((br % cfg.boxR) * cfg.boxC + (br ~/ cfg.boxR) + bc) % size;
        board[r * size + c] = symbols[baseIdx];
      }
    }
    return board;
  }

  bool _fillBoard(
    List<int> board,
    VariantSizeConfig cfg,
    String variant,
    List<int> stepBox,
  ) {
    if (++stepBox[0] > 140000) return false;
    final size = cfg.size;
    int bestIdx = -1;
    List<int>? bestCands;

    for (int i = 0; i < size * size; i++) {
      if (board[i] != 0) continue;
      final r = i ~/ size;
      final c = i % size;
      final cands = <int>[];
      for (int n = 1; n <= size; n++) {
        if (_isValid(board, r, c, n, cfg, variant)) cands.add(n);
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
      if (_fillBoard(board, cfg, variant, stepBox)) return true;
      board[bestIdx] = 0;
    }
    return false;
  }

  VariantSudokuGame generate({
    int size = 9,
    String variant = 'classic',
    String difficulty = 'Mittel',
  }) {
    final cfg = sizeConfigs[size] ?? sizeConfigs[9]!;
    final effVariant = (variant == 'hyper' && cfg.size != 9)
        ? 'classic'
        : (variant == 'diagonal' && cfg.size >= 12)
            ? 'classic'
            : variant;

    List<int>? full;
    if (effVariant == 'classic' && cfg.size >= 12) {
      full = _generateFastGeneralBoard(cfg);
    } else {
      for (int attempt = 0; attempt < 6 && full == null; attempt++) {
        final board = List<int>.filled(cfg.size * cfg.size, 0);
        if (_fillBoard(board, cfg, effVariant, [0])) {
          full = board;
        }
      }
      full ??= _generateFastGeneralBoard(cfg);
    }

    final double holeRatio = switch (difficulty) {
      'Einfach' => 0.42,
      'Schwer' => cfg.size >= 12 ? 0.60 : 0.66,
      'Experte' => cfg.size >= 12 ? 0.66 : 0.72,
      _ => cfg.size >= 12 ? 0.52 : 0.58,
    };

    final total = cfg.size * cfg.size;
    final targetHoles = (total * holeRatio).floor();
    final puzzle = List<int>.from(full);
    final indices = List.generate(total, (i) => i)..shuffle(_random);
    for (int i = 0; i < targetHoles && i < indices.length; i++) {
      puzzle[indices[i]] = 0;
    }

    final variantLabel = effVariant == 'diagonal'
        ? 'Diagonal (X)'
        : effVariant == 'hyper'
            ? 'Hyper (Windoku)'
            : 'Klassisch';

    return VariantSudokuGame(
      size: cfg.size,
      boxR: cfg.boxR,
      boxC: cfg.boxC,
      variant: effVariant,
      difficulty: difficulty,
      title: '${cfg.size}×${cfg.size} $variantLabel',
      cells: List.generate(total, (i) {
        final g = puzzle[i] == 0 ? null : puzzle[i];
        return VariantCell(
          row: i ~/ cfg.size,
          col: i % cfg.size,
          actualValue: full![i],
          userValue: g,
          isLocked: g != null,
        );
      }),
    );
  }
}
