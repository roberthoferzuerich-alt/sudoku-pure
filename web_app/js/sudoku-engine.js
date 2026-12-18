/**
 * Classic 9x9 Sudoku Engine (Generator, Solver, Validator)
 * Ported & enhanced from Flutter lib/services/sudoku_engine.dart
 */
(function (global) {
  'use strict';

  function shuffle(arr) {
    const a = arr.slice();
    for (let i = a.length - 1; i > 0; i--) {
      const j = Math.floor(Math.random() * (i + 1));
      [a[i], a[j]] = [a[j], a[i]];
    }
    return a;
  }

  function isValidPlacement(board, row, col, num) {
    for (let i = 0; i < 9; i++) {
      if (board[row * 9 + i] === num) return false;
      if (board[i * 9 + col] === num) return false;
      const boxRow = Math.floor(row / 3) * 3 + Math.floor(i / 3);
      const boxCol = Math.floor(col / 3) * 3 + (i % 3);
      if (board[boxRow * 9 + boxCol] === num) return false;
    }
    return true;
  }

  function findBestEmptyCell(board) {
    let bestIdx = -1;
    let bestCandidates = null;

    for (let i = 0; i < 81; i++) {
      if (board[i] !== 0) continue;
      const r = Math.floor(i / 9);
      const c = i % 9;
      const cands = [];
      for (let n = 1; n <= 9; n++) {
        if (isValidPlacement(board, r, c, n)) cands.push(n);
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

  function fillBoard(board, randomize = true) {
    const { idx, cands } = findBestEmptyCell(board);
    if (idx === -1) return true;
    if (!cands || cands.length === 0) return false;

    const order = randomize ? shuffle(cands) : cands;
    for (const n of order) {
      board[idx] = n;
      if (fillBoard(board, randomize)) return true;
      board[idx] = 0;
    }
    return false;
  }

  function generateFullBoard(preFilledBoard = null) {
    const board = preFilledBoard ? preFilledBoard.slice() : new Array(81).fill(0);
    if (!fillBoard(board, true)) return null;
    return board;
  }

  function countSolutions(board, limit = 2) {
    let count = 0;
    const copy = board.slice();

    function search() {
      if (count >= limit) return;
      const { idx, cands } = findBestEmptyCell(copy);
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

  function solveBoard(puzzle) {
    // Validate initial givens have no immediate conflict
    for (let i = 0; i < 81; i++) {
      const val = puzzle[i];
      if (val === 0) continue;
      if (val < 1 || val > 9) return null;
      const r = Math.floor(i / 9);
      const c = i % 9;
      puzzle[i] = 0;
      const ok = isValidPlacement(puzzle, r, c, val);
      puzzle[i] = val;
      if (!ok) return null;
    }

    const copy = puzzle.slice();
    if (fillBoard(copy, false)) return copy;
    return null;
  }

  function getHolesForDifficulty(difficulty) {
    switch (difficulty) {
      case 'Einfach': return 34;
      case 'Mittel': return 48;
      case 'Schwer': return 55;
      case 'Experte': return 60;
      default: return 48;
    }
  }

  function createPuzzle(fullBoard, difficulty = 'Mittel') {
    const holes = getHolesForDifficulty(difficulty);
    const puzzle = fullBoard.slice();
    const indices = shuffle(Array.from({ length: 81 }, (_, i) => i));
    let removed = 0;

    for (const idx of indices) {
      if (removed >= holes) break;
      const backup = puzzle[idx];
      puzzle[idx] = 0;
      // Preserve unique solution where possible
      if (countSolutions(puzzle, 2) === 1) {
        removed++;
      } else {
        puzzle[idx] = backup;
      }
    }

    // Fallback if uniqueness constraint stopped slightly early on Schwer
    if (removed < holes - 4) {
      for (const idx of indices) {
        if (removed >= holes) break;
        if (puzzle[idx] !== 0) {
          puzzle[idx] = 0;
          removed++;
        }
      }
    }
    return puzzle;
  }

  function generateClassicGame(difficulty = 'Mittel') {
    const solution = generateFullBoard();
    const puzzle = createPuzzle(solution, difficulty);
    return {
      mode: 'classic',
      overlaps: 0,
      difficulty,
      rows: 9,
      cols: 9,
      subgrids: [{ id: 0, rowOffset: 0, colOffset: 0 }],
      cells: buildCellMapFromClassic(puzzle, solution),
    };
  }

  function buildCellMapFromClassic(puzzle, solution) {
    const cells = {};
    for (let r = 0; r < 9; r++) {
      for (let c = 0; c < 9; c++) {
        const idx = r * 9 + c;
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
    shuffle,
    isValidPlacement,
    generateFullBoard,
    solveBoard,
    countSolutions,
    createPuzzle,
    getHolesForDifficulty,
    generateClassicGame,
    buildCellMapFromClassic,
  };
})(window);
