/**
 * Druckstudio & Multi-Sudoku Heft-Generator
 * Unterstützt A4 Hoch/Quer, A5 Heft, US Letter, 1/2/4 Rätsel pro Seite,
 * Deckblatt, QR-Codes zum Einscannen & optionale Lösungsseiten.
 */
(function (global) {
  'use strict';

  let cachedPuzzles = [];
  let currentPrintNo = null;
  let dynamicPageStyleEl = null;

  const PAPER_CONFIG = {
    'a4-portrait':     { css: 'A4 portrait',     margin: '12mm', label: 'A4 Hochformat', landscape: false, maxBoardPx: 540 },
    'a4-landscape':    { css: 'A4 landscape',    margin: '10mm', label: 'A4 Querformat', landscape: true,  maxBoardPx: 460 },
    'a5-portrait':     { css: 'A5 portrait',     margin: '9mm',  label: 'A5 Heftformat', landscape: false, maxBoardPx: 360 },
    'letter-portrait': { css: 'letter portrait', margin: '12mm', label: 'US Letter',     landscape: false, maxBoardPx: 520 },
  };

  function getCellBorderClasses(cell, subgrids, game) {
    const classes = [];
    if (game && game.mode === 'classic' && (game.size || 9) !== 9) {
      const sz = game.size;
      const br = game.boxR || 3;
      const bc = game.boxC || 3;
      if (cell.row === 0 || cell.row % br === 0) classes.push('pb-top');
      if (cell.row === sz - 1 || cell.row % br === br - 1) classes.push('pb-bottom');
      if (cell.col === 0 || cell.col % bc === 0) classes.push('pb-left');
      if (cell.col === sz - 1 || cell.col % bc === bc - 1) classes.push('pb-right');
      return classes.join(' ');
    }
    for (const sgId of cell.subgrids) {
      const sg = subgrids[sgId];
      const lr = cell.row - sg.rowOffset;
      const lc = cell.col - sg.colOffset;
      if (lr === 0 || lr % 3 === 0) classes.push('pb-top');
      if (lr === 8 || lr % 3 === 2) classes.push('pb-bottom');
      if (lc === 0 || lc % 3 === 0) classes.push('pb-left');
      if (lc === 8 || lc % 3 === 2) classes.push('pb-right');
    }
    return Array.from(new Set(classes)).join(' ');
  }

  function renderPrintTable(game, { showSolution = false, onlyGivens = true, maxPx = 420 }) {
    const maxDim = Math.max(game.rows, game.cols);
    const cellPx = Math.max(9, Math.floor(maxPx / maxDim));
    const fontPx = Math.max(7, Math.floor(cellPx * 0.62));

    let html = `<table class="print-table"><tbody>`;
    for (let r = 0; r < game.rows; r++) {
      html += '<tr>';
      for (let c = 0; c < game.cols; c++) {
        const key = `${r},${c}`;
        const cell = game.cells[key];
        if (!cell) {
          html += `<td class="p-void" style="width:${cellPx}px;height:${cellPx}px;"></td>`;
          continue;
        }

        const isOverlap = cell.subgrids.length > 1;
        const borderCls = getCellBorderClasses(cell, game.subgrids, game);
        const gSize = game.mode === 'classic' ? (game.size || 9) : 9;
        let rawVal = 0;
        let bold = false;

        if (showSolution) {
          rawVal = cell.actualValue || 0;
          bold = cell.isLocked;
        } else if (onlyGivens) {
          if (cell.isLocked) {
            rawVal = cell.actualValue;
            bold = true;
          }
        } else {
          if (cell.isLocked) {
            rawVal = cell.actualValue;
            bold = true;
          } else if (cell.userValue) {
            rawVal = cell.userValue;
          }
        }
        const val = rawVal ? global.SudokuEngine.valueToSymbol(rawVal, gSize) : '';

        const style = `width:${cellPx}px;height:${cellPx}px;font-size:${fontPx}px;font-weight:${bold ? 700 : 400};${!bold && val ? 'color:#1d4ed8;' : ''}`;
        html += `<td class="p-cell ${isOverlap ? 'p-overlap' : ''} ${borderCls}" style="${style}">${val}</td>`;
      }
      html += '</tr>';
    }
    html += '</tbody></table>';
    return html;
  }

  function buildPuzzlesForPrint(options, currentGame) {
    const list = [];
    const count = Math.max(1, Math.min(12, parseInt(options.count, 10) || 1));

    if (options.source === 'current' && currentGame) {
      list.push(currentGame);
      return list;
    }

    const diffCycle = ['Einfach', 'Mittel', 'Schwer', 'Experte'];
    for (let i = 0; i < count; i++) {
      const diff = options.difficulty === 'Gemischt'
        ? diffCycle[i % diffCycle.length]
        : options.difficulty;

      if (options.source === 'new-classic') {
        list.push(global.SudokuEngine.generateClassicGame(diff));
      } else {
        list.push(global.MultiSudokuEngine.generateMultiSudoku(options.overlaps, diff));
      }
    }
    return list;
  }

  function buildBookletHtml(puzzles, options, isPreview = false) {
    const paper = PAPER_CONFIG[options.paper] || PAPER_CONFIG['a4-portrait'];
    const perPage = parseInt(options.perPage, 10) || 1;
    const pages = [];
    const todayStr = new Date().toLocaleDateString('de-DE');
    const displayNo = options.printNo || currentPrintNo || global.SudokuStorage.peekNextPrintNumber();

    // 1. Optionales Deckblatt
    if (options.includeCover && !options.solutionsOnly && puzzles.length >= 1) {
      const first = puzzles[0];
      const modeDesc = first.mode === 'multi'
        ? `Multi-Sudoku · ${first.overlaps === 9 ? 'Heft-Variante 3×6' : `${first.overlaps} Verschachtelung${first.overlaps > 1 ? 'en' : ''}`} (${first.subgrids.length} Sudokus)`
        : 'Klassisches 9×9 Sudoku';

      pages.push(`
        <div class="print-page print-cover ${isPreview ? 'preview-sheet' : ''}">
          <div>
            <div style="font-size:36pt;color:#1e3a8a;">⊞</div>
            <div style="display:inline-block;padding:4px 14px;border:1.5px solid #1e3a8a;border-radius:999px;font-weight:700;font-size:12pt;color:#1e3a8a;margin-bottom:8px;">Druck-Nr. ${escapeHtml(displayNo)}</div>
            <h1>${escapeHtml(options.title || 'Sudoku Pure – Rätselheft')}</h1>
            <p class="cover-meta">${modeDesc}</p>
            <p class="cover-meta">${puzzles.length} Rätsel · Schwierigkeit: ${escapeHtml(options.difficulty)} · ${paper.label}</p>
            <p class="cover-meta">Erstellt am ${todayStr}</p>
            <div class="cover-box">
              <strong>Tipp zum Einscannen &amp; Nachdrucken:</strong><br>
              ${options.includeQr
                ? `Jedes leere Rätsel enthält einen QR-Code. Im Druckstudio findest du dieses Heft jederzeit über <strong>Druck-Nr. ${escapeHtml(displayNo)}</strong> wieder.`
                : `Im Druckstudio findest du dieses Heft jederzeit über <strong>Druck-Nr. ${escapeHtml(displayNo)}</strong> zum Nachdrucken wieder.`}
            </div>
          </div>
        </div>
      `);
    }

    // Maximale Brettgröße abhängig von Papierformat, Rätseln/Seite & Preview-Modus
    const baseMaxPx = isPreview ? 390 : paper.maxBoardPx;
    const puzzleMaxPx = perPage === 1
      ? baseMaxPx
      : perPage === 2
        ? Math.floor(baseMaxPx * (paper.landscape ? 0.62 : 0.54))
        : Math.floor(baseMaxPx * 0.44);

    // 2. Rätselseiten
    const totalPuzzlePages = options.solutionsOnly ? 0 : Math.ceil(puzzles.length / perPage);
    for (let p = 0; p < totalPuzzlePages; p++) {
      const slice = puzzles.slice(p * perPage, (p + 1) * perPage);
      let cardsHtml = '';

      slice.forEach((game, idx) => {
        const puzzleNum = p * perPage + idx + 1;
        const label = game.mode === 'multi'
          ? `Rätsel #${puzzleNum} – ${game.title || 'Multi-Sudoku'}`
          : `Rätsel #${puzzleNum} – Klassisch 9×9`;

        let qrHtml = '';
        if (options.includeQr) {
          const payload = global.SudokuQRCodec.encodePuzzle(game, options.onlyGivens);
          const qrUrl = global.SudokuQRCodec.createQrDataUrl(payload);
          if (qrUrl) {
            qrHtml = `
              <div class="print-qr-box">
                <img src="${qrUrl}" alt="QR-Code Rätsel ${puzzleNum}">
                <span>Scan zum Spielen</span>
              </div>
            `;
          }
        }

        const boardHtml = renderPrintTable(game, {
          showSolution: false,
          onlyGivens: options.onlyGivens,
          maxPx: puzzleMaxPx,
        });

        cardsHtml += `
          <div class="print-puzzle-card">
            <div class="print-puzzle-meta">
              <strong>${escapeHtml(label)}</strong>
              <span>Schwierigkeit: ${escapeHtml(game.difficulty)} · Zeit: ______</span>
            </div>
            <div class="print-board-wrap">
              ${boardHtml}
              ${qrHtml}
            </div>
          </div>
        `;
      });

      pages.push(`
        <div class="print-page ${isPreview ? 'preview-sheet' : ''}">
          <div class="print-page-header">
            <strong>${escapeHtml(displayNo)} · ${escapeHtml(options.title || 'Sudoku Pure')}</strong>
            <span>${paper.label} · Seite ${p + 1} / ${totalPuzzlePages}</span>
          </div>
          <div class="print-puzzles-grid per-page-${perPage} ${paper.landscape ? 'landscape' : ''}">
            ${cardsHtml}
          </div>
          <div class="print-page-footer">
            <span>Sudoku Pure Web · Druck-Nr. ${escapeHtml(displayNo)}</span>
            <span>Viel Spaß beim Lösen!</span>
          </div>
        </div>
      `);
    }

    // 3. Optionale Lösungsseiten (kompakt: 2 pro Seite bei Multi, 4 pro Seite bei Klassisch)
    if (options.includeSolutions || options.solutionsOnly) {
      const solPerPage = puzzles[0] && puzzles[0].mode === 'multi' ? 2 : 4;
      const solPages = Math.ceil(puzzles.length / solPerPage);
      const solMaxPx = Math.floor(baseMaxPx * (solPerPage === 4 ? 0.42 : 0.50));

      for (let sp = 0; sp < solPages; sp++) {
        const slice = puzzles.slice(sp * solPerPage, (sp + 1) * solPerPage);
        let cardsHtml = '';

        slice.forEach((game, idx) => {
          const puzzleNum = sp * solPerPage + idx + 1;
          const boardHtml = renderPrintTable(game, {
            showSolution: true,
            onlyGivens: false,
            maxPx: solMaxPx,
          });
          cardsHtml += `
            <div class="print-puzzle-card">
              <div class="print-puzzle-meta">
                <strong>Lösung #${puzzleNum}</strong>
                <span>${escapeHtml(game.difficulty)}</span>
              </div>
              ${boardHtml}
            </div>
          `;
        });

        pages.push(`
          <div class="print-page ${isPreview ? 'preview-sheet' : ''}">
            <div class="print-page-header">
              <strong>Lösungen ${escapeHtml(displayNo)} – ${escapeHtml(options.title || 'Sudoku Pure')}</strong>
              <span>Lösungsseite ${sp + 1} / ${solPages}</span>
            </div>
            <div class="print-puzzles-grid per-page-${solPerPage} ${paper.landscape ? 'landscape' : ''}">
              ${cardsHtml}
            </div>
            <div class="print-page-footer">
              <span>Sudoku Pure Web · Druck-Nr. ${escapeHtml(displayNo)}</span>
              <span>Lösungsteil</span>
            </div>
          </div>
        `);
      }
    }

    return { html: pages.join(''), pageCount: pages.length };
  }

  function applyDynamicPageStyle(paperKey) {
    const paper = PAPER_CONFIG[paperKey] || PAPER_CONFIG['a4-portrait'];
    if (!dynamicPageStyleEl) {
      dynamicPageStyleEl = document.createElement('style');
      dynamicPageStyleEl.id = 'dynamic-print-page-style';
      document.head.appendChild(dynamicPageStyleEl);
    }
    dynamicPageStyleEl.textContent = `@media print { @page { size: ${paper.css}; margin: ${paper.margin}; } }`;
  }

  function escapeHtml(str) {
    return String(str || '')
      .replace(/&/g, '&amp;')
      .replace(/</g, '&lt;')
      .replace(/>/g, '&gt;')
      .replace(/"/g, '&quot;');
  }

  function readOptionsFromUI() {
    return {
      source: document.getElementById('print-source').value,
      overlaps: parseInt(document.getElementById('print-overlap-slider').value, 10) || 4,
      paper: document.getElementById('print-paper').value,
      perPage: document.getElementById('print-per-page').value,
      count: document.getElementById('print-count').value,
      difficulty: document.getElementById('print-difficulty').value,
      title: document.getElementById('print-title').value,
      includeQr: document.getElementById('print-include-qr').checked,
      includeCover: document.getElementById('print-include-cover').checked,
      includeSolutions: document.getElementById('print-include-solutions').checked,
      onlyGivens: document.getElementById('print-only-givens').checked,
    };
  }

  function updatePreview(currentGame, regenerate = true) {
    const options = readOptionsFromUI();
    const multiBlock = document.getElementById('print-multi-slider-block');
    if (multiBlock) {
      multiBlock.classList.toggle('hidden', options.source !== 'new-multi');
    }

    const badge = document.getElementById('print-overlap-badge');
    if (badge) {
      const cfg = global.MultiSudokuEngine.getLayoutConfig(options.overlaps);
      badge.textContent = cfg.overlaps >= 9
        ? `${cfg.title} · ${cfg.sudokuCount} Sudokus`
        : `${cfg.overlaps} Verschachtelung${cfg.overlaps > 1 ? 'en' : ''} · ${cfg.sudokuCount} Sudokus (${cfg.title})`;
    }

    if (regenerate || cachedPuzzles.length === 0) {
      cachedPuzzles = buildPuzzlesForPrint(options, currentGame);
      currentPrintNo = null; // Neue Rätsel erhalten beim Sichern/Drucken eine neue Nummer
    }

    const preview = buildBookletHtml(cachedPuzzles, options, true);
    const previewEl = document.getElementById('print-preview-content');
    const pageBadge = document.getElementById('print-page-count-badge');
    const solToggleBtn = document.getElementById('btn-toggle-solutions');
    if (previewEl) previewEl.innerHTML = preview.html;
    if (pageBadge) pageBadge.textContent = `${preview.pageCount} Seite${preview.pageCount === 1 ? '' : 'n'}`;
    if (solToggleBtn) {
      solToggleBtn.textContent = options.includeSolutions ? '👁 Lösungen: Ein' : '🙈 Lösungen: Aus';
    }
  }

  async function executePrint(currentGame, { solutionsOnly = false } = {}) {
    if (cachedPuzzles.length === 0) {
      cachedPuzzles = buildPuzzlesForPrint(readOptionsFromUI(), currentGame);
    }
    // Vergibt automatisch eine fortlaufende Druck-Nummer (MySQL oder lokal) & sichert das Heft beim Drucken
    if (!currentPrintNo) {
      await saveCurrentBooklet();
    }
    const options = { ...readOptionsFromUI(), solutionsOnly, printNo: currentPrintNo };
    applyDynamicPageStyle(options.paper);
    const printable = buildBookletHtml(cachedPuzzles, options, false);
    const printRoot = document.getElementById('print-root');
    if (printRoot) {
      printRoot.innerHTML = printable.html;
      setTimeout(() => window.print(), 120);
    }
  }

  async function saveCurrentBooklet() {
    if (cachedPuzzles.length === 0) return null;
    const options = readOptionsFromUI();
    const codes = cachedPuzzles.map((g) => global.SudokuQRCodec.encodePuzzle(g, true));
    const draft = {
      id: `bk_${Date.now()}`,
      printNo: currentPrintNo || null,
      savedAt: new Date().toLocaleString('de-DE'),
      title: (options.title || 'Sudoku Pure – Rätselheft').trim(),
      paper: options.paper,
      perPage: options.perPage,
      difficulty: options.difficulty,
      count: cachedPuzzles.length,
      mode: cachedPuzzles[0].mode,
      overlaps: cachedPuzzles[0].overlaps || 0,
      codes,
    };
    const res = await global.SudokuStorage.saveBookletSynced(draft);
    currentPrintNo = res.booklet.printNo;
    updateSyncBadge();
    updatePreview(null, false);
    renderSavedBooklets();
    return res.booklet;
  }

  function updateSyncBadge() {
    const badge = document.getElementById('booklet-sync-badge');
    if (!badge) return;
    if (global.SudokuStorage.isRemoteSyncActive()) {
      badge.textContent = '☁️ Pi-MySQL Sync';
      badge.style.background = 'rgba(22, 163, 74, 0.15)';
      badge.style.color = '#15803d';
    } else {
      badge.textContent = '💾 Lokal';
      badge.style.background = '';
      badge.style.color = '';
    }
  }

  async function syncBooklets() {
    await global.SudokuStorage.syncBookletsFromServer();
    updateSyncBadge();
    updatePreview(null, false);
    renderSavedBooklets();
  }

  function loadBookletByEntry(entry, { autoPrint = false, solutionsOnly = false } = {}) {
    if (!entry || !Array.isArray(entry.codes) || entry.codes.length === 0) return false;
    const restored = [];
    for (const code of entry.codes) {
      const dec = global.SudokuQRCodec.decodePuzzle(code);
      if (!dec) continue;
      const g = global.MultiSudokuEngine.buildGameFromGivens(
        dec.overlaps,
        dec.givensMap,
        dec.difficulty
      );
      if (g) restored.push(g);
    }
    if (restored.length === 0) return false;

    cachedPuzzles = restored;
    currentPrintNo = entry.printNo || global.SudokuStorage.nextPrintNumber();
    if (entry.title) document.getElementById('print-title').value = entry.title;
    if (entry.paper) document.getElementById('print-paper').value = entry.paper;
    if (entry.perPage) document.getElementById('print-per-page').value = String(entry.perPage);
    document.getElementById('print-only-givens').checked = true;

    updatePreview(null, false);
    if (autoPrint) {
      executePrint(null, { solutionsOnly });
    }
    return true;
  }

  function exportBookletJson(entry) {
    const blob = new Blob([JSON.stringify(entry, null, 2)], { type: 'application/json' });
    const url = URL.createObjectURL(blob);
    const a = document.createElement('a');
    a.href = url;
    const safeName = (entry.title || 'sudoku-heft').replace(/[^a-zA-Z0-9_-]+/g, '_');
    a.download = `${safeName}.json`;
    a.click();
    setTimeout(() => URL.revokeObjectURL(url), 1000);
  }

  function importBookletFile(file) {
    if (!file) return;
    const reader = new FileReader();
    reader.onload = (e) => {
      try {
        const parsed = JSON.parse(e.target.result);
        if (!parsed || !Array.isArray(parsed.codes) || parsed.codes.length === 0) {
          alert('Ungültige Heft-Datei.');
          return;
        }
        parsed.id = `bk_${Date.now()}`;
        parsed.savedAt = parsed.savedAt || new Date().toLocaleString('de-DE');
        global.SudokuStorage.saveBooklet(parsed);
        renderSavedBooklets();
        loadBookletByEntry(parsed);
      } catch {
        alert('JSON-Datei konnte nicht gelesen werden.');
      }
    };
    reader.readAsText(file);
  }

  function renderSavedBooklets() {
    const container = document.getElementById('saved-booklets-list');
    if (!container) return;
    const searchEl = document.getElementById('booklet-search-input');
    const query = (searchEl ? searchEl.value : '').trim().toLowerCase();
    const allList = global.SudokuStorage.getSavedBooklets();
    const list = query
      ? allList.filter((b) =>
          (b.printNo || '').toLowerCase().includes(query) ||
          (b.title || '').toLowerCase().includes(query) ||
          (b.difficulty || '').toLowerCase().includes(query)
        )
      : allList;

    if (list.length === 0) {
      container.innerHTML = allList.length === 0
        ? '<small class="muted-hint">Noch keine Hefte gesichert. Beim Drucken oder über „💾 Heft sichern“ erhält jedes Heft automatisch eine Druck-Nummer (#001, #002, …).</small>'
        : '<small class="muted-hint">Kein Heft zu dieser Suche gefunden.</small>';
      return;
    }

    container.innerHTML = '';
    for (const item of list) {
      const row = document.createElement('div');
      row.className = 'saved-booklet-item';
      const typeLabel = item.mode === 'multi'
        ? (item.overlaps === 9 ? '3×6 Heft' : `${item.overlaps}er Multi`)
        : '9×9 Klassisch';
      const noBadge = item.printNo ? `<span class="badge-pill" style="margin-right:6px;">${escapeHtml(item.printNo)}</span>` : '';

      row.innerHTML = `
        <div class="saved-booklet-meta">
          ${noBadge}<strong>${escapeHtml(item.title)}</strong><br>
          <span class="muted-hint">${item.count} Rätsel · ${typeLabel} · ${escapeHtml(item.difficulty)} · ${escapeHtml(item.savedAt)}</span>
        </div>
        <div class="saved-booklet-actions">
          <button class="btn btn-outline btn-sm" data-act="helper" title="Anti-Spoiler-Helfer (einzelne Felder aufdecken)">🔍 Helfer</button>
          <button class="btn btn-outline btn-sm" data-act="load" title="In Vorschau laden">📂 Laden</button>
          <button class="btn btn-primary btn-sm" data-act="print" title="Erneut leer drucken">🖨️ Leer</button>
          <button class="btn btn-outline btn-sm" data-act="sol" title="Nur Lösungen drucken">🔑</button>
          <button class="btn btn-outline btn-sm" data-act="json" title="Als JSON sichern">⬇</button>
          <button class="btn btn-outline btn-sm" data-act="del" title="Löschen">🗑</button>
        </div>
      `;

      row.querySelector('[data-act="helper"]').addEventListener('click', () => openSpoilerFreeHelper(item));
      row.querySelector('[data-act="load"]').addEventListener('click', () => loadBookletByEntry(item));
      row.querySelector('[data-act="print"]').addEventListener('click', () => loadBookletByEntry(item, { autoPrint: true, solutionsOnly: false }));
      row.querySelector('[data-act="sol"]').addEventListener('click', () => loadBookletByEntry(item, { autoPrint: true, solutionsOnly: true }));
      row.querySelector('[data-act="json"]').addEventListener('click', () => exportBookletJson(item));
      row.querySelector('[data-act="del"]').addEventListener('click', async () => {
        await global.SudokuStorage.deleteBookletSynced(item.id);
        renderSavedBooklets();
      });

      container.appendChild(row);
    }
  }

  /* ========================================================================
     ANTI-SPOILER-HELFER FÜR PAPIERHEFTE (einzelne Felder per Druck-Nr. aufdecken)
     ======================================================================== */
  let helperState = {
    entry: null,
    puzzles: [],
    activeIndex: 0,
    revealed: {}, // { puzzleIdx: Set<key> }
  };
  let onPlayFromHelperCallback = null;

  function openSpoilerFreeHelper(entry) {
    if (!entry || !Array.isArray(entry.codes) || entry.codes.length === 0) return;
    const puzzles = [];
    for (const code of entry.codes) {
      const dec = global.SudokuQRCodec.decodePuzzle(code);
      if (!dec) continue;
      const g = global.MultiSudokuEngine.buildGameFromGivens(
        dec.overlaps,
        dec.givensMap,
        dec.difficulty
      );
      if (g) puzzles.push(g);
    }
    if (puzzles.length === 0) return;

    helperState = {
      entry,
      puzzles,
      activeIndex: 0,
      revealed: {},
    };

    document.getElementById('helper-modal-title').textContent =
      `🔍 Anti-Spoiler-Helfer · ${entry.printNo || ''} ${entry.title || ''}`.trim();
    document.getElementById('helper-modal-subtitle').textContent =
      `${puzzles.length} Rätsel · ${entry.difficulty || ''} · Gesichert am ${entry.savedAt || ''}`;

    renderHelperTabs();
    renderHelperBoard();
    document.getElementById('helper-modal').classList.remove('hidden');
  }

  function renderHelperTabs() {
    const tabs = document.getElementById('helper-puzzle-tabs');
    if (!tabs) return;
    tabs.innerHTML = '';
    helperState.puzzles.forEach((_, idx) => {
      const btn = document.createElement('button');
      btn.className = `chip ${idx === helperState.activeIndex ? 'active' : ''}`;
      btn.textContent = `Rätsel #${idx + 1}`;
      btn.addEventListener('click', () => {
        helperState.activeIndex = idx;
        renderHelperTabs();
        renderHelperBoard();
      });
      tabs.appendChild(btn);
    });
  }

  function renderHelperBoard() {
    const wrap = document.getElementById('helper-board-wrap');
    if (!wrap) return;
    const game = helperState.puzzles[helperState.activeIndex];
    if (!game) return;

    if (!helperState.revealed[helperState.activeIndex]) {
      helperState.revealed[helperState.activeIndex] = new Set();
    }
    const revSet = helperState.revealed[helperState.activeIndex];
    const maxDim = Math.max(game.rows, game.cols);
    const cellSize = Math.max(18, Math.min(38, Math.floor(540 / maxDim)));

    const grid = document.createElement('div');
    grid.className = 'sudoku-grid multi-grid';
    grid.style.setProperty('--cell-size', `${cellSize}px`);
    grid.style.gridTemplateColumns = `repeat(${game.cols}, ${cellSize}px)`;
    grid.style.gridTemplateRows = `repeat(${game.rows}, ${cellSize}px)`;

    for (let r = 0; r < game.rows; r++) {
      for (let c = 0; c < game.cols; c++) {
        const key = `${r},${c}`;
        const cell = game.cells[key];
        const el = document.createElement('div');
        if (!cell) {
          el.className = 'cell empty-void';
          grid.appendChild(el);
          continue;
        }

        el.className = 'cell';
        if (cell.subgrids.length > 1) el.classList.add('overlap-cell');
        for (const sgId of cell.subgrids) {
          const sg = game.subgrids[sgId];
          const lr = r - sg.rowOffset;
          const lc = c - sg.colOffset;
          if (lr === 0 || lr % 3 === 0) el.classList.add('b-top');
          if (lr === 8 || lr % 3 === 2) el.classList.add('b-bottom');
          if (lc === 0 || lc % 3 === 0) el.classList.add('b-left');
          if (lc === 8 || lc % 3 === 2) el.classList.add('b-right');
        }

        if (cell.isLocked) {
          el.classList.add('locked');
          el.textContent = String(cell.actualValue);
        } else {
          const isRev = revSet.has(key);
          if (isRev) {
            el.classList.add('helper-revealed');
            el.textContent = String(cell.actualValue);
          } else {
            el.textContent = '';
          }
          el.title = isRev ? 'Klicken zum Verstecken' : 'Klicken um genau diese Ziffer aufzudecken';
          el.addEventListener('click', () => {
            if (revSet.has(key)) revSet.delete(key);
            else revSet.add(key);
            renderHelperBoard();
          });
        }

        grid.appendChild(el);
      }
    }

    wrap.innerHTML = '';
    wrap.appendChild(grid);
  }

  function initHelperModal(onPlayGame) {
    onPlayFromHelperCallback = onPlayGame;
    const closeBtn = document.getElementById('btn-helper-close');
    const hideBtn = document.getElementById('btn-helper-hide-all');
    const playBtn = document.getElementById('btn-helper-play');

    if (closeBtn) {
      closeBtn.addEventListener('click', () => {
        document.getElementById('helper-modal').classList.add('hidden');
      });
    }
    if (hideBtn) {
      hideBtn.addEventListener('click', () => {
        helperState.revealed[helperState.activeIndex] = new Set();
        renderHelperBoard();
      });
    }
    if (playBtn) {
      playBtn.addEventListener('click', () => {
        const g = helperState.puzzles[helperState.activeIndex];
        if (!g) return;
        document.getElementById('helper-modal').classList.add('hidden');
        if (typeof onPlayFromHelperCallback === 'function') {
          onPlayFromHelperCallback(g);
        }
      });
    }
  }

  global.PrintStudio = {
    updatePreview,
    executePrint,
    buildPuzzlesForPrint,
    saveCurrentBooklet,
    renderSavedBooklets,
    importBookletFile,
    openSpoilerFreeHelper,
    initHelperModal,
    syncBooklets,
  };
})(window);
