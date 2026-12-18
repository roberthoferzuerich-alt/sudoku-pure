/**
 * Direkter PDF-Heft-Importer (e-Paper PDFs, z. B. Küng / Keesing Multi Sudoku)
 * 100 % lokal im Browser via PDF.js:
 * - Seitenweises Blättern
 * - Automatische Gitter-Rahmenerkennung (Auto-Frame)
 * - Blitzschnelle Vektor-Text-Extraktion (< 10 ms, 100 % exakt bei Text-PDFs)
 * - Automatischer High-Res-OCR-Fallback (Tesseract.js) für Bild-/Pfad-PDFs
 * - Interaktiver Korrektur-Editor + Direktstart + QR-Export für die Flutter-App
 */
(function (global) {
  'use strict';

  const PDFJS_CDN = 'https://cdn.jsdelivr.net/npm/pdfjs-dist@3.11.174/build/pdf.min.js';
  const PDFJS_WORKER = 'https://cdn.jsdelivr.net/npm/pdfjs-dist@3.11.174/build/pdf.worker.min.js';
  const TESSERACT_CDN = 'https://cdn.jsdelivr.net/npm/tesseract.js@5/dist/tesseract.min.js';

  let pdfjsReady = false;
  let pdfDoc = null;
  let currentPageNum = 1;
  let currentPageObj = null;
  let currentViewport = null;
  let renderedCanvas = null; // Hochauflösende PDF-Seite

  let pdfOverlaps = 9; // Standard: Heft-Variante 3x6
  let pdfGivens = {};
  let pdfSelectedKey = null;
  let onGameImportedCallback = null;

  function setStatus(msg, type = 'info') {
    const el = document.getElementById('pdf-status');
    if (!el) return;
    el.textContent = msg;
    el.className = `status-banner ${type}`;
    el.classList.remove('hidden');
  }

  function hideStatus() {
    const el = document.getElementById('pdf-status');
    if (el) el.classList.add('hidden');
  }

  function loadScriptOnce(src, checkFn) {
    if (checkFn()) return Promise.resolve();
    return new Promise((resolve, reject) => {
      const s = document.createElement('script');
      s.src = src;
      s.onload = () => resolve();
      s.onerror = () => reject(new Error(`Bibliothek konnte nicht geladen werden: ${src}`));
      document.head.appendChild(s);
    });
  }

  async function ensurePdfJs() {
    if (pdfjsReady && global.pdfjsLib) return;
    await loadScriptOnce(PDFJS_CDN, () => !!global.pdfjsLib);
    global.pdfjsLib.GlobalWorkerOptions.workerSrc = PDFJS_WORKER;
    pdfjsReady = true;
  }

  function getLayoutConfig() {
    if (pdfOverlaps === 0) {
      const cellSubgrids = {};
      for (let r = 0; r < 9; r++) {
        for (let c = 0; c < 9; c++) cellSubgrids[`${r},${c}`] = [0];
      }
      return {
        overlaps: 0,
        sudokuCount: 1,
        rows: 9,
        cols: 9,
        subgrids: [{ id: 0, rowOffset: 0, colOffset: 0 }],
        cellSubgrids,
        title: 'Einzelnes 9×9 Sudoku',
      };
    }
    return global.MultiSudokuEngine.getLayoutConfig(pdfOverlaps);
  }

  function updateLayoutUI() {
    const cfg = getLayoutConfig();
    const badge = document.getElementById('pdf-overlap-badge');
    if (badge) {
      badge.textContent = pdfOverlaps === 0
        ? 'Einzelnes 9×9 Sudoku'
        : pdfOverlaps >= 9
          ? `${cfg.title} · ${cfg.sudokuCount} Sudokus`
          : `${cfg.overlaps} Verschachtelung${cfg.overlaps > 1 ? 'en' : ''} · ${cfg.sudokuCount} Sudokus (${cfg.title})`;
    }

    const cleaned = {};
    for (const k of Object.keys(cfg.cellSubgrids)) {
      if (pdfGivens[k]) cleaned[k] = pdfGivens[k];
    }
    pdfGivens = cleaned;
    pdfSelectedKey = null;
    renderEditorBoard();
    drawPreviewCanvas();
  }

  function getCropRect(w, h) {
    const left = (parseFloat(document.getElementById('pdf-crop-left').value) || 0) / 100;
    const right = (parseFloat(document.getElementById('pdf-crop-right').value) || 0) / 100;
    const top = (parseFloat(document.getElementById('pdf-crop-top').value) || 0) / 100;
    const bottom = (parseFloat(document.getElementById('pdf-crop-bottom').value) || 0) / 100;

    const x = Math.round(w * left);
    const y = Math.round(h * top);
    const cw = Math.max(40, Math.round(w * Math.max(0.1, 1 - left - right)));
    const ch = Math.max(40, Math.round(h * Math.max(0.1, 1 - top - bottom)));
    return { x, y, cw, ch };
  }

  function drawPreviewCanvas() {
    if (!renderedCanvas) return;
    const canvas = document.getElementById('pdf-canvas');
    if (!canvas) return;

    const maxSide = 680;
    const scale = Math.min(1, maxSide / Math.max(renderedCanvas.width, renderedCanvas.height));
    canvas.width = Math.round(renderedCanvas.width * scale);
    canvas.height = Math.round(renderedCanvas.height * scale);

    const ctx = canvas.getContext('2d');
    ctx.drawImage(renderedCanvas, 0, 0, canvas.width, canvas.height);

    const { x, y, cw, ch } = getCropRect(canvas.width, canvas.height);
    const cfg = getLayoutConfig();
    const cellW = cw / cfg.cols;
    const cellH = ch / cfg.rows;

    ctx.strokeStyle = 'rgba(29, 78, 216, 0.72)';
    ctx.lineWidth = 1;
    for (const key of Object.keys(cfg.cellSubgrids)) {
      const [r, c] = key.split(',').map(Number);
      ctx.strokeRect(x + c * cellW, y + r * cellH, cellW, cellH);
    }

    ctx.strokeStyle = '#16a34a';
    ctx.lineWidth = 2.5;
    ctx.strokeRect(x, y, cw, ch);
  }

  async function openPdfFile(file) {
    if (!file) return;
    setStatus('Öffne PDF-Heft...', 'info');
    try {
      await ensurePdfJs();
      const buffer = await file.arrayBuffer();
      pdfDoc = await global.pdfjsLib.getDocument({ data: buffer }).promise;
      currentPageNum = pdfDoc.numPages >= 3 ? 3 : 1; // Bei Heften startet das erste Rätsel oft ab Seite 3
      document.getElementById('pdf-pager').classList.remove('hidden');
      document.getElementById('pdf-placeholder').classList.add('hidden');
      document.getElementById('pdf-canvas-wrap').classList.remove('hidden');
      document.getElementById('pdf-crop-controls').classList.remove('hidden');
      await renderPdfPage(currentPageNum);
      autoDetectGridBounds();
      setStatus(`PDF geladen (${pdfDoc.numPages} Seiten). Wähle die gewünschte Seite und klicke auf „Rätsel aus PDF-Seite auslesen“.`, 'success');
    } catch (err) {
      setStatus(`PDF konnte nicht geöffnet werden: ${err.message}`, 'error');
    }
  }

  async function renderPdfPage(pageNum) {
    if (!pdfDoc) return;
    currentPageNum = Math.max(1, Math.min(pdfDoc.numPages, pageNum));
    document.getElementById('pdf-page-indicator').textContent = `Seite ${currentPageNum} / ${pdfDoc.numPages}`;
    document.getElementById('btn-pdf-prev').disabled = currentPageNum <= 1;
    document.getElementById('btn-pdf-next').disabled = currentPageNum >= pdfDoc.numPages;

    currentPageObj = await pdfDoc.getPage(currentPageNum);
    currentViewport = currentPageObj.getViewport({ scale: 2.2 });

    const off = document.createElement('canvas');
    off.width = Math.round(currentViewport.width);
    off.height = Math.round(currentViewport.height);
    const ctx = off.getContext('2d', { willReadFrequently: true });
    ctx.fillStyle = '#ffffff';
    ctx.fillRect(0, 0, off.width, off.height);

    await currentPageObj.render({ canvasContext: ctx, viewport: currentViewport }).promise;
    renderedCanvas = off;
    drawPreviewCanvas();
  }

  /**
   * Erkennt automatisch den äußeren Rahmen des Sudoku-/Multi-Sudoku-Gitters auf der PDF-Seite
   * (ignoriert Kopf-/Fußzeilen am oberen/unteren Rand).
   */
  function autoDetectGridBounds() {
    if (!renderedCanvas) return;
    const w = renderedCanvas.width;
    const h = renderedCanvas.height;
    const ctx = renderedCanvas.getContext('2d', { willReadFrequently: true });
    const data = ctx.getImageData(0, 0, w, h).data;

    const minScanY = Math.floor(h * 0.08);
    const maxScanY = Math.floor(h * 0.92);
    const minScanX = Math.floor(w * 0.04);
    const maxScanX = Math.floor(w * 0.96);

    const rowCounts = new Int32Array(h);
    const colCounts = new Int32Array(w);

    for (let y = minScanY; y < maxScanY; y += 2) {
      for (let x = minScanX; x < maxScanX; x += 2) {
        const i = (y * w + x) * 4;
        const gray = 0.299 * data[i] + 0.587 * data[i + 1] + 0.114 * data[i + 2];
        if (gray < 140) {
          rowCounts[y]++;
          colCounts[x]++;
        }
      }
    }

    // Eine echte Gitterlinie hat mindestens ~14% dunkle Pixel entlang der Breite/Höhe
    const rowThresh = Math.max(12, Math.floor((w / 2) * 0.14));
    const colThresh = Math.max(12, Math.floor((h / 2) * 0.12));

    let topY = -1;
    let botY = -1;
    for (let y = minScanY; y < maxScanY; y += 2) {
      if (rowCounts[y] >= rowThresh) {
        if (topY === -1) topY = y;
        botY = y;
      }
    }

    let leftX = -1;
    let rightX = -1;
    for (let x = minScanX; x < maxScanX; x += 2) {
      if (colCounts[x] >= colThresh) {
        if (leftX === -1) leftX = x;
        rightX = x;
      }
    }

    if (topY !== -1 && botY - topY > h * 0.2 && leftX !== -1 && rightX - leftX > w * 0.2) {
      const leftPct = Math.max(0, Math.min(45, Math.round((leftX / w) * 100)));
      const rightPct = Math.max(0, Math.min(45, Math.round(((w - rightX) / w) * 100)));
      const topPct = Math.max(0, Math.min(45, Math.round((topY / h) * 100)));
      const botPct = Math.max(0, Math.min(45, Math.round(((h - botY) / h) * 100)));

      document.getElementById('pdf-crop-left').value = String(leftPct);
      document.getElementById('pdf-crop-right').value = String(rightPct);
      document.getElementById('pdf-crop-top').value = String(topPct);
      document.getElementById('pdf-crop-bottom').value = String(botPct);
      drawPreviewCanvas();
      setStatus('Gitterrahmen automatisch erkannt! Prüfe kurz, ob das blaue Raster genau auf den Linien liegt.', 'info');
    } else {
      setStatus('Kein eindeutiges Gitter gefunden – passe den Rahmen einfach mit den 4 Reglern an.', 'info');
    }
  }

  /**
   * Modus 1: Blitzschnelle Vektor-Text-Extraktion direkt aus den PDF-Koordinaten (< 10 ms)
   */
  async function tryVectorTextExtraction(cfg, crop) {
    if (!currentPageObj || !currentViewport) return null;
    const textContent = await currentPageObj.getTextContent();
    const cellW = crop.cw / cfg.cols;
    const cellH = crop.ch / cfg.rows;
    const extracted = {};

    for (const item of textContent.items) {
      const str = (item.str || '').trim();
      if (!/^[1-9]$/.test(str)) continue;

      const tx = global.pdfjsLib.Util.transform(currentViewport.transform, item.transform);
      // Mittelpunkt des Textzeichens (PDF-Origin liegt unten-links der Baseline)
      const fontH = Math.hypot(tx[2], tx[3]) || cellH * 0.5;
      const charW = (item.width || 0) * currentViewport.scale || fontH * 0.55;
      const px = tx[4] + charW * 0.5;
      const py = tx[5] - fontH * 0.35;

      if (px < crop.x || px > crop.x + crop.cw || py < crop.y || py > crop.y + crop.ch) {
        continue;
      }

      const col = Math.floor((px - crop.x) / cellW);
      const row = Math.floor((py - crop.y) / cellH);
      const key = `${row},${col}`;
      if (cfg.cellSubgrids[key]) {
        extracted[key] = parseInt(str, 10);
      }
    }

    return Object.keys(extracted).length >= 10 ? extracted : null;
  }

  /**
   * Modus 2: Hochauflösender Canvas-OCR-Fallback (für PDFs mit Pfad-Ziffern oder Scan-Bildern)
   */
  async function runPdfCanvasOcr(cfg, crop) {
    setStatus('Lade High-Res OCR-Engine für PDF-Zellen...', 'info');
    await loadScriptOnce(TESSERACT_CDN, () => !!global.Tesseract);

    const worker = await global.Tesseract.createWorker('eng');
    await worker.setParameters({
      tessedit_char_whitelist: '123456789',
      tessedit_pageseg_mode: '10',
    });

    const cellW = crop.cw / cfg.cols;
    const cellH = crop.ch / cfg.rows;
    const cellCanvas = document.createElement('canvas');
    cellCanvas.width = 48;
    cellCanvas.height = 48;
    const cctx = cellCanvas.getContext('2d', { willReadFrequently: true });

    const activeKeys = Object.keys(cfg.cellSubgrids);
    const extracted = {};
    let processed = 0;

    for (const key of activeKeys) {
      const [r, c] = key.split(',').map(Number);
      const padX = cellW * 0.15;
      const padY = cellH * 0.15;
      const sx = crop.x + c * cellW + padX;
      const sy = crop.y + r * cellH + padY;
      const scw = Math.max(4, cellW - padX * 2);
      const sch = Math.max(4, cellH - padY * 2);

      cctx.fillStyle = '#ffffff';
      cctx.fillRect(0, 0, 48, 48);
      cctx.drawImage(renderedCanvas, sx, sy, scw, sch, 4, 4, 40, 40);

      const imgData = cctx.getImageData(0, 0, 48, 48);
      const d = imgData.data;
      let dark = 0;
      for (let i = 0; i < d.length; i += 4) {
        const gray = 0.299 * d[i] + 0.587 * d[i + 1] + 0.114 * d[i + 2];
        const isDark = gray < 165;
        if (isDark) dark++;
        const v = isDark ? 0 : 255;
        d[i] = d[i + 1] = d[i + 2] = v;
        d[i + 3] = 255;
      }
      cctx.putImageData(imgData, 0, 0);

      const ratio = dark / (48 * 48);
      if (ratio > 0.02 && ratio < 0.55) {
        const res = await worker.recognize(cellCanvas);
        const clean = (res.data.text || '').replace(/[^1-9]/g, '');
        if (clean.length > 0) {
          extracted[key] = parseInt(clean[0], 10);
        }
      }

      processed++;
      if (processed % 12 === 0 || processed === activeKeys.length) {
        pdfGivens = { ...extracted };
        renderEditorBoard();
        setStatus(`Lese PDF-Zellen (OCR): ${processed} / ${activeKeys.length} (${Object.keys(extracted).length} Ziffern)...`, 'info');
      }
    }

    await worker.terminate();
    return extracted;
  }

  async function extractPuzzleFromCurrentPage() {
    if (!renderedCanvas) {
      setStatus('Bitte zuerst ein PDF-Heft auswählen.', 'error');
      return;
    }

    const btn = document.getElementById('btn-pdf-extract');
    btn.disabled = true;
    document.getElementById('pdf-flutter-qr-box').classList.add('hidden');

    try {
      const cfg = getLayoutConfig();
      const crop = getCropRect(renderedCanvas.width, renderedCanvas.height);

      setStatus('Prüfe PDF-Vektortext...', 'info');
      const vectorDigits = await tryVectorTextExtraction(cfg, crop);

      if (vectorDigits) {
        pdfGivens = vectorDigits;
        renderEditorBoard();
        setStatus(
          `Blitz-Import erfolgreich (PDF-Text): ${Object.keys(pdfGivens).length} Ziffern exakt ausgelesen! Klicke auf „Prüfen“ oder „Direkt spielen“.`,
          'success'
        );
      } else {
        const ocrDigits = await runPdfCanvasOcr(cfg, crop);
        pdfGivens = ocrDigits;
        renderEditorBoard();
        setStatus(
          `PDF-OCR abgeschlossen: ${Object.keys(pdfGivens).length} Ziffern erkannt. Prüfe kurz das Raster rechts und starte direkt.`,
          'success'
        );
      }
    } catch (err) {
      setStatus(`Fehler beim Auslesen der PDF-Seite: ${err.message}`, 'error');
    } finally {
      btn.disabled = false;
    }
  }

  function renderEditorBoard() {
    const container = document.getElementById('pdf-editor-board');
    if (!container) return;
    const cfg = getLayoutConfig();
    const maxDim = Math.max(cfg.rows, cfg.cols);
    const cellSize = Math.max(16, Math.min(34, Math.floor(340 / maxDim)));

    const grid = document.createElement('div');
    grid.className = 'sudoku-grid multi-grid';
    grid.style.setProperty('--cell-size', `${cellSize}px`);
    grid.style.gridTemplateColumns = `repeat(${cfg.cols}, ${cellSize}px)`;
    grid.style.gridTemplateRows = `repeat(${cfg.rows}, ${cellSize}px)`;

    for (let r = 0; r < cfg.rows; r++) {
      for (let c = 0; c < cfg.cols; c++) {
        const key = `${r},${c}`;
        const sgs = cfg.cellSubgrids[key];
        const el = document.createElement('div');
        if (!sgs) {
          el.className = 'cell empty-void';
          grid.appendChild(el);
          continue;
        }
        el.className = 'cell';
        if (sgs.length > 1) el.classList.add('overlap-cell');
        if (pdfGivens[key]) el.classList.add('locked');
        if (pdfSelectedKey === key) el.classList.add('selected');

        for (const sgId of sgs) {
          const sg = cfg.subgrids[sgId];
          const lr = r - sg.rowOffset;
          const lc = c - sg.colOffset;
          if (lr === 0 || lr % 3 === 0) el.classList.add('b-top');
          if (lr === 8 || lr % 3 === 2) el.classList.add('b-bottom');
          if (lc === 0 || lc % 3 === 0) el.classList.add('b-left');
          if (lc === 8 || lc % 3 === 2) el.classList.add('b-right');
        }

        el.textContent = pdfGivens[key] ? String(pdfGivens[key]) : '';
        el.addEventListener('click', () => {
          pdfSelectedKey = key;
          renderEditorBoard();
        });
        grid.appendChild(el);
      }
    }

    container.innerHTML = '';
    container.appendChild(grid);
  }

  function handleKeydown(e) {
    const scannerView = document.getElementById('view-scanner');
    const pdfTab = document.getElementById('scan-tab-pdf');
    if (!scannerView || !scannerView.classList.contains('active')) return;
    if (!pdfTab || !pdfTab.classList.contains('active')) return;
    if (!pdfSelectedKey) return;

    if (e.key >= '1' && e.key <= '9') {
      pdfGivens[pdfSelectedKey] = parseInt(e.key, 10);
      renderEditorBoard();
    } else if (e.key === '0' || e.key === 'Backspace' || e.key === 'Delete') {
      delete pdfGivens[pdfSelectedKey];
      renderEditorBoard();
    }
  }

  function validatePuzzle() {
    const count = Object.keys(pdfGivens).length;
    if (count < 10) {
      setStatus(`Zu wenige Vorgaben (${count}). Bitte erst PDF-Seite auslesen oder Ziffern ergänzen.`, 'error');
      return false;
    }
    const sol = global.MultiSudokuEngine.solveMultiSudoku(pdfOverlaps, pdfGivens);
    if (!sol) {
      setStatus('Widerspruch erkannt – bitte prüfe doppelte oder verwechselte Ziffern im Raster rechts.', 'error');
      return false;
    }
    setStatus(`Perfekt! Das PDF-Rätsel (${count} Vorgaben) ist gültig und eindeutig lösbar.`, 'success');
    return true;
  }

  function playImportedPuzzle() {
    const game = global.MultiSudokuEngine.buildGameFromGivens(pdfOverlaps, pdfGivens, 'PDF-Import');
    if (!game) {
      setStatus('Rätsel ist noch nicht lösbar – bitte einzelne Ziffern im Editor korrigieren.', 'error');
      return;
    }
    if (typeof onGameImportedCallback === 'function') {
      onGameImportedCallback(game);
    }
  }

  function showFlutterQr() {
    const game = global.MultiSudokuEngine.buildGameFromGivens(pdfOverlaps, pdfGivens, 'PDF-Import');
    if (!game) {
      setStatus('Bitte zuerst ein gültiges, lösbares Rätsel auslesen.', 'error');
      return;
    }
    const payload = global.SudokuQRCodec.encodePuzzle(game, true);
    const qrUrl = global.SudokuQRCodec.createQrDataUrl(payload);
    const box = document.getElementById('pdf-flutter-qr-box');
    if (!box) return;
    box.innerHTML = `
      <strong>Für Flutter-App kopieren oder scannen:</strong><br>
      ${qrUrl ? `<img src="${qrUrl}" alt="QR-Code für Flutter-App"><br>` : ''}
      <code style="font-size:11px;word-break:break-all;display:block;margin-top:6px;">${payload}</code>
    `;
    box.classList.remove('hidden');
  }

  function init(onGameImported) {
    onGameImportedCallback = onGameImported;

    document.getElementById('pdf-file-input').addEventListener('change', (e) => {
      if (e.target.files && e.target.files[0]) openPdfFile(e.target.files[0]);
      e.target.value = '';
    });

    document.getElementById('btn-pdf-prev').addEventListener('click', async () => {
      await renderPdfPage(currentPageNum - 1);
      autoDetectGridBounds();
    });
    document.getElementById('btn-pdf-next').addEventListener('click', async () => {
      await renderPdfPage(currentPageNum + 1);
      autoDetectGridBounds();
    });

    const slider = document.getElementById('pdf-overlap-slider');
    slider.addEventListener('input', () => {
      pdfOverlaps = parseInt(slider.value, 10);
      updateLayoutUI();
    });

    ['pdf-crop-left', 'pdf-crop-right', 'pdf-crop-top', 'pdf-crop-bottom'].forEach((id) => {
      document.getElementById(id).addEventListener('input', drawPreviewCanvas);
    });

    document.getElementById('btn-pdf-autoframe').addEventListener('click', autoDetectGridBounds);
    document.getElementById('btn-pdf-extract').addEventListener('click', extractPuzzleFromCurrentPage);
    document.getElementById('btn-pdf-clear').addEventListener('click', () => {
      pdfGivens = {};
      renderEditorBoard();
      hideStatus();
      document.getElementById('pdf-flutter-qr-box').classList.add('hidden');
    });
    document.getElementById('btn-pdf-validate').addEventListener('click', validatePuzzle);
    document.getElementById('btn-pdf-qr').addEventListener('click', showFlutterQr);
    document.getElementById('btn-pdf-play').addEventListener('click', playImportedPuzzle);

    document.addEventListener('keydown', handleKeydown);
    updateLayoutUI();
  }

  global.PdfBookletImporter = { init };
})(window);
