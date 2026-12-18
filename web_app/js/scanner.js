/**
 * Multi-Sudoku Heft-Scanner
 * 1. QR-Code-Scan (Kamera, Bild-Upload, direkter Code) für gedruckte Sudoku-Pure-Hefte
 * 2. Kamera-/Foto-Raster-Scan (OCR via Tesseract.js) + interaktiver Korrektur-Editor für beliebige Papierhefte
 */
(function (global) {
  'use strict';

  let qrStream = null;
  let qrRafId = null;

  let ocrStream = null;
  let ocrSourceImage = null; // HTMLImageElement oder HTMLCanvasElement
  let ocrOverlaps = 0;
  let ocrGivens = {};
  let ocrSelectedKey = null;
  let tesseractLoaded = false;

  let onGameScannedCallback = null;

  function setStatus(elId, message, type = 'info') {
    const el = document.getElementById(elId);
    if (!el) return;
    el.textContent = message;
    el.className = `status-banner ${type}`;
    el.classList.remove('hidden');
  }

  function hideStatus(elId) {
    const el = document.getElementById(elId);
    if (el) el.classList.add('hidden');
  }

  /* ========================================================================
     1. QR-CODE SCANNER
     ======================================================================== */
  function handleDecodedPayload(rawText) {
    const decoded = global.SudokuQRCodec.decodePuzzle(rawText);
    if (!decoded) {
      setStatus('qr-status', 'Ungültiger QR-Code. Bitte einen Sudoku-Pure-QR-Code aus dem Heft scannen.', 'error');
      return false;
    }

    setStatus('qr-status', 'QR-Code erkannt! Berechne Lösung und lade Rätsel...', 'info');
    const game = global.MultiSudokuEngine.buildGameFromGivens(
      decoded.overlaps,
      decoded.givensMap,
      decoded.difficulty
    );

    if (!game) {
      setStatus('qr-status', 'Das dekodierte Rätsel konnte nicht eindeutig gelöst werden.', 'error');
      return false;
    }

    stopQrCamera();
    setStatus('qr-status', 'Rätsel erfolgreich geladen!', 'success');
    if (typeof onGameScannedCallback === 'function') {
      onGameScannedCallback(game);
    }
    return true;
  }

  async function startQrCamera() {
    hideStatus('qr-status');
    const video = document.getElementById('qr-video');
    const placeholder = document.getElementById('qr-placeholder');
    const overlay = document.getElementById('qr-overlay');

    try {
      qrStream = await navigator.mediaDevices.getUserMedia({
        video: { facingMode: 'environment' },
        audio: false,
      });
      video.srcObject = qrStream;
      await video.play();

      video.classList.remove('hidden');
      overlay.classList.remove('hidden');
      placeholder.classList.add('hidden');
      document.getElementById('btn-start-qr-cam').classList.add('hidden');
      document.getElementById('btn-stop-qr-cam').classList.remove('hidden');

      setStatus('qr-status', 'Kamera aktiv – halte den QR-Code aus dem Heft in den grünen Rahmen.', 'info');
      scanQrFrame();
    } catch (err) {
      setStatus('qr-status', `Kamera konnte nicht gestartet werden (${err.message}). Nutze stattdessen den Bild-Upload.`, 'error');
    }
  }

  function scanQrFrame() {
    if (!qrStream) return;
    const video = document.getElementById('qr-video');
    const canvas = document.getElementById('qr-canvas');

    if (video.readyState === video.HAVE_ENOUGH_DATA && typeof global.jsQR === 'function') {
      canvas.width = video.videoWidth;
      canvas.height = video.videoHeight;
      const ctx = canvas.getContext('2d', { willReadFrequently: true });
      ctx.drawImage(video, 0, 0, canvas.width, canvas.height);
      const imgData = ctx.getImageData(0, 0, canvas.width, canvas.height);
      const code = global.jsQR(imgData.data, imgData.width, imgData.height, { inversionAttempts: 'dontInvert' });
      if (code && code.data) {
        if (handleDecodedPayload(code.data)) return;
      }
    }
    qrRafId = requestAnimationFrame(scanQrFrame);
  }

  function stopQrCamera() {
    if (qrRafId) {
      cancelAnimationFrame(qrRafId);
      qrRafId = null;
    }
    if (qrStream) {
      qrStream.getTracks().forEach((t) => t.stop());
      qrStream = null;
    }
    const video = document.getElementById('qr-video');
    const placeholder = document.getElementById('qr-placeholder');
    const overlay = document.getElementById('qr-overlay');
    if (video) {
      video.srcObject = null;
      video.classList.add('hidden');
    }
    if (overlay) overlay.classList.add('hidden');
    if (placeholder) placeholder.classList.remove('hidden');
    const startBtn = document.getElementById('btn-start-qr-cam');
    const stopBtn = document.getElementById('btn-stop-qr-cam');
    if (startBtn) startBtn.classList.remove('hidden');
    if (stopBtn) stopBtn.classList.add('hidden');
  }

  function scanQrFromFile(file) {
    if (!file) return;
    if (typeof global.jsQR !== 'function') {
      setStatus('qr-status', 'QR-Decoder (jsQR) ist nicht geladen. Bitte Internetverbindung prüfen.', 'error');
      return;
    }

    const reader = new FileReader();
    reader.onload = (e) => {
      const img = new Image();
      img.onload = () => {
        const canvas = document.getElementById('qr-canvas');
        const scale = Math.min(1, 1400 / Math.max(img.width, img.height));
        canvas.width = Math.round(img.width * scale);
        canvas.height = Math.round(img.height * scale);
        const ctx = canvas.getContext('2d', { willReadFrequently: true });
        ctx.drawImage(img, 0, 0, canvas.width, canvas.height);
        const imgData = ctx.getImageData(0, 0, canvas.width, canvas.height);
        const code = global.jsQR(imgData.data, imgData.width, imgData.height);
        if (code && code.data) {
          handleDecodedPayload(code.data);
        } else {
          setStatus('qr-status', 'Kein QR-Code im hochgeladenen Bild gefunden. Bitte näher oder schärfer fotografieren.', 'error');
        }
      };
      img.src = e.target.result;
    };
    reader.readAsDataURL(file);
  }

  /* ========================================================================
     2. PAPIER-HEFT FOTO / KAMERA RASTER-SCANNER (OCR)
     ======================================================================== */
  function getOcrLayoutConfig() {
    if (ocrOverlaps === 0) {
      const cellSubgrids = {};
      for (let r = 0; r < 9; r++) {
        for (let c = 0; c < 9; c++) cellSubgrids[`${r},${c}`] = [0];
      }
      return {
        overlaps: 0,
        rows: 9,
        cols: 9,
        subgrids: [{ id: 0, rowOffset: 0, colOffset: 0 }],
        cellSubgrids,
        title: 'Einzelnes 9×9 Sudoku',
      };
    }
    return global.MultiSudokuEngine.getLayoutConfig(ocrOverlaps);
  }

  function updateOcrLayoutUI() {
    const badge = document.getElementById('ocr-overlap-badge');
    const cfg = getOcrLayoutConfig();
    if (badge) {
      badge.textContent = ocrOverlaps === 0
        ? 'Einzelnes 9×9 Sudoku'
        : ocrOverlaps >= 9
          ? `${cfg.title} · ${cfg.sudokuCount} Sudokus`
          : `${cfg.overlaps} Verschachtelung${cfg.overlaps > 1 ? 'en' : ''} · ${cfg.sudokuCount} Sudokus (${cfg.title})`;
    }
    // Ungültige Keys bereinigen
    const nextGivens = {};
    for (const k of Object.keys(cfg.cellSubgrids)) {
      if (ocrGivens[k]) nextGivens[k] = ocrGivens[k];
    }
    ocrGivens = nextGivens;
    ocrSelectedKey = null;
    renderOcrEditorBoard();
    drawOcrOverlayCanvas();
  }

  function renderOcrEditorBoard() {
    const container = document.getElementById('ocr-editor-board');
    if (!container) return;
    const cfg = getOcrLayoutConfig();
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
        if (ocrGivens[key]) el.classList.add('locked');
        if (ocrSelectedKey === key) el.classList.add('selected');

        for (const sgId of sgs) {
          const sg = cfg.subgrids[sgId];
          const lr = r - sg.rowOffset;
          const lc = c - sg.colOffset;
          if (lr === 0 || lr % 3 === 0) el.classList.add('b-top');
          if (lr === 8 || lr % 3 === 2) el.classList.add('b-bottom');
          if (lc === 0 || lc % 3 === 0) el.classList.add('b-left');
          if (lc === 8 || lc % 3 === 2) el.classList.add('b-right');
        }

        el.textContent = ocrGivens[key] ? String(ocrGivens[key]) : '';
        el.addEventListener('click', () => {
          ocrSelectedKey = key;
          renderOcrEditorBoard();
        });
        grid.appendChild(el);
      }
    }

    container.innerHTML = '';
    container.appendChild(grid);
  }

  function handleOcrEditorKey(e) {
    const scannerView = document.getElementById('view-scanner');
    const ocrTab = document.getElementById('scan-tab-ocr');
    if (!scannerView || !scannerView.classList.contains('active')) return;
    if (!ocrTab || !ocrTab.classList.contains('active')) return;
    if (!ocrSelectedKey) return;

    if (e.key >= '1' && e.key <= '9') {
      ocrGivens[ocrSelectedKey] = parseInt(e.key, 10);
      renderOcrEditorBoard();
    } else if (e.key === '0' || e.key === 'Backspace' || e.key === 'Delete') {
      delete ocrGivens[ocrSelectedKey];
      renderOcrEditorBoard();
    }
  }

  async function startOcrCamera() {
    hideStatus('ocr-status');
    const video = document.getElementById('ocr-video');
    const placeholder = document.getElementById('ocr-placeholder');
    const canvasWrap = document.getElementById('ocr-canvas-wrap');

    try {
      ocrStream = await navigator.mediaDevices.getUserMedia({
        video: { facingMode: 'environment', width: { ideal: 1280 }, height: { ideal: 1280 } },
        audio: false,
      });
      video.srcObject = ocrStream;
      await video.play();

      video.classList.remove('hidden');
      placeholder.classList.add('hidden');
      canvasWrap.classList.add('hidden');
      document.getElementById('btn-start-ocr-cam').classList.add('hidden');
      document.getElementById('btn-capture-ocr').classList.remove('hidden');
      document.getElementById('btn-stop-ocr-cam').classList.remove('hidden');
    } catch (err) {
      setStatus('ocr-status', `Kamera nicht verfügbar (${err.message}). Lade stattdessen ein Foto deines Hefts hoch.`, 'error');
    }
  }

  function stopOcrCamera() {
    if (ocrStream) {
      ocrStream.getTracks().forEach((t) => t.stop());
      ocrStream = null;
    }
    const video = document.getElementById('ocr-video');
    if (video) {
      video.srcObject = null;
      video.classList.add('hidden');
    }
    const startBtn = document.getElementById('btn-start-ocr-cam');
    const capBtn = document.getElementById('btn-capture-ocr');
    const stopBtn = document.getElementById('btn-stop-ocr-cam');
    if (startBtn) startBtn.classList.remove('hidden');
    if (capBtn) capBtn.classList.add('hidden');
    if (stopBtn) stopBtn.classList.add('hidden');
  }

  function captureOcrPhoto() {
    const video = document.getElementById('ocr-video');
    if (!video || !video.videoWidth) return;
    const off = document.createElement('canvas');
    off.width = video.videoWidth;
    off.height = video.videoHeight;
    off.getContext('2d').drawImage(video, 0, 0);
    ocrSourceImage = off;
    stopOcrCamera();
    showOcrCanvas();
  }

  function loadOcrFile(file) {
    if (!file) return;
    stopOcrCamera();
    const reader = new FileReader();
    reader.onload = (e) => {
      const img = new Image();
      img.onload = () => {
        ocrSourceImage = img;
        showOcrCanvas();
      };
      img.src = e.target.result;
    };
    reader.readAsDataURL(file);
  }

  function showOcrCanvas() {
    document.getElementById('ocr-placeholder').classList.add('hidden');
    document.getElementById('ocr-canvas-wrap').classList.remove('hidden');
    document.getElementById('ocr-crop-controls').classList.remove('hidden');
    drawOcrOverlayCanvas();
  }

  function getCropRect(w, h) {
    const mx = (parseInt(document.getElementById('crop-margin-x').value, 10) || 4) / 100;
    const my = (parseInt(document.getElementById('crop-margin-y').value, 10) || 4) / 100;
    const x = Math.round(w * mx);
    const y = Math.round(h * my);
    const cw = Math.max(40, Math.round(w * (1 - 2 * mx)));
    const ch = Math.max(40, Math.round(h * (1 - 2 * my)));
    return { x, y, cw, ch };
  }

  function drawOcrOverlayCanvas() {
    if (!ocrSourceImage) return;
    const canvas = document.getElementById('ocr-canvas');
    const maxSide = 640;
    const sw = ocrSourceImage.width;
    const sh = ocrSourceImage.height;
    const scale = Math.min(1, maxSide / Math.max(sw, sh));
    canvas.width = Math.round(sw * scale);
    canvas.height = Math.round(sh * scale);

    const ctx = canvas.getContext('2d');
    ctx.drawImage(ocrSourceImage, 0, 0, canvas.width, canvas.height);

    const { x, y, cw, ch } = getCropRect(canvas.width, canvas.height);
    const cfg = getOcrLayoutConfig();
    const cellW = cw / cfg.cols;
    const cellH = ch / cfg.rows;

    // Halbtransparentes Raster-Overlay zum genauen Ausrichten
    ctx.strokeStyle = 'rgba(29, 78, 216, 0.75)';
    ctx.lineWidth = 1;
    for (const key of Object.keys(cfg.cellSubgrids)) {
      const [r, c] = key.split(',').map(Number);
      ctx.strokeRect(x + c * cellW, y + r * cellH, cellW, cellH);
    }

    ctx.strokeStyle = '#16a34a';
    ctx.lineWidth = 2.5;
    ctx.strokeRect(x, y, cw, ch);
  }

  function loadTesseractScript() {
    if (tesseractLoaded && global.Tesseract) return Promise.resolve();
    return new Promise((resolve, reject) => {
      const script = document.createElement('script');
      script.src = 'https://cdn.jsdelivr.net/npm/tesseract.js@5/dist/tesseract.min.js';
      script.onload = () => {
        tesseractLoaded = true;
        resolve();
      };
      script.onerror = () => reject(new Error('Tesseract.js konnte nicht geladen werden.'));
      document.head.appendChild(script);
    });
  }

  async function runOcrRecognition() {
    if (!ocrSourceImage) {
      setStatus('ocr-status', 'Bitte zuerst ein Foto aufnehmen oder hochladen.', 'error');
      return;
    }

    const btn = document.getElementById('btn-run-ocr');
    btn.disabled = true;
    setStatus('ocr-status', 'Lade OCR-Engine (Tesseract.js)...', 'info');

    try {
      await loadTesseractScript();
      const worker = await global.Tesseract.createWorker('eng');
      await worker.setParameters({
        tessedit_char_whitelist: '123456789',
        tessedit_pageseg_mode: '10', // Einzelnes Zeichen
      });

      const cfg = getOcrLayoutConfig();
      const sw = ocrSourceImage.width;
      const sh = ocrSourceImage.height;
      const { x, y, cw, ch } = getCropRect(sw, sh);
      const cellW = cw / cfg.cols;
      const cellH = ch / cfg.rows;
      const threshold = parseInt(document.getElementById('ocr-threshold').value, 10) || 145;

      const cellCanvas = document.createElement('canvas');
      cellCanvas.width = 48;
      cellCanvas.height = 48;
      const cctx = cellCanvas.getContext('2d', { willReadFrequently: true });

      const activeKeys = Object.keys(cfg.cellSubgrids);
      ocrGivens = {};
      let processed = 0;
      let detectedCount = 0;

      for (const key of activeKeys) {
        const [r, c] = key.split(',').map(Number);
        // Inneren Bereich (ohne Linienränder) ausschneiden
        const padX = cellW * 0.16;
        const padY = cellH * 0.16;
        const sx = x + c * cellW + padX;
        const sy = y + r * cellH + padY;
        const scw = Math.max(4, cellW - padX * 2);
        const sch = Math.max(4, cellH - padY * 2);

        cctx.fillStyle = '#ffffff';
        cctx.fillRect(0, 0, 48, 48);
        cctx.drawImage(ocrSourceImage, sx, sy, scw, sch, 4, 4, 40, 40);

        // Graustufen & Binarisierung + Prüfung ob Zelle überhaupt eine Ziffer enthält
        const imgData = cctx.getImageData(0, 0, 48, 48);
        const d = imgData.data;
        let darkPixels = 0;
        for (let i = 0; i < d.length; i += 4) {
          const gray = 0.299 * d[i] + 0.587 * d[i + 1] + 0.114 * d[i + 2];
          const isDark = gray < threshold;
          if (isDark) darkPixels++;
          const v = isDark ? 0 : 255;
          d[i] = d[i + 1] = d[i + 2] = v;
          d[i + 3] = 255;
        }
        cctx.putImageData(imgData, 0, 0);

        const ratio = darkPixels / (48 * 48);
        if (ratio > 0.025 && ratio < 0.55) {
          const result = await worker.recognize(cellCanvas);
          const clean = (result.data.text || '').replace(/[^1-9]/g, '');
          if (clean.length > 0) {
            ocrGivens[key] = parseInt(clean[0], 10);
            detectedCount++;
          }
        }

        processed++;
        if (processed % 9 === 0 || processed === activeKeys.length) {
          setStatus('ocr-status', `Erkenne Zellen: ${processed} / ${activeKeys.length} (${detectedCount} Ziffern gefunden)...`, 'info');
          renderOcrEditorBoard();
        }
      }

      await worker.terminate();
      renderOcrEditorBoard();
      setStatus(
        'ocr-status',
        `OCR abgeschlossen: ${detectedCount} Ziffern erkannt. Prüfe das Raster rechts und korrigiere ggf. einzelne Felder.`,
        'success'
      );
    } catch (err) {
      setStatus('ocr-status', `OCR-Fehler: ${err.message}. Du kannst Ziffern auch direkt im Editor rechts eingeben.`, 'error');
    } finally {
      btn.disabled = false;
    }
  }

  function validateOcrPuzzle() {
    const count = Object.keys(ocrGivens).length;
    if (count < 10) {
      setStatus('ocr-status', `Zu wenige Ziffern (${count}). Bitte mindestens 10 Vorgaben erkennen oder eintragen.`, 'error');
      return null;
    }
    const sol = global.MultiSudokuEngine.solveMultiSudoku(ocrOverlaps, ocrGivens);
    if (!sol) {
      setStatus('ocr-status', 'Das aktuelle Raster hat einen Widerspruch oder ist nicht lösbar. Bitte doppelte Ziffern prüfen.', 'error');
      return null;
    }
    setStatus('ocr-status', `Perfekt! Das gescannte Rätsel (${count} Vorgaben) ist gültig und lösbar.`, 'success');
    return sol;
  }

  function playOcrPuzzle() {
    const game = global.MultiSudokuEngine.buildGameFromGivens(ocrOverlaps, ocrGivens, 'Gescannt');
    if (!game) {
      setStatus('ocr-status', 'Rätsel ist noch nicht eindeutig lösbar – bitte die erkannten Ziffern im Editor prüfen.', 'error');
      return;
    }
    if (typeof onGameScannedCallback === 'function') {
      onGameScannedCallback(game);
    }
  }

  function stopAllCameras() {
    stopQrCamera();
    stopOcrCamera();
  }

  function init(onGameScanned) {
    onGameScannedCallback = onGameScanned;

    // Tab-Umschaltung
    document.querySelectorAll('[data-scan-tab]').forEach((btn) => {
      btn.addEventListener('click', () => {
        stopAllCameras();
        const target = btn.getAttribute('data-scan-tab');
        document.querySelectorAll('[data-scan-tab]').forEach((b) => b.classList.toggle('active', b === btn));
        document.getElementById('scan-tab-qr').classList.toggle('active', target === 'qr');
        document.getElementById('scan-tab-ocr').classList.toggle('active', target === 'ocr');
        const pdfTab = document.getElementById('scan-tab-pdf');
        if (pdfTab) pdfTab.classList.toggle('active', target === 'pdf');
      });
    });

    // QR Events
    document.getElementById('btn-start-qr-cam').addEventListener('click', startQrCamera);
    document.getElementById('btn-stop-qr-cam').addEventListener('click', stopQrCamera);
    document.getElementById('qr-file-input').addEventListener('change', (e) => {
      if (e.target.files && e.target.files[0]) scanQrFromFile(e.target.files[0]);
      e.target.value = '';
    });
    document.getElementById('btn-load-manual-code').addEventListener('click', () => {
      const val = document.getElementById('qr-manual-code').value;
      handleDecodedPayload(val);
    });

    // OCR Events
    const ocrSlider = document.getElementById('ocr-overlap-slider');
    ocrSlider.addEventListener('input', () => {
      ocrOverlaps = parseInt(ocrSlider.value, 10) || 0;
      updateOcrLayoutUI();
    });

    document.getElementById('btn-start-ocr-cam').addEventListener('click', startOcrCamera);
    document.getElementById('btn-capture-ocr').addEventListener('click', captureOcrPhoto);
    document.getElementById('btn-stop-ocr-cam').addEventListener('click', stopOcrCamera);
    document.getElementById('ocr-file-input').addEventListener('change', (e) => {
      if (e.target.files && e.target.files[0]) loadOcrFile(e.target.files[0]);
      e.target.value = '';
    });

    ['crop-margin-x', 'crop-margin-y', 'ocr-threshold'].forEach((id) => {
      document.getElementById(id).addEventListener('input', drawOcrOverlayCanvas);
    });

    document.getElementById('btn-run-ocr').addEventListener('click', runOcrRecognition);
    document.getElementById('btn-ocr-clear').addEventListener('click', () => {
      ocrGivens = {};
      renderOcrEditorBoard();
      hideStatus('ocr-status');
    });
    document.getElementById('btn-ocr-validate').addEventListener('click', validateOcrPuzzle);
    document.getElementById('btn-ocr-play').addEventListener('click', playOcrPuzzle);

    document.addEventListener('keydown', handleOcrEditorKey);

    updateOcrLayoutUI();
  }

  global.BookletScanner = {
    init,
    stopAllCameras,
  };
})(window);
