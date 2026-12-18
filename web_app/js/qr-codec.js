/**
 * Kompakter QR-Codec für klassische Sudokus & Multi-Sudokus
 * Format: SP1|<overlaps>|<diffCode>|<RLE-Ziffern>
 * Dabei steht a..z für 1..26 aufeinanderfolgende leere Felder (0), und 1..9 für die jeweilige Vorgabe.
 */
(function (global) {
  'use strict';

  const DIFF_TO_CODE = { Einfach: 'E', Mittel: 'M', Schwer: 'S', Experte: 'X', Gescannt: 'G' };
  const CODE_TO_DIFF = { E: 'Einfach', M: 'Mittel', S: 'Schwer', X: 'Experte', G: 'Gescannt' };

  function getOrderedKeys(overlaps) {
    if (overlaps === 0) {
      const keys = [];
      for (let r = 0; r < 9; r++) {
        for (let c = 0; c < 9; c++) keys.push(`${r},${c}`);
      }
      return keys;
    }
    const config = global.MultiSudokuEngine.getLayoutConfig(overlaps);
    return Object.keys(config.cellSubgrids).sort((a, b) => {
      const [ar, ac] = a.split(',').map(Number);
      const [br, bc] = b.split(',').map(Number);
      return ar !== br ? ar - br : ac - bc;
    });
  }

  function encodePuzzle(game, onlyGivens = true) {
    const overlaps = game.mode === 'multi' ? (game.overlaps || 4) : 0;
    const diffCode = DIFF_TO_CODE[game.difficulty] || 'M';
    const keys = getOrderedKeys(overlaps);

    let rle = '';
    let zeroRun = 0;

    function flushZeros() {
      while (zeroRun > 0) {
        const chunk = Math.min(26, zeroRun);
        rle += String.fromCharCode(96 + chunk); // 1 -> 'a', 26 -> 'z'
        zeroRun -= chunk;
      }
    }

    for (const key of keys) {
      const cell = game.cells[key];
      let val = 0;
      if (cell) {
        if (onlyGivens) {
          val = cell.isLocked ? (cell.actualValue || cell.userValue || 0) : 0;
        } else {
          val = cell.isLocked ? cell.actualValue : (cell.userValue || 0);
        }
      }
      if (val >= 1 && val <= 9) {
        flushZeros();
        rle += String(val);
      } else {
        zeroRun++;
      }
    }
    flushZeros();

    return `SP1|${overlaps}|${diffCode}|${rle}`;
  }

  function decodePuzzle(payload) {
    if (!payload || typeof payload !== 'string') return null;
    const trimmed = payload.trim();
    const parts = trimmed.split('|');
    if (parts.length !== 4 || parts[0] !== 'SP1') return null;

    const overlaps = parseInt(parts[1], 10);
    if (isNaN(overlaps) || overlaps < 0 || overlaps > 13) return null;

    const difficulty = CODE_TO_DIFF[parts[2]] || 'Mittel';
    const rle = parts[3];
    const keys = getOrderedKeys(overlaps);

    const digits = [];
    for (let i = 0; i < rle.length; i++) {
      const ch = rle[i];
      if (ch >= '1' && ch <= '9') {
        digits.push(parseInt(ch, 10));
      } else if (ch >= 'a' && ch <= 'z') {
        const count = ch.charCodeAt(0) - 96;
        for (let z = 0; z < count; z++) digits.push(0);
      } else {
        return null;
      }
    }

    if (digits.length !== keys.length) return null;

    const givensMap = {};
    for (let i = 0; i < keys.length; i++) {
      if (digits[i] !== 0) givensMap[keys[i]] = digits[i];
    }

    return { overlaps, difficulty, givensMap };
  }

  function createQrDataUrl(text) {
    if (typeof global.qrcode !== 'function') return null;
    try {
      const qr = global.qrcode(0, 'L');
      qr.addData(text);
      qr.make();
      return qr.createDataURL(3, 2);
    } catch (e) {
      console.warn('QR-Code konnte nicht erzeugt werden:', e);
      return null;
    }
  }

  global.SudokuQRCodec = {
    getOrderedKeys,
    encodePuzzle,
    decodePuzzle,
    createQrDataUrl,
  };
})(window);
