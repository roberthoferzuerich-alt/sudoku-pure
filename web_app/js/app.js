/**
 * Sudoku Pure Web – Hauptcontroller
 * Vereint Klassisches 9x9 Sudoku, Multi-Sudoku (mit Verschachtelungs-Schieberegler),
 * Druckstudio, Heft-Scanner, Statistik & Theme-Management.
 */
(function (global) {
  'use strict';

  const AppState = {
    currentView: 'home',
    viewHistory: [],
    homeDifficulty: 'Mittel',
    multiDifficulty: 'Mittel',
    multiOverlaps: 4,

    // Aktives Spiel (classic oder multi)
    game: null,
    selectedKey: null,
    errors: 0,
    maxErrors: 3,
    secondsElapsed: 0,
    score: 0,
    isGameOver: false,
    isWon: false,
    isNotesMode: false,
    history: [],
    celebratingKeys: new Set(),
    activeHint: null, // { key, value, title, reason, regionKeys: Set }
    boardZoom: 1,
    timerId: null,
  };

  /* ========================================================================
     NAVIGATION & THEME
     ======================================================================== */
  function applyTheme(theme) {
    document.documentElement.setAttribute('data-theme', theme);
    const icon = document.getElementById('theme-icon');
    if (icon) icon.textContent = theme === 'dark' ? '☀️' : '🌙';
    global.SudokuStorage.setTheme(theme);
  }

  function navigateTo(viewName, pushHistory = true) {
    if (AppState.currentView === 'scanner' && viewName !== 'scanner') {
      global.BookletScanner.stopAllCameras();
    }
    if (AppState.currentView === 'game' && viewName !== 'game') {
      stopTimer();
      persistCurrentGame();
    }

    if (pushHistory && AppState.currentView !== viewName) {
      AppState.viewHistory.push(AppState.currentView);
    }
    AppState.currentView = viewName;

    document.querySelectorAll('.view').forEach((v) => {
      v.classList.toggle('active', v.id === `view-${viewName}`);
    });

    document.querySelectorAll('.nav-pill, .mob-nav-btn').forEach((btn) => {
      btn.classList.toggle('active', btn.getAttribute('data-view') === viewName);
    });

    const backBtn = document.getElementById('btn-back');
    if (backBtn) {
      backBtn.classList.toggle('hidden', viewName === 'home');
    }

    // View-spezifische Aktualisierungen
    if (viewName === 'home') updateHomeHints();
    if (viewName === 'multi-setup') updateMultiSetupUI();
    if (viewName === 'settings') renderSettingsView();
    if (viewName === 'profile') renderStatsView();
    if (viewName === 'print') {
      global.PrintStudio.updatePreview(AppState.game, true);
      global.PrintStudio.renderSavedBooklets();
      global.PrintStudio.syncBooklets();
    }
    if (viewName === 'game' && AppState.game && !AppState.isGameOver) startTimer();
  }

  function goBack() {
    const prev = AppState.viewHistory.pop() || 'home';
    navigateTo(prev, false);
  }

  /* ========================================================================
     HOME & MULTI-SUDOKU SETUP
     ======================================================================== */
  function updateHomeHints() {
    const settings = global.SudokuStorage.getSettings();
    const labelEl = document.getElementById('home-variant-label');
    if (labelEl) {
      const varShort = settings.variant === 'diagonal'
        ? ' X'
        : settings.variant === 'hyper' && settings.gridSize === 9
          ? ' Hyper'
          : '';
      labelEl.textContent = `${settings.gridSize}×${settings.gridSize}${varShort}`;
    }

    const savedClassic = global.SudokuStorage.loadActiveGame('classic');
    const continueBtn = document.getElementById('btn-continue-classic');
    const hint = document.getElementById('saved-game-hint');

    if (savedClassic && !savedClassic.isGameOver) {
      continueBtn.disabled = false;
      const errText = savedClassic.maxErrors > 0 ? `${savedClassic.errors}/${savedClassic.maxErrors}` : `${savedClassic.errors}`;
      hint.textContent = `Gespeichertes Spiel: ${savedClassic.game.title || '9×9'} (${savedClassic.game.difficulty}) · Zeit ${formatTime(savedClassic.secondsElapsed)} · Fehler ${errText}`;
    } else {
      continueBtn.disabled = true;
      hint.textContent = `Aktive Variante: ${settings.gridSize}×${settings.gridSize} (${settings.variant === 'diagonal' ? 'Diagonal-X' : settings.variant === 'hyper' ? 'Hyper/Windoku' : 'Klassisch'}) – ändere sie jederzeit unter ⚙️ Varianten.`;
    }
  }

  function renderSettingsView() {
    const s = global.SudokuStorage.getSettings();
    document.querySelectorAll('#settings-size-chips .chip').forEach((c) => {
      c.classList.toggle('active', parseInt(c.getAttribute('data-grid-size'), 10) === s.gridSize);
    });
    document.querySelectorAll('#settings-variant-chips .chip').forEach((c) => {
      const v = c.getAttribute('data-variant');
      const disabled = (v === 'hyper' && s.gridSize !== 9) || (v === 'diagonal' && s.gridSize >= 12);
      c.disabled = disabled;
      c.style.opacity = disabled ? '0.45' : '1';
      c.classList.toggle('active', v === s.variant);
    });
    document.querySelectorAll('#settings-errors-chips .chip').forEach((c) => {
      c.classList.toggle('active', parseInt(c.getAttribute('data-max-errors'), 10) === s.maxErrors);
    });

    const hlEl = document.getElementById('setting-highlight-errors');
    const tmEl = document.getElementById('setting-show-timer');
    if (hlEl) hlEl.checked = !!s.highlightErrors;
    if (tmEl) tmEl.checked = !!s.showTimer;

    const sizeCfg = global.SudokuEngine.getSizeConfig(s.gridSize);
    const sizeHint = document.getElementById('settings-size-hint');
    if (sizeHint) {
      sizeHint.textContent = `${sizeCfg.label} · Zeichen: ${sizeCfg.symbols.join(', ')}`;
    }
    const varHint = document.getElementById('settings-variant-hint');
    if (varHint) {
      varHint.textContent = s.variant === 'diagonal'
        ? 'Diagonal-Sudoku (Sudoku-X): Auch beide Hauptdiagonalen (lila getönt) enthalten jedes Zeichen genau einmal.'
        : s.variant === 'hyper'
          ? 'Hyper-Sudoku (Windoku, nur 9×9): 4 zusätzliche grün getönte 3×3-Fenster müssen jeweils 1–9 enthalten.'
          : 'Standard-Regeln: Jedes Zeichen 1× pro Zeile, Spalte und Block.';
    }
  }

  function updateMultiSetupUI() {
    const cfg = global.MultiSudokuEngine.getLayoutConfig(AppState.multiOverlaps);
    const badge = document.getElementById('overlap-badge');
    const isSpecial = cfg.overlaps >= 9;
    if (badge) {
      badge.textContent = isSpecial
        ? `${cfg.title} · ${cfg.sudokuCount} Sudokus`
        : `${cfg.overlaps} Verschachtelung${cfg.overlaps > 1 ? 'en' : ''} · ${cfg.sudokuCount} Sudokus (${cfg.title})`;
    }

    document.querySelectorAll('#multi-special-chips .chip').forEach((c) => {
      c.classList.toggle('active', parseInt(c.getAttribute('data-special-ov'), 10) === AppState.multiOverlaps);
    });

    const info = document.getElementById('multi-layout-info');
    if (info) {
      info.innerHTML = `
        <strong>${cfg.title}</strong><br>
        • <strong>${cfg.sudokuCount}</strong> verschachtelte 9×9-Sudokus (${cfg.rows}×${cfg.cols} Gesamtraster)<br>
        • <strong>${cfg.overlapCells}</strong> geteilte Überlappungszellen<br>
        • Insgesamt <strong>${cfg.totalCells}</strong> aktive Felder
      `;
    }

    const previewCanvas = document.getElementById('multi-preview-canvas');
    global.MultiSudokuEngine.drawLayoutPreview(previewCanvas, AppState.multiOverlaps);

    const savedMulti = global.SudokuStorage.loadActiveGame('multi');
    const contBtn = document.getElementById('btn-continue-multi');
    if (contBtn) {
      contBtn.classList.toggle('hidden', !(savedMulti && !savedMulti.isGameOver));
    }
  }

  /* ========================================================================
     SPIEL-INITIALISIERUNG & PERSISTENZ
     ======================================================================== */
  function formatTime(sec) {
    const s = Math.max(0, Math.floor(sec || 0));
    const m = String(Math.floor(s / 60)).padStart(2, '0');
    const r = String(s % 60).padStart(2, '0');
    return `${m}:${r}`;
  }

  function startTimer() {
    stopTimer();
    AppState.timerId = setInterval(() => {
      if (AppState.isGameOver || AppState.currentView !== 'game') return;
      AppState.secondsElapsed += 1;
      updateStatusBar();
      if (AppState.secondsElapsed % 10 === 0) {
        persistCurrentGame();
      }
    }, 1000);
  }

  function stopTimer() {
    if (AppState.timerId) {
      clearInterval(AppState.timerId);
      AppState.timerId = null;
    }
  }

  function loadGameIntoState(game, restored = null) {
    stopTimer();
    const settings = global.SudokuStorage.getSettings();
    AppState.game = game;
    AppState.selectedKey = null;
    AppState.errors = restored ? restored.errors : 0;
    AppState.maxErrors = restored && restored.maxErrors !== undefined
      ? restored.maxErrors
      : (game.mode === 'multi' ? 5 : settings.maxErrors);
    AppState.secondsElapsed = restored ? restored.secondsElapsed : 0;
    AppState.score = restored ? restored.score : 0;
    AppState.isGameOver = restored ? !!restored.isGameOver : false;
    AppState.isWon = restored ? !!restored.isWon : false;
    AppState.isNotesMode = false;
    AppState.history = [];
    AppState.celebratingKeys = new Set();
    AppState.activeHint = null;
    AppState.boardZoom = 1;
    hideHintBanner();

    document.getElementById('game-modal').classList.add('hidden');
    persistCurrentGame();
    renderGameView();
    navigateTo('game');
    if (!AppState.isGameOver) startTimer();
  }

  function startNewClassicGame(difficulty = AppState.homeDifficulty) {
    const s = global.SudokuStorage.getSettings();
    const game = global.SudokuEngine.generateClassicGame(difficulty, {
      size: s.gridSize,
      variant: s.variant,
    });
    loadGameIntoState(game);
  }

  function startNewMultiGame(overlaps = AppState.multiOverlaps, difficulty = AppState.multiDifficulty) {
    const game = global.MultiSudokuEngine.generateMultiSudoku(overlaps, difficulty);
    loadGameIntoState(game);
  }

  function persistCurrentGame() {
    if (!AppState.game) return;
    global.SudokuStorage.saveActiveGame({
      mode: AppState.game.mode,
      game: AppState.game,
      errors: AppState.errors,
      maxErrors: AppState.maxErrors,
      secondsElapsed: AppState.secondsElapsed,
      score: AppState.score,
      isGameOver: AppState.isGameOver,
      isWon: AppState.isWon,
    });
  }

  /* ========================================================================
     SPIELLOGIK (Eingabe, Notizen, Undo, Wellen-Animation, Punkte, Sieg)
     ======================================================================== */
  function saveToHistory() {
    if (!AppState.game) return;
    const snapshot = {};
    for (const [k, cell] of Object.entries(AppState.game.cells)) {
      snapshot[k] = { ...cell, notes: cell.notes.slice() };
    }
    AppState.history.push(snapshot);
    if (AppState.history.length > 20) AppState.history.shift();
  }

  function undoMove() {
    if (AppState.isGameOver || AppState.history.length === 0) return;
    AppState.game.cells = AppState.history.pop();
    persistCurrentGame();
    renderBoard();
    renderNumberPad();
  }

  function updateScore() {
    const g = AppState.game;
    if (!g) return;
    const basePoints = 50;
    let mult = 1.0;
    if (g.difficulty === 'Mittel') mult = 1.5;
    if (g.difficulty === 'Schwer') mult = 2.5;
    if (g.difficulty === 'Experte') mult = 3.5;
    if (g.mode === 'multi') mult *= 1 + g.overlaps * 0.15;

    const timeBonus = Math.max(0, Math.min(500, 1000 - Math.floor(AppState.secondsElapsed / 2)));
    const penalty = AppState.errors * 100;
    const correctCells = Object.values(g.cells).filter(
      (c) => !c.isLocked && c.userValue === c.actualValue
    ).length;

    AppState.score = Math.max(0, Math.round(correctCells * basePoints * mult + timeBonus - penalty));
  }

  function getPeerKeys(key) {
    const g = AppState.game;
    const cell = g.cells[key];
    if (!cell) return [];
    const peerSet = new Set();

    if (g.mode === 'classic' && (g.size || 9) !== 9) {
      const size = g.size;
      const boxR = g.boxR || 3;
      const boxC = g.boxC || 3;
      const br = Math.floor(cell.row / boxR) * boxR;
      const bc = Math.floor(cell.col / boxC) * boxC;
      for (let i = 0; i < size; i++) {
        peerSet.add(`${cell.row},${i}`);
        peerSet.add(`${i},${cell.col}`);
      }
      for (let r = br; r < br + boxR; r++) {
        for (let c = bc; c < bc + boxC; c++) peerSet.add(`${r},${c}`);
      }
      if (g.variant === 'diagonal') {
        if (cell.row === cell.col) {
          for (let i = 0; i < size; i++) peerSet.add(`${i},${i}`);
        }
        if (cell.row + cell.col === size - 1) {
          for (let i = 0; i < size; i++) peerSet.add(`${i},${size - 1 - i}`);
        }
      }
      peerSet.delete(key);
      return Array.from(peerSet);
    }

    for (const sgId of cell.subgrids) {
      const sg = g.subgrids[sgId];
      const lr = cell.row - sg.rowOffset;
      const lc = cell.col - sg.colOffset;
      const br = Math.floor(lr / 3) * 3;
      const bc = Math.floor(lc / 3) * 3;

      for (let i = 0; i < 9; i++) {
        peerSet.add(`${sg.rowOffset + lr},${sg.colOffset + i}`);
        peerSet.add(`${sg.rowOffset + i},${sg.colOffset + lc}`);
        peerSet.add(`${sg.rowOffset + br + Math.floor(i / 3)},${sg.colOffset + bc + (i % 3)}`);
      }
    }

    if (g.mode === 'classic' && g.variant === 'diagonal') {
      if (cell.row === cell.col) {
        for (let i = 0; i < 9; i++) peerSet.add(`${i},${i}`);
      }
      if (cell.row + cell.col === 8) {
        for (let i = 0; i < 9; i++) peerSet.add(`${i},${8 - i}`);
      }
    }

    if (g.mode === 'classic' && g.variant === 'hyper') {
      const wi = global.SudokuEngine.getHyperWindowIndex(cell.row, cell.col);
      if (wi !== -1) {
        const w = global.SudokuEngine.HYPER_WINDOWS[wi];
        for (let r = w.r0; r < w.r0 + 3; r++) {
          for (let c = w.c0; c < w.c0 + 3; c++) peerSet.add(`${r},${c}`);
        }
      }
    }

    peerSet.delete(key);
    return Array.from(peerSet);
  }

  function clearRelatedNotes(key, value) {
    const peers = getPeerKeys(key);
    for (const pk of peers) {
      const pCell = AppState.game.cells[pk];
      if (pCell && pCell.notes.length > 0) {
        pCell.notes = pCell.notes.filter((n) => n !== value);
      }
    }
  }

  function isCellSolved(cell) {
    return cell && (cell.isLocked || (cell.userValue !== null && cell.userValue === cell.actualValue));
  }

  function checkAreaCompletion(key) {
    const g = AppState.game;
    const cell = g.cells[key];
    if (!cell) return;
    const completed = new Set();

    for (const sgId of cell.subgrids) {
      const sg = g.subgrids[sgId];
      const lr = cell.row - sg.rowOffset;
      const lc = cell.col - sg.colOffset;

      const rowKeys = Array.from({ length: 9 }, (_, i) => `${sg.rowOffset + lr},${sg.colOffset + i}`);
      if (rowKeys.every((k) => isCellSolved(g.cells[k]))) rowKeys.forEach((k) => completed.add(k));

      const colKeys = Array.from({ length: 9 }, (_, i) => `${sg.rowOffset + i},${sg.colOffset + lc}`);
      if (colKeys.every((k) => isCellSolved(g.cells[k]))) colKeys.forEach((k) => completed.add(k));

      const br = Math.floor(lr / 3) * 3;
      const bc = Math.floor(lc / 3) * 3;
      const boxKeys = [];
      for (let r = 0; r < 3; r++) {
        for (let c = 0; c < 3; c++) boxKeys.push(`${sg.rowOffset + br + r},${sg.colOffset + bc + c}`);
      }
      if (boxKeys.every((k) => isCellSolved(g.cells[k]))) boxKeys.forEach((k) => completed.add(k));
    }

    if (completed.size > 0) {
      triggerWaveCelebration(Array.from(completed));
    }
  }

  function triggerWaveCelebration(keys) {
    keys.forEach((k, idx) => {
      setTimeout(() => {
        AppState.celebratingKeys.add(k);
        const el = document.querySelector(`.cell[data-key="${k}"]`);
        if (el) el.classList.add('celebrating');
      }, idx * 35);
    });

    setTimeout(() => {
      keys.forEach((k) => {
        AppState.celebratingKeys.delete(k);
        const el = document.querySelector(`.cell[data-key="${k}"]`);
        if (el) el.classList.remove('celebrating');
      });
    }, keys.length * 35 + 1600);
  }

  function setNumber(value) {
    if (!AppState.game || !AppState.selectedKey || AppState.isGameOver) return;
    const cell = AppState.game.cells[AppState.selectedKey];
    if (!cell || cell.isLocked) return;
    hideHintBanner();

    saveToHistory();

    if (AppState.isNotesMode && value !== 0) {
      if (cell.userValue !== null) cell.userValue = null;
      if (cell.notes.includes(value)) {
        cell.notes = cell.notes.filter((n) => n !== value);
      } else {
        cell.notes = [...cell.notes, value].sort((a, b) => a - b);
      }
    } else {
      if (value !== 0 && value !== cell.actualValue) {
        AppState.errors += 1;
        if (AppState.maxErrors > 0 && AppState.errors >= AppState.maxErrors) {
          AppState.isGameOver = true;
          AppState.isWon = false;
          stopTimer();
        }
      }

      cell.userValue = value === 0 ? null : value;
      if (value !== 0) cell.notes = [];

      if (cell.userValue === cell.actualValue) {
        clearRelatedNotes(AppState.selectedKey, value);
        checkAreaCompletion(AppState.selectedKey);
        updateScore();
      }
    }

    // Sieg prüfen
    const allSolved = Object.values(AppState.game.cells).every(isCellSolved);
    if (allSolved) {
      AppState.isGameOver = true;
      AppState.isWon = true;
      stopTimer();
      updateScore();
    }

    persistCurrentGame();
    updateStatusBar();
    renderBoard();
    renderNumberPad();

    if (AppState.isGameOver) {
      handleGameFinished();
    }
  }

  function fillAllPossibleNotes() {
    if (!AppState.game || AppState.isGameOver) return;
    saveToHistory();
    const g = AppState.game;

    for (const [key, cell] of Object.entries(g.cells)) {
      if (cell.isLocked || cell.userValue !== null) continue;
      const peers = getPeerKeys(key);
      const used = new Set();
      for (const pk of peers) {
        const p = g.cells[pk];
        const v = p.isLocked ? p.actualValue : p.userValue;
        if (v) used.add(v);
      }
      const notes = [];
      for (let n = 1; n <= 9; n++) {
        if (!used.has(n)) notes.push(n);
      }
      cell.notes = notes;
    }

    persistCurrentGame();
    renderBoard();
  }

  function getCandidatesForKey(key) {
    const g = AppState.game;
    const cell = g.cells[key];
    if (!cell || isCellSolved(cell)) return [];
    const maxVal = g.mode === 'classic' ? (g.size || 9) : 9;
    const used = new Set();
    for (const pk of getPeerKeys(key)) {
      const p = g.cells[pk];
      if (!p) continue;
      const v = p.isLocked ? p.actualValue : (p.userValue === p.actualValue ? p.userValue : null);
      if (v) used.add(v);
    }
    const cands = [];
    for (let n = 1; n <= maxVal; n++) {
      if (!used.has(n)) cands.push(n);
    }
    return cands;
  }

  function findExplainedHint() {
    const g = AppState.game;
    if (!g) return null;
    const openKeys = Object.keys(g.cells).filter((k) => !isCellSolved(g.cells[k]));
    if (openKeys.length === 0) return null;

    // 1. Naked Single (besonders wertvoll auf Brückenfeldern!)
    let bestNaked = null;
    for (const k of openKeys) {
      const cands = getCandidatesForKey(k);
      if (cands.length === 1) {
        const cell = g.cells[k];
        if (cell.subgrids.length > 1) {
          bestNaked = { key: k, value: cands[0], isBridge: true };
          break;
        }
        if (!bestNaked) bestNaked = { key: k, value: cands[0], isBridge: false };
      }
    }
    if (bestNaked) {
      return {
        key: bestNaked.key,
        value: bestNaked.value,
        title: bestNaked.isBridge
          ? '💡 Brücken-Ausschluss (Naked Single)'
          : '💡 Einziger Kandidat (Naked Single)',
        reason: bestNaked.isBridge
          ? `Dieses hellblaue Brückenfeld gehört zu mehreren Sudokus gleichzeitig. Durch Kombination beider Gitter sind alle anderen 8 Ziffern bereits gesperrt – es passt nur die ${bestNaked.value}!`
          : `Alle anderen 8 Ziffern kommen bereits in Zeile, Spalte oder 3×3-Block dieses Feldes vor – daher muss hier eine ${bestNaked.value} stehen.`,
        regionKeys: new Set(getPeerKeys(bestNaked.key)),
      };
    }

    // 2. Hidden Single in 3x3-Block, Zeile oder Spalte eines Subgrids
    for (const sg of g.subgrids) {
      const sgLabel = g.mode === 'multi' ? ` (${sg.name || `Sudoku #${sg.id + 1}`})` : '';

      // 2a. 3x3-Blöcke
      for (let br = 0; br < 3; br++) {
        for (let bc = 0; bc < 3; bc++) {
          const boxKeys = [];
          for (let r = 0; r < 3; r++) {
            for (let c = 0; c < 3; c++) {
              boxKeys.push(`${sg.rowOffset + br * 3 + r},${sg.colOffset + bc * 3 + c}`);
            }
          }
          for (let n = 1; n <= 9; n++) {
            const possible = boxKeys.filter((k) => !isCellSolved(g.cells[k]) && getCandidatesForKey(k).includes(n));
            if (possible.length === 1) {
              return {
                key: possible[0],
                value: n,
                title: `💡 Einziger Platz im 3×3-Block${sgLabel}`,
                reason: `Die Ziffer ${n} passt in diesem markierten 3×3-Block nur noch in genau dieses eine Feld – alle anderen freien Felder im Block sind durch Zeilen/Spalten blockiert.`,
                regionKeys: new Set(boxKeys),
              };
            }
          }
        }
      }

      // 2b. Zeilen
      for (let lr = 0; lr < 9; lr++) {
        const rowKeys = Array.from({ length: 9 }, (_, i) => `${sg.rowOffset + lr},${sg.colOffset + i}`);
        for (let n = 1; n <= 9; n++) {
          const possible = rowKeys.filter((k) => !isCellSolved(g.cells[k]) && getCandidatesForKey(k).includes(n));
          if (possible.length === 1) {
            return {
              key: possible[0],
              value: n,
              title: `💡 Einziger Platz in der Zeile${sgLabel}`,
              reason: `In dieser markierten Zeile kann die Ziffer ${n} nur noch in diesem einen Feld stehen.`,
              regionKeys: new Set(rowKeys),
            };
          }
        }
      }

      // 2c. Spalten
      for (let lc = 0; lc < 9; lc++) {
        const colKeys = Array.from({ length: 9 }, (_, i) => `${sg.rowOffset + i},${sg.colOffset + lc}`);
        for (let n = 1; n <= 9; n++) {
          const possible = colKeys.filter((k) => !isCellSolved(g.cells[k]) && getCandidatesForKey(k).includes(n));
          if (possible.length === 1) {
            return {
              key: possible[0],
              value: n,
              title: `💡 Einziger Platz in der Spalte${sgLabel}`,
              reason: `In dieser markierten Spalte gibt es für die Ziffer ${n} nur noch dieses eine freie Feld.`,
              regionKeys: new Set(colKeys),
            };
          }
        }
      }
    }

    // 3. Fortgeschrittener Fallback: Zelle mit den wenigsten Kandidaten (oder ausgewählte Zelle)
    let targetKey = AppState.selectedKey && !isCellSolved(g.cells[AppState.selectedKey])
      ? AppState.selectedKey
      : openKeys.reduce((best, k) => (getCandidatesForKey(k).length < getCandidatesForKey(best).length ? k : best), openKeys[0]);
    const cands = getCandidatesForKey(targetKey);
    const solVal = g.cells[targetKey].actualValue;
    return {
      key: targetKey,
      value: solVal,
      title: '💡 Fortgeschrittener Logik-Tipp',
      reason: `Für dieses Feld kommen aktuell noch [${cands.join(', ')}] in Frage. Durch weiterführenden Ausschluss (Paare/Ketten) ergibt sich hier die ${solVal}.`,
      regionKeys: new Set(getPeerKeys(targetKey)),
    };
  }

  function showHintBanner(hint) {
    const banner = document.getElementById('hint-banner');
    if (!banner || !hint) return;
    document.getElementById('hint-banner-title').textContent = hint.title;
    document.getElementById('hint-banner-body').textContent = hint.reason;
    banner.classList.remove('hidden');
  }

  function hideHintBanner() {
    AppState.activeHint = null;
    const banner = document.getElementById('hint-banner');
    if (banner) banner.classList.add('hidden');
  }

  function giveHint() {
    if (!AppState.game || AppState.isGameOver) return;
    const hint = findExplainedHint();
    if (!hint) return;
    AppState.activeHint = hint;
    AppState.selectedKey = hint.key;
    showHintBanner(hint);
    renderBoard();
  }

  function applyActiveHint() {
    if (!AppState.activeHint) return;
    const { key, value } = AppState.activeHint;
    hideHintBanner();
    AppState.selectedKey = key;
    const prevNotes = AppState.isNotesMode;
    AppState.isNotesMode = false;
    setNumber(value);
    AppState.isNotesMode = prevNotes;
    updateToolButtons();
  }

  function handleGameFinished() {
    global.SudokuStorage.recordGameResult({
      mode: AppState.game.mode,
      difficulty: AppState.game.difficulty,
      won: AppState.isWon,
      score: AppState.score,
      secondsElapsed: AppState.secondsElapsed,
    });
    global.SudokuStorage.clearActiveGame(AppState.game.mode);

    if (AppState.isWon && typeof global.confetti === 'function') {
      global.confetti({ particleCount: 110, spread: 80, origin: { y: 0.6 } });
    }

    setTimeout(() => {
      document.getElementById('modal-emoji').textContent = AppState.isWon ? '🎉' : '💀';
      document.getElementById('modal-title').textContent = AppState.isWon ? 'Gewonnen!' : 'Game Over';
      document.getElementById('modal-message').textContent = AppState.isWon
        ? `Super! Du hast das Rätsel in ${formatTime(AppState.secondsElapsed)} gelöst.`
        : `Leider hast du ${AppState.maxErrors} Fehler gemacht.`;
      document.getElementById('modal-stats').innerHTML = `
        <strong>Punkte:</strong> ${AppState.score} · <strong>Zeit:</strong> ${formatTime(AppState.secondsElapsed)} · <strong>Schwierigkeit:</strong> ${AppState.game.difficulty}
      `;
      document.getElementById('game-modal').classList.remove('hidden');
    }, 450);
  }

  /* ========================================================================
     RENDERING (Board, Status, NumberPad, Stats)
     ======================================================================== */
  function renderGameView() {
    const g = AppState.game;
    if (!g) return;

    document.getElementById('game-mode-title').textContent =
      g.mode === 'multi'
        ? `Multi-Sudoku · ${g.title}`
        : `Sudoku Pure · ${g.title || '9×9'}`;
    document.getElementById('game-difficulty-badge').textContent = g.difficulty;

    document.querySelectorAll('.multi-only').forEach((el) => {
      el.classList.toggle('hidden', g.mode !== 'multi' && (g.size || 9) < 12);
    });

    updateStatusBar();
    updateToolButtons();
    renderBoard();
    renderNumberPad();
  }

  function updateStatusBar() {
    const settings = global.SudokuStorage.getSettings();
    const errEl = document.getElementById('stat-errors');
    const errMax = AppState.maxErrors > 0 ? `/${AppState.maxErrors}` : ' (∞)';
    errEl.innerHTML = `Fehler: <strong>${AppState.errors}${errMax}</strong>`;
    errEl.classList.toggle('has-error', AppState.errors > 0);

    document.getElementById('stat-score').innerHTML = `Punkte: <strong>${AppState.score}</strong>`;
    const timerEl = document.getElementById('stat-timer');
    timerEl.classList.toggle('hidden', !settings.showTimer);
    timerEl.innerHTML = `⏱ <strong>${formatTime(AppState.secondsElapsed)}</strong>`;
  }

  function updateToolButtons() {
    const notesBtn = document.getElementById('btn-notes-mode');
    if (notesBtn) notesBtn.classList.toggle('active', AppState.isNotesMode);
  }

  function computeCellSize(game) {
    const vw = Math.min(window.innerWidth - 36, 860);
    if (game.mode === 'classic') {
      const sz = game.size || 9;
      const maxPx = sz <= 6 ? 68 : sz === 9 ? 54 : sz === 12 ? 42 : 34;
      return Math.max(24, Math.min(maxPx, Math.floor(vw / sz)));
    }
    const maxDim = Math.max(game.rows, game.cols);
    return Math.max(22, Math.min(34, Math.floor(vw / maxDim)));
  }

  function renderBoard() {
    const g = AppState.game;
    const container = document.getElementById('sudoku-board-container');
    if (!g || !container) return;

    const cellSize = computeCellSize(g);
    const selectedCell = AppState.selectedKey ? g.cells[AppState.selectedKey] : null;
    const selectedVal = selectedCell
      ? (selectedCell.isLocked ? selectedCell.actualValue : selectedCell.userValue)
      : null;
    const peerSet = new Set(AppState.selectedKey ? getPeerKeys(AppState.selectedKey) : []);

    const grid = document.createElement('div');
    grid.className = `sudoku-grid ${g.mode === 'classic' ? 'classic-grid' : 'multi-grid'}`;
    grid.style.setProperty('--cell-size', `${cellSize}px`);
    grid.style.gridTemplateColumns = `repeat(${g.cols}, ${cellSize}px)`;
    grid.style.gridTemplateRows = `repeat(${g.rows}, ${cellSize}px)`;

    for (let r = 0; r < g.rows; r++) {
      for (let c = 0; c < g.cols; c++) {
        const key = `${r},${c}`;
        const cell = g.cells[key];
        const el = document.createElement('div');

        if (!cell) {
          el.className = 'cell empty-void';
          grid.appendChild(el);
          continue;
        }

        el.className = 'cell';
        el.dataset.key = key;

        if (cell.subgrids.length > 1) el.classList.add('overlap-cell');
        if (cell.isLocked) el.classList.add('locked');

        const settings = global.SudokuStorage.getSettings();
        const gSize = g.mode === 'classic' ? (g.size || 9) : 9;
        const displayVal = cell.isLocked ? cell.actualValue : cell.userValue;
        const isWrong = settings.highlightErrors && !cell.isLocked && cell.userValue !== null && cell.userValue !== cell.actualValue;
        if (isWrong) el.classList.add('wrong');

        if (g.mode === 'classic' && g.variant === 'diagonal' && (r === c || r + c === gSize - 1)) {
          el.classList.add('diagonal-cell');
        }
        if (g.mode === 'classic' && g.variant === 'hyper' && global.SudokuEngine.getHyperWindowIndex(r, c) !== -1) {
          el.classList.add('hyper-cell');
        }

        if (AppState.selectedKey === key) {
          el.classList.add('selected');
        } else if (selectedVal && displayVal === selectedVal) {
          el.classList.add('same-number');
        } else if (peerSet.has(key)) {
          el.classList.add('peer');
        }

        if (AppState.celebratingKeys.has(key)) {
          el.classList.add('celebrating');
        }
        if (AppState.activeHint) {
          if (AppState.activeHint.key === key) el.classList.add('hint-target');
          else if (AppState.activeHint.regionKeys.has(key)) el.classList.add('hint-region');
        }

        // Block-Ränder (dynamisch für 4x4, 6x6, 9x9, 12x12, 16x16 & Multi-Sudoku)
        if (g.mode === 'classic' && gSize !== 9) {
          const boxR = g.boxR || 3;
          const boxC = g.boxC || 3;
          if (r === 0 || r % boxR === 0) el.classList.add('b-top');
          if (r === gSize - 1 || r % boxR === boxR - 1) el.classList.add('b-bottom');
          if (c === 0 || c % boxC === 0) el.classList.add('b-left');
          if (c === gSize - 1 || c % boxC === boxC - 1) el.classList.add('b-right');
        } else {
          for (const sgId of cell.subgrids) {
            const sg = g.subgrids[sgId];
            const lr = r - sg.rowOffset;
            const lc = c - sg.colOffset;
            if (lr === 0 || lr % 3 === 0) el.classList.add('b-top');
            if (lr === 8 || lr % 3 === 2) el.classList.add('b-bottom');
            if (lc === 0 || lc % 3 === 0) el.classList.add('b-left');
            if (lc === 8 || lc % 3 === 2) el.classList.add('b-right');
          }
        }

        if (displayVal) {
          el.textContent = global.SudokuEngine.valueToSymbol(displayVal, gSize);
        } else if (cell.notes && cell.notes.length > 0) {
          const notesWrap = document.createElement('div');
          notesWrap.className = 'notes-grid';
          for (let n = 1; n <= Math.min(9, gSize); n++) {
            const nd = document.createElement('span');
            nd.className = 'note-digit';
            nd.textContent = cell.notes.includes(n) ? global.SudokuEngine.valueToSymbol(n, gSize) : '';
            notesWrap.appendChild(nd);
          }
          el.appendChild(notesWrap);
        }

        el.addEventListener('click', () => {
          AppState.selectedKey = key;
          renderBoard();
        });

        grid.appendChild(el);
      }
    }

    container.style.transform = `scale(${AppState.boardZoom})`;
    container.innerHTML = '';
    container.appendChild(grid);
  }

  function getRemainingCount(num) {
    const g = AppState.game;
    if (!g) return 9;
    let totalNeeded = 0;
    let placedCorrectly = 0;
    for (const cell of Object.values(g.cells)) {
      if (cell.actualValue === num) {
        totalNeeded++;
        if (cell.isLocked || cell.userValue === num) placedCorrectly++;
      }
    }
    return Math.max(0, totalNeeded - placedCorrectly);
  }

  function renderNumberPad() {
    const pad = document.getElementById('number-pad');
    if (!pad) return;
    const g = AppState.game;
    const maxVal = g && g.mode === 'classic' ? (g.size || 9) : 9;
    pad.style.gridTemplateColumns = `repeat(${maxVal <= 9 ? maxVal : (maxVal === 12 ? 6 : 8)}, 1fr)`;
    pad.innerHTML = '';

    for (let n = 1; n <= maxVal; n++) {
      const rem = getRemainingCount(n);
      const completed = rem <= 0;
      const sym = global.SudokuEngine.valueToSymbol(n, maxVal);
      const btn = document.createElement('button');
      btn.className = `num-btn ${completed ? 'completed' : ''}`;
      btn.innerHTML = `<span class="num-digit">${sym}</span><span class="num-rem">${completed ? '✔' : rem}</span>`;
      btn.addEventListener('click', () => setNumber(n));
      pad.appendChild(btn);
    }
  }

  function renderStatsView() {
    const s = global.SudokuStorage.getStats();
    const grid = document.getElementById('stats-grid');
    if (!grid) return;

    const cards = [
      { icon: '🏆', label: 'Gewonnene Spiele', value: s.wins },
      { icon: '🧩', label: 'Davon Multi-Sudokus', value: s.multiWins || 0 },
      { icon: '⭐', label: 'Gesamtpunktzahl', value: s.totalScore.toLocaleString('de-DE') },
      { icon: '⚡', label: 'Bestzeit (Einfach)', value: s.bestTimes.Einfach ? formatTime(s.bestTimes.Einfach) : '--:--' },
      { icon: '⏱', label: 'Bestzeit (Mittel)', value: s.bestTimes.Mittel ? formatTime(s.bestTimes.Mittel) : '--:--' },
      { icon: '🔥', label: 'Bestzeit (Schwer)', value: s.bestTimes.Schwer ? formatTime(s.bestTimes.Schwer) : '--:--' },
    ];

    grid.innerHTML = cards.map((c) => `
      <div class="stat-card">
        <span class="stat-card-icon">${c.icon}</span>
        <span class="stat-card-label">${c.label}</span>
        <span class="stat-card-value">${c.value}</span>
      </div>
    `).join('');
  }

  /* ========================================================================
     TASTATURSTEUERUNG
     ======================================================================== */
  function handleGameKeydown(e) {
    if (AppState.currentView !== 'game' || !AppState.game) return;
    if (e.target && ['INPUT', 'TEXTAREA', 'SELECT'].includes(e.target.tagName)) return;

    if ((e.ctrlKey || e.metaKey) && e.key.toLowerCase() === 'z') {
      e.preventDefault();
      undoMove();
      return;
    }

    if (e.key.toLowerCase() === 'n') {
      AppState.isNotesMode = !AppState.isNotesMode;
      updateToolButtons();
      return;
    }

    if (e.key >= '1' && e.key <= '9') {
      const val = parseInt(e.key, 10);
      const maxVal = AppState.game.mode === 'classic' ? (AppState.game.size || 9) : 9;
      if (val <= maxVal) setNumber(val);
      return;
    }

    const upper = e.key.toUpperCase();
    if (AppState.game.mode === 'classic' && (AppState.game.size || 9) >= 12 && upper >= 'A' && upper <= 'G') {
      const val = 10 + (upper.charCodeAt(0) - 65);
      if (val <= AppState.game.size) setNumber(val);
      return;
    }

    if (e.key === '0' || e.key === 'Backspace' || e.key === 'Delete') {
      setNumber(0);
      return;
    }

    if (['ArrowUp', 'ArrowDown', 'ArrowLeft', 'ArrowRight'].includes(e.key)) {
      e.preventDefault();
      moveSelection(e.key);
    }
  }

  function moveSelection(dir) {
    const g = AppState.game;
    if (!g) return;
    const keys = Object.keys(g.cells);
    if (!AppState.selectedKey) {
      AppState.selectedKey = keys[0];
      renderBoard();
      return;
    }
    let [r, c] = AppState.selectedKey.split(',').map(Number);
    const dr = dir === 'ArrowUp' ? -1 : dir === 'ArrowDown' ? 1 : 0;
    const dc = dir === 'ArrowLeft' ? -1 : dir === 'ArrowRight' ? 1 : 0;

    for (let step = 1; step <= Math.max(g.rows, g.cols); step++) {
      const nr = r + dr * step;
      const nc = c + dc * step;
      if (nr < 0 || nr >= g.rows || nc < 0 || nc >= g.cols) break;
      const nk = `${nr},${nc}`;
      if (g.cells[nk]) {
        AppState.selectedKey = nk;
        renderBoard();
        return;
      }
    }
  }

  /* ========================================================================
     EVENT BINDINGS & BOOTSTRAP
     ======================================================================== */
  function bindEvents() {
    // Theme
    applyTheme(global.SudokuStorage.getTheme());
    document.getElementById('btn-theme').addEventListener('click', () => {
      const next = document.documentElement.getAttribute('data-theme') === 'dark' ? 'light' : 'dark';
      applyTheme(next);
    });

    // Header & Mobile Navigation
    document.getElementById('btn-back').addEventListener('click', goBack);
    document.getElementById('brand-home').addEventListener('click', () => navigateTo('home'));
    document.getElementById('btn-help').addEventListener('click', () => navigateTo('help'));
    document.getElementById('btn-about').addEventListener('click', () => navigateTo('about'));
    document.getElementById('btn-settings').addEventListener('click', () => navigateTo('settings'));
    document.getElementById('btn-open-settings-home').addEventListener('click', () => navigateTo('settings'));

    // Settings View Events
    document.querySelectorAll('#settings-size-chips .chip').forEach((chip) => {
      chip.addEventListener('click', () => {
        const size = parseInt(chip.getAttribute('data-grid-size'), 10) || 9;
        const cur = global.SudokuStorage.getSettings();
        let variant = cur.variant;
        if (variant === 'hyper' && size !== 9) variant = 'classic';
        if (variant === 'diagonal' && size >= 12) variant = 'classic';
        global.SudokuStorage.saveSettings({ gridSize: size, variant });
        renderSettingsView();
        updateHomeHints();
      });
    });

    document.querySelectorAll('#settings-variant-chips .chip').forEach((chip) => {
      chip.addEventListener('click', () => {
        if (chip.disabled) return;
        const variant = chip.getAttribute('data-variant') || 'classic';
        global.SudokuStorage.saveSettings({ variant });
        renderSettingsView();
        updateHomeHints();
      });
    });

    document.querySelectorAll('#settings-errors-chips .chip').forEach((chip) => {
      chip.addEventListener('click', () => {
        const maxErrors = parseInt(chip.getAttribute('data-max-errors'), 10);
        global.SudokuStorage.saveSettings({ maxErrors: isNaN(maxErrors) ? 3 : maxErrors });
        renderSettingsView();
      });
    });

    document.getElementById('setting-highlight-errors').addEventListener('change', (e) => {
      global.SudokuStorage.saveSettings({ highlightErrors: e.target.checked });
    });
    document.getElementById('setting-show-timer').addEventListener('change', (e) => {
      global.SudokuStorage.saveSettings({ showTimer: e.target.checked });
    });

    document.getElementById('btn-settings-start-game').addEventListener('click', () => {
      startNewClassicGame(AppState.homeDifficulty);
    });
    document.getElementById('btn-settings-back-home').addEventListener('click', () => navigateTo('home'));

    document.querySelectorAll('.nav-pill, .mob-nav-btn').forEach((btn) => {
      btn.addEventListener('click', () => navigateTo(btn.getAttribute('data-view')));
    });

    document.querySelectorAll('.feature-card[data-goto]').forEach((card) => {
      card.addEventListener('click', () => navigateTo(card.getAttribute('data-goto')));
    });

    // Home difficulty chips
    document.querySelectorAll('#home-difficulty-chips .chip').forEach((chip) => {
      chip.addEventListener('click', () => {
        AppState.homeDifficulty = chip.getAttribute('data-difficulty');
        document.querySelectorAll('#home-difficulty-chips .chip').forEach((c) => c.classList.toggle('active', c === chip));
      });
    });

    document.getElementById('btn-new-classic').addEventListener('click', () => startNewClassicGame());
    document.getElementById('btn-continue-classic').addEventListener('click', () => {
      const saved = global.SudokuStorage.loadActiveGame('classic');
      if (saved && saved.game) loadGameIntoState(saved.game, saved);
      else startNewClassicGame();
    });

    // Multi-Sudoku Setup
    const overlapSlider = document.getElementById('overlap-slider');
    overlapSlider.addEventListener('input', () => {
      AppState.multiOverlaps = parseInt(overlapSlider.value, 10) || 4;
      updateMultiSetupUI();
    });

    document.querySelectorAll('#multi-special-chips .chip').forEach((chip) => {
      chip.addEventListener('click', () => {
        AppState.multiOverlaps = parseInt(chip.getAttribute('data-special-ov'), 10) || 9;
        updateMultiSetupUI();
      });
    });

    document.querySelectorAll('#multi-difficulty-chips .chip').forEach((chip) => {
      chip.addEventListener('click', () => {
        AppState.multiDifficulty = chip.getAttribute('data-difficulty');
        document.querySelectorAll('#multi-difficulty-chips .chip').forEach((c) => c.classList.toggle('active', c === chip));
      });
    });

    document.getElementById('btn-start-multi').addEventListener('click', () => startNewMultiGame());
    document.getElementById('btn-continue-multi').addEventListener('click', () => {
      const saved = global.SudokuStorage.loadActiveGame('multi');
      if (saved && saved.game) loadGameIntoState(saved.game, saved);
    });
    document.getElementById('btn-print-multi-direct').addEventListener('click', () => {
      document.getElementById('print-source').value = 'new-multi';
      document.getElementById('print-overlap-slider').value = String(AppState.multiOverlaps);
      document.getElementById('print-difficulty').value = AppState.multiDifficulty;
      navigateTo('print');
    });

    // Game Toolbar
    document.getElementById('btn-undo').addEventListener('click', undoMove);
    document.getElementById('btn-auto-notes').addEventListener('click', fillAllPossibleNotes);
    document.getElementById('btn-erase').addEventListener('click', () => setNumber(0));
    document.getElementById('btn-notes-mode').addEventListener('click', () => {
      AppState.isNotesMode = !AppState.isNotesMode;
      updateToolButtons();
    });
    document.getElementById('btn-hint').addEventListener('click', giveHint);
    document.getElementById('btn-hint-apply').addEventListener('click', applyActiveHint);
    document.getElementById('btn-hint-close').addEventListener('click', () => {
      hideHintBanner();
      renderBoard();
    });

    document.getElementById('btn-zoom-in').addEventListener('click', () => {
      AppState.boardZoom = Math.min(1.6, +(AppState.boardZoom + 0.15).toFixed(2));
      renderBoard();
    });
    document.getElementById('btn-zoom-out').addEventListener('click', () => {
      AppState.boardZoom = Math.max(0.65, +(AppState.boardZoom - 0.15).toFixed(2));
      renderBoard();
    });

    document.getElementById('btn-game-print').addEventListener('click', () => {
      document.getElementById('print-source').value = 'current';
      navigateTo('print');
    });

    document.getElementById('btn-game-new').addEventListener('click', () => {
      if (!AppState.game) return;
      if (AppState.game.mode === 'multi') {
        startNewMultiGame(AppState.game.overlaps, AppState.game.difficulty);
      } else {
        startNewClassicGame(AppState.game.difficulty);
      }
    });

    // Modal
    document.getElementById('modal-btn-home').addEventListener('click', () => {
      document.getElementById('game-modal').classList.add('hidden');
      navigateTo('home');
    });
    document.getElementById('modal-btn-new').addEventListener('click', () => {
      document.getElementById('game-modal').classList.add('hidden');
      if (AppState.game && AppState.game.mode === 'multi') {
        startNewMultiGame(AppState.game.overlaps, AppState.game.difficulty);
      } else {
        startNewClassicGame(AppState.homeDifficulty);
      }
    });

    // Print Studio Events
    const regenIds = ['print-source', 'print-overlap-slider', 'print-count', 'print-difficulty'];
    regenIds.forEach((id) => {
      document.getElementById(id).addEventListener('change', () => global.PrintStudio.updatePreview(AppState.game, true));
    });
    document.getElementById('print-overlap-slider').addEventListener('input', () => global.PrintStudio.updatePreview(AppState.game, false));

    const layoutIds = ['print-paper', 'print-per-page', 'print-title', 'print-include-qr', 'print-include-cover', 'print-include-solutions', 'print-only-givens'];
    layoutIds.forEach((id) => {
      document.getElementById(id).addEventListener('change', () => global.PrintStudio.updatePreview(AppState.game, false));
    });
    document.getElementById('btn-generate-print-preview').addEventListener('click', () => {
      global.PrintStudio.updatePreview(AppState.game, true);
    });
    document.getElementById('btn-save-booklet').addEventListener('click', async () => {
      const saved = await global.PrintStudio.saveCurrentBooklet();
      if (saved) {
        const btn = document.getElementById('btn-save-booklet');
        const old = btn.textContent;
        btn.textContent = `✔ ${saved.printNo} gesichert!`;
        setTimeout(() => { btn.textContent = old; }, 1600);
      }
    });
    document.getElementById('btn-sync-booklets').addEventListener('click', () => {
      global.PrintStudio.syncBooklets();
    });
    document.getElementById('booklet-import-input').addEventListener('change', (e) => {
      if (e.target.files && e.target.files[0]) {
        global.PrintStudio.importBookletFile(e.target.files[0]);
      }
      e.target.value = '';
    });
    document.getElementById('booklet-search-input').addEventListener('input', () => {
      global.PrintStudio.renderSavedBooklets();
    });
    document.getElementById('btn-execute-print').addEventListener('click', () => {
      global.PrintStudio.executePrint(AppState.game);
    });
    document.getElementById('btn-print-solutions-only').addEventListener('click', () => {
      global.PrintStudio.executePrint(AppState.game, { solutionsOnly: true });
    });
    document.getElementById('btn-toggle-solutions').addEventListener('click', () => {
      const cb = document.getElementById('print-include-solutions');
      cb.checked = !cb.checked;
      global.PrintStudio.updatePreview(AppState.game, false);
    });

    // Stats reset
    document.getElementById('btn-reset-stats').addEventListener('click', () => {
      if (confirm('Möchtest du alle gespeicherten Statistiken wirklich zurücksetzen?')) {
        global.SudokuStorage.resetStats();
        renderStatsView();
      }
    });

    // Keyboard & Resize
    document.addEventListener('keydown', handleGameKeydown);
    window.addEventListener('resize', () => {
      if (AppState.currentView === 'game' && AppState.game) renderBoard();
    });

    // Lehrgang Direktstart-Übungen
    document.querySelectorAll('[data-practice-overlaps]').forEach((btn) => {
      btn.addEventListener('click', () => {
        const ov = parseInt(btn.getAttribute('data-practice-overlaps'), 10) || 1;
        const diff = btn.getAttribute('data-practice-diff') || 'Einfach';
        AppState.multiOverlaps = ov;
        AppState.multiDifficulty = diff;
        startNewMultiGame(ov, diff);
      });
    });

    // Scanner initialisieren (callback startet gescanntes Rätsel direkt!)
    global.BookletScanner.init((scannedGame) => {
      loadGameIntoState(scannedGame);
    });

    if (global.PrintStudio && global.PrintStudio.initHelperModal) {
      global.PrintStudio.initHelperModal((game) => {
        loadGameIntoState(game);
      });
    }

    if (global.PdfBookletImporter) {
      global.PdfBookletImporter.init((importedGame) => {
        loadGameIntoState(importedGame);
      });
    }
  }

  function checkUrlImport() {
    try {
      const params = new URLSearchParams(window.location.search);
      const importCode = params.get('import');
      if (!importCode) return;
      const decoded = global.SudokuQRCodec.decodePuzzle(importCode);
      if (!decoded) return;
      const game = global.MultiSudokuEngine.buildGameFromGivens(
        decoded.overlaps,
        decoded.givensMap,
        decoded.difficulty
      );
      if (game) {
        loadGameIntoState(game);
      }
    } catch (e) {
      console.warn('URL-Import fehlgeschlagen:', e);
    }
  }

  function initPwa() {
    if ('serviceWorker' in navigator && (window.location.protocol === 'https:' || window.location.hostname === 'localhost' || window.location.hostname === '127.0.0.1')) {
      navigator.serviceWorker.register('./sw.js').catch((err) => {
        console.warn('Service Worker Registrierung fehlgeschlagen:', err);
      });
    }

    let deferredPrompt = null;
    const installBtn = document.getElementById('btn-pwa-install');
    window.addEventListener('beforeinstallprompt', (e) => {
      e.preventDefault();
      deferredPrompt = e;
      if (installBtn) installBtn.classList.remove('hidden');
    });

    if (installBtn) {
      installBtn.addEventListener('click', async () => {
        if (!deferredPrompt) return;
        deferredPrompt.prompt();
        await deferredPrompt.userChoice;
        deferredPrompt = null;
        installBtn.classList.add('hidden');
      });
    }

    window.addEventListener('appinstalled', () => {
      if (installBtn) installBtn.classList.add('hidden');
    });
  }

  document.addEventListener('DOMContentLoaded', () => {
    bindEvents();
    updateHomeHints();
    updateMultiSetupUI();
    checkUrlImport();
    initPwa();
  });
})(window);
