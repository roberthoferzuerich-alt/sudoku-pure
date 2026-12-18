/**
 * Multi-Sudoku Engine (Verschachtelte Sudokus mit Schieberegler 1..8)
 * Erzeugt konfliktfreie, exakt überlappende 3x3-Eckblöcke von 2 (Zwilling) bis 9 Sudokus (Mega-Samurai).
 */
(function (global) {
  'use strict';

  // Baum-Topologie mit garantiert 1 gemeinsamem 3x3-Eckblock pro neuer Verschachtelung.
  // Reihenfolge ist so gewählt, dass jedes neue Sudoku an ein bereits generiertes andockt.
  const BASE_NODES = [
    { rowOffset: 12, colOffset: 12, name: 'Zentrum' },         // 0
    { rowOffset: 6,  colOffset: 6,  name: 'Nord-West' },       // 1 -> 1 Verschachtelung (Zwilling)
    { rowOffset: 18, colOffset: 18, name: 'Süd-Ost' },         // 2 -> 2 Verschachtelungen (3er-Diagonale)
    { rowOffset: 6,  colOffset: 18, name: 'Nord-Ost' },        // 3 -> 3 Verschachtelungen (4er-Kleeblatt)
    { rowOffset: 18, colOffset: 6,  name: 'Süd-West' },        // 4 -> 4 Verschachtelungen (Samurai)
    { rowOffset: 0,  colOffset: 0,  name: 'Flügel NW' },       // 5 -> 5 Verschachtelungen (6er)
    { rowOffset: 24, colOffset: 24, name: 'Flügel SO' },       // 6 -> 6 Verschachtelungen (7er)
    { rowOffset: 0,  colOffset: 24, name: 'Flügel NO' },       // 7 -> 7 Verschachtelungen (8er)
    { rowOffset: 24, colOffset: 0,  name: 'Flügel SW' },       // 8 -> 8 Verschachtelungen (9er Mega-Samurai)
  ];

  const LAYOUT_NAMES = {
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

  const SPECIAL_LAYOUTS = {
    9: [
      { rowOffset: 0, colOffset: 0, name: 'Oben-Links' },
      { rowOffset: 6, colOffset: 3, name: 'Unten-Rechts' },
    ],
    10: [
      { rowOffset: 0, colOffset: 0, name: 'Links-Oben' },
      { rowOffset: 3, colOffset: 6, name: 'Rechts-Unten' },
    ],
    11: [
      { rowOffset: 0, colOffset: 0, name: 'Flügel NW' },
      { rowOffset: 0, colOffset: 3, name: 'Flügel NO' },
      { rowOffset: 3, colOffset: 0, name: 'Flügel SW' },
      { rowOffset: 3, colOffset: 3, name: 'Flügel SO' },
    ],
    12: [
      { rowOffset: 6, colOffset: 6, name: 'Zentrum' },
      { rowOffset: 0, colOffset: 3, name: 'Flügel Nord' },
      { rowOffset: 3, colOffset: 12, name: 'Flügel Ost' },
      { rowOffset: 12, colOffset: 9, name: 'Flügel Süd' },
      { rowOffset: 9, colOffset: 0, name: 'Flügel West' },
    ],
    13: [
      { rowOffset: 3, colOffset: 3, name: 'Blütenmitte' },
      { rowOffset: 0, colOffset: 3, name: 'Blatt Nord' },
      { rowOffset: 6, colOffset: 3, name: 'Blatt Süd' },
      { rowOffset: 3, colOffset: 0, name: 'Blatt West' },
      { rowOffset: 3, colOffset: 6, name: 'Blatt Ost' },
    ],
  };

  function getLayoutConfig(overlaps) {
    const parsed = parseInt(overlaps, 10) || 4;
    const isSpecial = Object.prototype.hasOwnProperty.call(SPECIAL_LAYOUTS, parsed);
    const level = isSpecial ? parsed : Math.max(1, Math.min(8, parsed));

    const rawNodes = isSpecial
      ? SPECIAL_LAYOUTS[level]
      : BASE_NODES.slice(0, level + 1);

    let minR = Infinity;
    let minC = Infinity;
    for (const n of rawNodes) {
      if (n.rowOffset < minR) minR = n.rowOffset;
      if (n.colOffset < minC) minC = n.colOffset;
    }

    const subgrids = rawNodes.map((n, idx) => ({
      id: idx,
      rowOffset: n.rowOffset - minR,
      colOffset: n.colOffset - minC,
      name: n.name,
    }));

    let maxR = 0;
    let maxC = 0;
    for (const sg of subgrids) {
      if (sg.rowOffset + 9 > maxR) maxR = sg.rowOffset + 9;
      if (sg.colOffset + 9 > maxC) maxC = sg.colOffset + 9;
    }

    // Zähle aktive Zellen und überlappende Zellen
    const cellSubgrids = {};
    for (const sg of subgrids) {
      for (let r = 0; r < 9; r++) {
        for (let c = 0; c < 9; c++) {
          const key = `${sg.rowOffset + r},${sg.colOffset + c}`;
          if (!cellSubgrids[key]) cellSubgrids[key] = [];
          cellSubgrids[key].push(sg.id);
        }
      }
    }

    const totalCells = Object.keys(cellSubgrids).length;
    const overlapCells = Object.values(cellSubgrids).filter((arr) => arr.length > 1).length;

    return {
      overlaps: level,
      sudokuCount: subgrids.length,
      title: LAYOUT_NAMES[level],
      rows: maxR,
      cols: maxC,
      subgrids,
      cellSubgrids,
      totalCells,
      overlapCells,
    };
  }

  function generateMultiSudoku(overlaps = 4, difficulty = 'Mittel') {
    const config = getLayoutConfig(overlaps);
    let solutionMap = {};

    // Stark überlappende Sonderformen (Schmetterling, Blume) global per randomisiertem MRV lösen
    if (config.overlaps === 11 || config.overlaps === 13) {
      let solved = null;
      for (let attempt = 0; attempt < 8 && !solved; attempt++) {
        solved = solveMultiSudoku(config.overlaps, {}, { randomize: true, maxSteps: 180000 });
      }
      if (!solved) return generateMultiSudoku(overlaps, difficulty);
      solutionMap = solved;
    } else {
      // Generiere jedes Subgrid der Reihe nach; gemeinsame 3x3-Blöcke werden automatisch übernommen
      for (const sg of config.subgrids) {
        const preFilled = new Array(81).fill(0);
        for (let r = 0; r < 9; r++) {
          for (let c = 0; c < 9; c++) {
            const key = `${sg.rowOffset + r},${sg.colOffset + c}`;
            if (solutionMap[key]) {
              preFilled[r * 9 + c] = solutionMap[key];
            }
          }
        }

        const solved = global.SudokuEngine.generateFullBoard(preFilled);
        if (!solved) {
          return generateMultiSudoku(overlaps, difficulty);
        }

        for (let r = 0; r < 9; r++) {
          for (let c = 0; c < 9; c++) {
            const key = `${sg.rowOffset + r},${sg.colOffset + c}`;
            solutionMap[key] = solved[r * 9 + c];
          }
        }
      }
    }

    // Erzeuge das Rätsel durch Entfernen von Ziffern pro Schwierigkeitsgrad (echtes Rätselheft-Niveau)
    const holeRatio = difficulty === 'Einfach'
      ? 0.48
      : difficulty === 'Mittel'
        ? 0.62
        : difficulty === 'Schwer'
          ? 0.70
          : difficulty === 'Experte'
            ? 0.75
            : 0.62;

    const allKeys = Object.keys(solutionMap);
    const overlapKeys = global.SudokuEngine.shuffle(
      allKeys.filter((k) => config.cellSubgrids[k].length > 1)
    );
    const normalKeys = global.SudokuEngine.shuffle(
      allKeys.filter((k) => config.cellSubgrids[k].length === 1)
    );

    // Bei Schwer/Experte Brückenblöcke gezielt stärker leeren, damit echte Gitter-Kombination nötig ist
    const keys = (difficulty === 'Schwer' || difficulty === 'Experte')
      ? [...overlapKeys, ...normalKeys]
      : global.SudokuEngine.shuffle(allKeys);

    const targetHoles = Math.floor(allKeys.length * holeRatio);
    const minGivensPerSubgrid = difficulty === 'Experte' ? 18 : difficulty === 'Schwer' ? 21 : 24;
    const subgridGivens = new Array(config.subgrids.length).fill(81);

    const puzzleMap = { ...solutionMap };
    let removed = 0;
    for (const key of keys) {
      if (removed >= targetHoles) break;
      const sgs = config.cellSubgrids[key];
      if (sgs.some((id) => subgridGivens[id] <= minGivensPerSubgrid)) continue;
      puzzleMap[key] = 0;
      for (const id of sgs) subgridGivens[id]--;
      removed++;
    }

    const cells = {};
    for (const key of Object.keys(solutionMap)) {
      const [row, col] = key.split(',').map(Number);
      const given = puzzleMap[key] || null;
      cells[key] = {
        row,
        col,
        actualValue: solutionMap[key],
        userValue: given,
        isLocked: given !== null,
        notes: [],
        subgrids: config.cellSubgrids[key],
      };
    }

    return {
      mode: 'multi',
      overlaps: config.overlaps,
      title: config.title,
      difficulty,
      rows: config.rows,
      cols: config.cols,
      subgrids: config.subgrids,
      cells,
    };
  }

  /**
   * Löst ein beliebiges (z.B. gescanntes) Multi-Sudoku anhand seiner gegebenen Zellen.
   * Nutzt globale Constraint-Prüfung über alle zugehörigen Subgrids + MRV-Backtracking.
   */
  function solveMultiSudoku(overlaps, givensMap, { randomize = false, maxSteps = 120000 } = {}) {
    const config = overlaps === 0
      ? {
          overlaps: 0,
          rows: 9,
          cols: 9,
          subgrids: [{ id: 0, rowOffset: 0, colOffset: 0 }],
          cellSubgrids: (() => {
            const m = {};
            for (let r = 0; r < 9; r++) {
              for (let c = 0; c < 9; c++) m[`${r},${c}`] = [0];
            }
            return m;
          })(),
        }
      : getLayoutConfig(overlaps);

    const values = {};
    const allKeys = Object.keys(config.cellSubgrids);
    for (const k of allKeys) {
      values[k] = givensMap[k] ? parseInt(givensMap[k], 10) : 0;
    }

    // Erstelle Peer-Listen pro Zelle (alle Zellen in gleicher Zeile/Spalte/3x3-Block eines gemeinsamen Subgrids)
    const peers = {};
    for (const k of allKeys) {
      const [r, c] = k.split(',').map(Number);
      const peerSet = new Set();
      for (const sgId of config.cellSubgrids[k]) {
        const sg = config.subgrids[sgId];
        const lr = r - sg.rowOffset;
        const lc = c - sg.colOffset;
        const br = Math.floor(lr / 3) * 3;
        const bc = Math.floor(lc / 3) * 3;
        for (let i = 0; i < 9; i++) {
          peerSet.add(`${sg.rowOffset + lr},${sg.colOffset + i}`);
          peerSet.add(`${sg.rowOffset + i},${sg.colOffset + lc}`);
          peerSet.add(`${sg.rowOffset + br + Math.floor(i / 3)},${sg.colOffset + bc + (i % 3)}`);
        }
      }
      peerSet.delete(k);
      peers[k] = Array.from(peerSet);
    }

    // Prüfe ob Anfangsbelegung konfliktfrei ist
    for (const k of allKeys) {
      const v = values[k];
      if (!v) continue;
      if (v < 1 || v > 9) return null;
      for (const p of peers[k]) {
        if (values[p] === v) return null;
      }
    }

    let steps = 0;
    const MAX_STEPS = maxSteps;

    function backtrack() {
      if (++steps > MAX_STEPS) return false;
      let bestKey = null;
      let bestCands = null;

      for (const k of allKeys) {
        if (values[k] !== 0) continue;
        const used = new Uint8Array(10);
        for (const p of peers[k]) {
          const pv = values[p];
          if (pv) used[pv] = 1;
        }
        const cands = [];
        for (let n = 1; n <= 9; n++) {
          if (!used[n]) cands.push(n);
        }
        if (cands.length === 0) return false;
        if (!bestCands || cands.length < bestCands.length) {
          bestKey = k;
          bestCands = cands;
          if (cands.length === 1) break;
        }
      }

      if (bestKey === null) return true;

      const order = randomize ? global.SudokuEngine.shuffle(bestCands) : bestCands;
      for (const n of order) {
        values[bestKey] = n;
        if (backtrack()) return true;
        values[bestKey] = 0;
      }
      return false;
    }

    if (!backtrack()) return null;
    return values;
  }

  /**
   * Baut ein spielbares Game-Objekt aus gescannten/dekodierten Vorgaben.
   */
  function buildGameFromGivens(overlaps, givensMap, difficulty = 'Gescannt') {
    const solution = solveMultiSudoku(overlaps, givensMap);
    if (!solution) return null;

    if (overlaps === 0) {
      const puzzleArr = new Array(81).fill(0);
      const solArr = new Array(81).fill(0);
      for (let r = 0; r < 9; r++) {
        for (let c = 0; c < 9; c++) {
          puzzleArr[r * 9 + c] = givensMap[`${r},${c}`] || 0;
          solArr[r * 9 + c] = solution[`${r},${c}`];
        }
      }
      return {
        mode: 'classic',
        overlaps: 0,
        difficulty,
        rows: 9,
        cols: 9,
        subgrids: [{ id: 0, rowOffset: 0, colOffset: 0 }],
        cells: global.SudokuEngine.buildCellMapFromClassic(puzzleArr, solArr),
      };
    }

    const config = getLayoutConfig(overlaps);
    const cells = {};
    for (const key of Object.keys(config.cellSubgrids)) {
      const [row, col] = key.split(',').map(Number);
      const given = givensMap[key] || null;
      cells[key] = {
        row,
        col,
        actualValue: solution[key],
        userValue: given,
        isLocked: given !== null,
        notes: [],
        subgrids: config.cellSubgrids[key],
      };
    }

    return {
      mode: 'multi',
      overlaps: config.overlaps,
      title: config.title,
      difficulty,
      rows: config.rows,
      cols: config.cols,
      subgrids: config.subgrids,
      cells,
    };
  }

  /**
   * Zeichnet eine übersichtliche Vorschau der Verschachtelung auf ein Canvas.
   */
  function drawLayoutPreview(canvas, overlaps) {
    if (!canvas) return;
    const ctx = canvas.getContext('2d');
    const config = getLayoutConfig(overlaps);
    const W = canvas.width;
    const H = canvas.height;
    ctx.clearRect(0, 0, W, H);

    const pad = 16;
    const cellSize = Math.min((W - pad * 2) / config.cols, (H - pad * 2) / config.rows);
    const offsetX = (W - config.cols * cellSize) / 2;
    const offsetY = (H - config.rows * cellSize) / 2;

    // 1. Zellen zeichnen
    for (const [key, sgs] of Object.entries(config.cellSubgrids)) {
      const [r, c] = key.split(',').map(Number);
      const x = offsetX + c * cellSize;
      const y = offsetY + r * cellSize;
      ctx.fillStyle = sgs.length > 1 ? '#bfdbfe' : '#ffffff';
      ctx.fillRect(x, y, cellSize, cellSize);
      ctx.strokeStyle = '#cbd5e1';
      ctx.lineWidth = 0.5;
      ctx.strokeRect(x, y, cellSize, cellSize);
    }

    // 2. 3x3 Blöcke & Außenrahmen pro Subgrid zeichnen
    for (const sg of config.subgrids) {
      const gx = offsetX + sg.colOffset * cellSize;
      const gy = offsetY + sg.rowOffset * cellSize;
      const gw = 9 * cellSize;

      ctx.strokeStyle = '#64748b';
      ctx.lineWidth = 1;
      for (let i = 1; i <= 2; i++) {
        ctx.beginPath();
        ctx.moveTo(gx + i * 3 * cellSize, gy);
        ctx.lineTo(gx + i * 3 * cellSize, gy + gw);
        ctx.stroke();

        ctx.beginPath();
        ctx.moveTo(gx, gy + i * 3 * cellSize);
        ctx.lineTo(gx + gw, gy + i * 3 * cellSize);
        ctx.stroke();
      }

      ctx.strokeStyle = '#1e3a8a';
      ctx.lineWidth = 2;
      ctx.strokeRect(gx, gy, gw, gw);
    }
  }

  global.MultiSudokuEngine = {
    LAYOUT_NAMES,
    getLayoutConfig,
    generateMultiSudoku,
    solveMultiSudoku,
    buildGameFromGivens,
    drawLayoutPreview,
  };
})(window);
