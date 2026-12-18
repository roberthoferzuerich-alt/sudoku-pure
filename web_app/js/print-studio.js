/**
 * Druckstudio & Multi-Sudoku Heft-Generator
 * Unterstützt A4 Hoch/Quer, A5 Heft, US Letter, 1/2/4 Rätsel pro Seite,
 * Deckblatt, QR-Codes zum Einscannen & optionale Lösungsseiten.
 */
(function (global) {
  'use strict';

  let cachedPuzzles = [];
  let dynamicPageStyleEl = null;

  const PAPER_CONFIG = {
    'a4-portrait':     { css: 'A4 portrait',     margin: '12mm', label: 'A4 Hochformat', landscape: false, maxBoardPx: 540 },
    'a4-landscape':    { css: 'A4 landscape',    margin: '10mm', label: 'A4 Querformat', landscape: true,  maxBoardPx: 460 },
    'a5-portrait':     { css: 'A5 portrait',     margin: '9mm',  label: 'A5 Heftformat', landscape: false, maxBoardPx: 360 },
    'letter-portrait': { css: 'letter portrait', margin: '12mm', label: 'US Letter',     landscape: false, maxBoardPx: 520 },
  };

  function getCellBorderClasses(cell, subgrids) {
    const classes = [];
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
        const borderCls = getCellBorderClasses(cell, game.subgrids);
        let val = '';
        let bold = false;

        if (showSolution) {
          val = cell.actualValue || '';
          bold = cell.isLocked;
        } else if (onlyGivens) {
          if (cell.isLocked) {
            val = cell.actualValue;
            bold = true;
          }
        } else {
          if (cell.isLocked) {
            val = cell.actualValue;
            bold = true;
          } else if (cell.userValue) {
            val = cell.userValue;
          }
        }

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

    // 1. Optionales Deckblatt
    if (options.includeCover && !options.solutionsOnly && puzzles.length >= 1) {
      const first = puzzles[0];
      const modeDesc = first.mode === 'multi'
        ? `Multi-Sudoku · ${first.overlaps} Verschachtelung${first.overlaps > 1 ? 'en' : ''} (${first.subgrids.length} Sudokus)`
        : 'Klassisches 9×9 Sudoku';

      pages.push(`
        <div class="print-page print-cover ${isPreview ? 'preview-sheet' : ''}">
          <div>
            <div style="font-size:36pt;color:#1e3a8a;">⊞</div>
            <h1>${escapeHtml(options.title || 'Sudoku Pure – Rätselheft')}</h1>
            <p class="cover-meta">${modeDesc}</p>
            <p class="cover-meta">${puzzles.length} Rätsel · Schwierigkeit: ${escapeHtml(options.difficulty)} · ${paper.label}</p>
            <p class="cover-meta">Erstellt am ${todayStr}</p>
            <div class="cover-box">
              <strong>Tipp zum Einscannen:</strong><br>
              ${options.includeQr
                ? 'Jedes leere Rätsel in diesem Heft enthält einen QR-Code. Öffne den <em>Heft-Scanner</em> in Sudoku Pure Web, um jedes Rätsel sofort digital zu spielen oder zu prüfen.'
                : 'Öffne den <em>Foto/Kamera-Scanner</em> in Sudoku Pure Web, um ein leeres Rätsel aus diesem Heft direkt zu digitalisieren.'}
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
            <strong>${escapeHtml(options.title || 'Sudoku Pure')}</strong>
            <span>${paper.label} · Seite ${p + 1} / ${totalPuzzlePages}</span>
          </div>
          <div class="print-puzzles-grid per-page-${perPage} ${paper.landscape ? 'landscape' : ''}">
            ${cardsHtml}
          </div>
          <div class="print-page-footer">
            <span>Sudoku Pure Web</span>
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
              <strong>Lösungen – ${escapeHtml(options.title || 'Sudoku Pure')}</strong>
              <span>Lösungsseite ${sp + 1} / ${solPages}</span>
            </div>
            <div class="print-puzzles-grid per-page-${solPerPage} ${paper.landscape ? 'landscape' : ''}">
              ${cardsHtml}
            </div>
            <div class="print-page-footer">
              <span>Sudoku Pure Web</span>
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
      badge.textContent = cfg.overlaps === 9
        ? 'Heft-Variante 3×6 · 2 Sudokus (15×12)'
        : `${cfg.overlaps} Verschachtelung${cfg.overlaps > 1 ? 'en' : ''} · ${cfg.sudokuCount} Sudokus (${cfg.title})`;
    }

    if (regenerate || cachedPuzzles.length === 0) {
      cachedPuzzles = buildPuzzlesForPrint(options, currentGame);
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

  function executePrint(currentGame, { solutionsOnly = false } = {}) {
    const options = { ...readOptionsFromUI(), solutionsOnly };
    if (cachedPuzzles.length === 0) {
      cachedPuzzles = buildPuzzlesForPrint(options, currentGame);
    }
    applyDynamicPageStyle(options.paper);
    const printable = buildBookletHtml(cachedPuzzles, options, false);
    const printRoot = document.getElementById('print-root');
    if (printRoot) {
      printRoot.innerHTML = printable.html;
      setTimeout(() => window.print(), 120);
    }
  }

  global.PrintStudio = {
    updatePreview,
    executePrint,
    buildPuzzlesForPrint,
  };
})(window);
