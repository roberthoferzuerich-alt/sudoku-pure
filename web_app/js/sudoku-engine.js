/**
 * Sudoku Engine – unterstützt 4×4, 6×6, 9×9, 12×12, 16×16 sowie
 * Regel-Varianten: Klassisch, Diagonal-Sudoku (Sudoku-X) und Hyper-Sudoku (Windoku).
 */
(function (global) {
  'use strict';

  const SIZE_CONFIGS = {
    4:  { size: 4,  boxR: 2, boxC: 2, label: '4×4 Mini (2×2)',        symbols: ['1','2','3','4'] },
    6:  { size: 6,  boxR: 2, boxC: 3, label: '6×6 Kompakt (2×3)',     symbols: ['1','2','3','4','5','6'] },
    9:  { size: 9,  boxR: 3, boxC: 3, label: '9×9 Klassisch (3×3)',   symbols: ['1','2','3','4','5','6','7','8','9'] },
    12: { size: 12, boxR: 3, boxC: 4, label: '12×12 Super (3×4)',     symbols: ['1','2','3','4','5','6','7','8','9','A','B','C'] },
    16: { size: 16, boxR: 4, boxC: 4, label: '16×16 Hexadoku (4×4)',  symbols: ['1','2','3','4','5','6','7','8','9','A','B','C','D','E','F','G'] },
  };

  // 4 Hyper-Sudoku (Windoku) 3×3 Zusatzfenster für 9×9
  const HYPER_WINDOWS = [
    { r0: 1, c0: 1 },
    { r0: 1, c0: 5 },
    { r0: 5, c0: 1 },
    { r0: 5, c0: 5 },
  ];

  function getSizeConfig(size) {
    return SIZE_CONFIGS[size] || SIZE_CONFIGS[9];
  }

  function valueToSymbol(val, size = 9) {
    if (!val || val < 1) return '';
    const cfg = getSizeConfig(size);
    return cfg.symbols[val - 1] || String(val);
  }

  function shuffle(arr) {
    const a = arr.slice();
    for (let i = a.length - 1; i > 0; i--) {
      const j = Math.floor(Math.random() * (i + 1));
      [a[i], a[j]] = [a[j], a[i]];
    }
    return a;
  }

  function getHyperWindowIndex(r, c) {
    for (let i = 0; i < HYPER_WINDOWS.length; i++) {
      const w = HYPER_WINDOWS[i];
      if (r >= w.r0 && r < w.r0 + 3 && c >= w.c0 && c < w.c0 + 3) return i;
    }
    return -1;
  }

  function isValidPlacement(board, row, col, num, { size = 9, boxR = 3, boxC = 3, variant = 'classic' } = {}) {
    for (let i = 0; i < size; i++) {
      if (board[row * size + i] === num) return false;
      if (board[i * size + col] === num) return false;
    }
    const startR = Math.floor(row / boxR) * boxR;
    const startC = Math.floor(col / boxC) * boxC;
    for (let r = startR; r < startR + boxR; r++) {
      for (let c = startC; c < startC + boxC; c++) {
        if (board[r * size + c] === num) return false;
      }
    }

    // Diagonal-Sudoku (Sudoku-X)
    if (variant === 'diagonal') {
      if (row === col) {
        for (let i = 0; i < size; i++) {
          if (board[i * size + i] === num) return false;
        }
      }
      if (row + col === size - 1) {
        for (let i = 0; i < size; i++) {
          if (board[i * size + (size - 1 - i)] === num) return false;
        }
      }
    }

    // Hyper-Sudoku (Windoku, nur 9x9)
    if (variant === 'hyper' && size === 9) {
      const wi = getHyperWindowIndex(row, col);
      if (wi !== -1) {
        const w = HYPER_WINDOWS[wi];
        for (let r = w.r0; r < w.r0 + 3; r++) {
          for (let c = w.c0; c < w.c0 + 3; c++) {
            if (board[r * 9 + c] === num) return false;
          }
        }
      }
    }

    return true;
  }

  function findBestEmptyCell(board, opts) {
    const size = opts.size;
    let bestIdx = -1;
    let bestCandidates = null;

    for (let i = 0; i < size * size; i++) {
      if (board[i] !== 0) continue;
      const r = Math.floor(i / size);
      const c = i % size;
      const cands = [];
      for (let n = 1; n <= size; n++) {
        if (isValidPlacement(board, r, c, n, opts)) cands.push(n);
      }
      if (cands.length === 0) return { idx: i, cands: [] };
      if (!bestCandidates || cands.length < bestCandidates.length) {
        bestIdx = i;
        bestCandidates = cands;
        if (cands.length === 1) break;
      }
    }
    return { idx: bestIdx, cands: bestCandidates };
  }

  function fillBoard(board, opts, randomize = true, state = { steps: 0, maxSteps: 120000 }) {
    if (++state.steps > state.maxSteps) return false;
    const { idx, cands } = findBestEmptyCell(board, opts);
    if (idx === -1) return true;
    if (!cands || cands.length === 0) return false;

    const order = randomize ? shuffle(cands) : cands;
    for (const n of order) {
      board[idx] = n;
      if (fillBoard(board, opts, randomize, state)) return true;
      board[idx] = 0;
    }
    return false;
  }

  /**
   * Ultraschneller Permutations-Generator (< 1 ms) für beliebige Größen (4×4 bis 16×16)
   */
  function generateFastGeneralBoard(size) {
    const { boxR, boxC } = getSizeConfig(size);
    const symbols = shuffle(Array.from({ length: size }, (_, i) => i + 1));

    const bands = shuffle(Array.from({ length: size / boxR }, (_, i) => i));
    const rowOrder = [];
    for (const b of bands) {
      const inner = shuffle(Array.from({ length: boxR }, (_, i) => b * boxR + i));
      rowOrder.push(...inner);
    }

    const stacks = shuffle(Array.from({ length: size / boxC }, (_, i) => i));
    const colOrder = [];
    for (const s of stacks) {
      const inner = shuffle(Array.from({ length: boxC }, (_, i) => s * boxC + i));
      colOrder.push(...inner);
    }

    const board = new Array(size * size).fill(0);
    for (let r = 0; r < size; r++) {
      const br = rowOrder[r];
      for (let c = 0; c < size; c++) {
        const bc = colOrder[c];
        const baseIdx = ((br % boxR) * boxC + Math.floor(br / boxR) + bc) % size;
        board[r * size + c] = symbols[baseIdx];
      }
    }
    return board;
  }

  function generateFullBoard(preFilledBoard = null, { size = 9, variant = 'classic' } = {}) {
    const cfg = getSizeConfig(size);
    const opts = { size: cfg.size, boxR: cfg.boxR, boxC: cfg.boxC, variant };

    // Für große Bretter (12×12, 16×16) ohne Vorbelegung sofort per Symmetrie-Permutation erzeugen
    if (!preFilledBoard && variant === 'classic' && size >= 12) {
      return generateFastGeneralBoard(size);
    }

    for (let attempt = 0; attempt < 6; attempt++) {
      const board = preFilledBoard ? preFilledBoard.slice() : new Array(size * size).fill(0);
      if (fillBoard(board, opts, true, { steps: 0, maxSteps: 140000 })) {
        return board;
      }
    }
    return preFilledBoard ? null : generateFastGeneralBoard(size);
  }

  function countSolutions(board, limit = 2, opts = { size: 9, boxR: 3, boxC: 3, variant: 'classic' }) {
    let count = 0;
    const copy = board.slice();
    let steps = 0;

    function search() {
      if (count >= limit || ++steps > 25000) return;
      const { idx, cands } = findBestEmptyCell(copy, opts);
      if (idx === -1) {
        count++;
        return;
      }
      if (!cands || cands.length === 0) return;
      for (const n of cands) {
        copy[idx] = n;
        search();
        copy[idx] = 0;
        if (count >= limit) return;
      }
    }
    search();
    return count;
  }

  function getHoleRatio(difficulty, size) {
    if (size === 4) {
      return difficulty === 'Einfach' ? 0.44 : difficulty === 'Schwer' ? 0.62 : difficulty === 'Experte' ? 0.68 : 0.56;
    }
    if (size === 6) {
      return difficulty === 'Einfach' ? 0.44 : difficulty === 'Schwer' ? 0.64 : difficulty === 'Experte' ? 0.69 : 0.55;
    }
    if (size >= 12) {
      return difficulty === 'Einfach' ? 0.42 : difficulty === 'Schwer' ? 0.60 : difficulty === 'Experte' ? 0.66 : 0.52;
    }
    // 9x9
    return difficulty === 'Einfach' ? 0.42 : difficulty === 'Schwer' ? 0.68 : difficulty === 'Experte' ? 0.74 : 0.59;
  }

  function createPuzzle(fullBoard, difficulty = 'Mittel', { size = 9, variant = 'classic' } = {}) {
    const cfg = getSizeConfig(size);
    const opts = { size: cfg.size, boxR: cfg.boxR, boxC: cfg.boxC, variant };
    const total = size * size;
    const targetHoles = Math.floor(total * getHoleRatio(difficulty, size));
    const puzzle = fullBoard.slice();
    const indices = shuffle(Array.from({ length: total }, (_, i) => i));
    let removed = 0;

    // Eindeutigkeitsprüfung für <= 9x9; für 12x12/16x16 direkt entfernen für Sofortstart
    const checkUnique = size <= 9;

    for (const idx of indices) {
      if (removed >= targetHoles) break;
      const backup = puzzle[idx];
      puzzle[idx] = 0;
      if (!checkUnique || countSolutions(puzzle, 2, opts) === 1) {
        removed++;
      } else {
        puzzle[idx] = backup;
      }
    }

    if (removed < targetHoles - 3) {
      for (const idx of indices) {
        if (removed >= targetHoles) break;
        if (puzzle[idx] !== 0) {
          puzzle[idx] = 0;
          removed++;
        }
      }
    }
    return puzzle;
  }

  function generateClassicGame(difficulty = 'Mittel', { size = 9, variant = 'classic' } = {}) {
    const cfg = getSizeConfig(size);
    const effectiveVariant = (variant === 'hyper' && size !== 9)
      ? 'classic'
      : (variant === 'diagonal' && size >= 12)
        ? 'classic'
        : variant;

    const solution = generateFullBoard(null, { size: cfg.size, variant: effectiveVariant });
    const puzzle = createPuzzle(solution, difficulty, { size: cfg.size, variant: effectiveVariant });

    const variantLabel = effectiveVariant === 'diagonal'
      ? 'Diagonal (X)'
      : effectiveVariant === 'hyper'
        ? 'Hyper (Windoku)'
        : 'Klassisch';

    return {
      mode: 'classic',
      overlaps: 0,
      size: cfg.size,
      boxR: cfg.boxR,
      boxC: cfg.boxC,
      variant: effectiveVariant,
      title: `${cfg.size}×${cfg.size} ${variantLabel}`,
      difficulty,
      rows: cfg.size,
      cols: cfg.size,
      subgrids: [{ id: 0, rowOffset: 0, colOffset: 0 }],
      cells: buildCellMapFromClassic(puzzle, solution, cfg.size),
    };
  }

  function buildCellMapFromClassic(puzzle, solution, size = 9) {
    const cells = {};
    for (let r = 0; r < size; r++) {
      for (let c = 0; c < size; c++) {
        const idx = r * size + c;
        const given = puzzle[idx] || null;
        cells[`${r},${c}`] = {
          row: r,
          col: c,
          actualValue: solution ? solution[idx] : given,
          userValue: given,
          isLocked: given !== null,
          notes: [],
          subgrids: [0],
        };
      }
    }
    return cells;
  }

  global.SudokuEngine = {
    SIZE_CONFIGS,
    HYPER_WINDOWS,
    getSizeConfig,
    valueToSymbol,
    getHyperWindowIndex,
    shuffle,
    isValidPlacement,
    generateFullBoard,
    countSolutions,
    createPuzzle,
    generateClassicGame,
    buildCellMapFromClassic,
  };
})(window);
