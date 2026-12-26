/**
 * LocalStorage Persistence (ersetzt sqflite für den Browser & behebt Statistik-Bugs)
 */
(function (global) {
  'use strict';

  const KEYS = {
    ACTIVE_CLASSIC: 'sudoku_pure_active_classic_v2',
    ACTIVE_MULTI: 'sudoku_pure_active_multi_v2',
    STATS: 'sudoku_pure_stats_v2',
    THEME: 'sudoku_pure_theme_v2',
    SAVED_BOOKLETS: 'sudoku_pure_saved_booklets_v1',
    PRINT_COUNTER: 'sudoku_pure_print_counter_v1',
    SETTINGS: 'sudoku_pure_settings_v1',
  };

  function defaultSettings() {
    return {
      gridSize: 9,          // 4, 6, 9, 12, 16
      variant: 'classic',   // 'classic', 'diagonal', 'hyper'
      maxErrors: 3,         // 3, 5, 0 (= unbegrenzt)
      highlightErrors: true,
      showTimer: true,
    };
  }

  function getSettings() {
    const stored = safeParse(localStorage.getItem(KEYS.SETTINGS), null);
    return { ...defaultSettings(), ...(stored || {}) };
  }

  function saveSettings(partial) {
    const merged = { ...getSettings(), ...(partial || {}) };
    localStorage.setItem(KEYS.SETTINGS, JSON.stringify(merged));
    return merged;
  }

  function defaultStats() {
    return {
      wins: 0,
      losses: 0,
      multiWins: 0,
      totalScore: 0,
      bestTimes: {
        Einfach: 0,
        Mittel: 0,
        Schwer: 0,
        Experte: 0,
      },
      lastDifficulty: 'Mittel',
    };
  }

  function safeParse(str, fallback) {
    if (!str) return fallback;
    try {
      return JSON.parse(str);
    } catch {
      return fallback;
    }
  }

  function saveActiveGame(state) {
    if (!state) return;
    const key = state.mode === 'multi' ? KEYS.ACTIVE_MULTI : KEYS.ACTIVE_CLASSIC;
    try {
      localStorage.setItem(key, JSON.stringify(state));
    } catch (e) {
      console.warn('Konnte Spielstand nicht speichern:', e);
    }
  }

  function loadActiveGame(mode = 'classic') {
    const key = mode === 'multi' ? KEYS.ACTIVE_MULTI : KEYS.ACTIVE_CLASSIC;
    return safeParse(localStorage.getItem(key), null);
  }

  function clearActiveGame(mode = 'classic') {
    const key = mode === 'multi' ? KEYS.ACTIVE_MULTI : KEYS.ACTIVE_CLASSIC;
    localStorage.removeItem(key);
  }

  function getStats() {
    const stored = safeParse(localStorage.getItem(KEYS.STATS), null);
    if (!stored) return defaultStats();
    return {
      ...defaultStats(),
      ...stored,
      bestTimes: {
        ...defaultStats().bestTimes,
        ...(stored.bestTimes || {}),
      },
    };
  }

  function recordGameResult({ mode, difficulty, won, score, secondsElapsed }) {
    const stats = getStats();
    stats.lastDifficulty = difficulty || stats.lastDifficulty;

    if (won) {
      stats.wins += 1;
      if (mode === 'multi') stats.multiWins += 1;
      stats.totalScore += Math.max(0, Math.round(score || 0));

      if (mode === 'classic' && stats.bestTimes[difficulty] !== undefined && secondsElapsed > 0) {
        const prev = stats.bestTimes[difficulty];
        if (prev === 0 || secondsElapsed < prev) {
          stats.bestTimes[difficulty] = secondsElapsed;
        }
      }
    } else {
      stats.losses += 1;
    }

    localStorage.setItem(KEYS.STATS, JSON.stringify(stats));
    return stats;
  }

  function resetStats() {
    const fresh = defaultStats();
    localStorage.setItem(KEYS.STATS, JSON.stringify(fresh));
    return fresh;
  }

  function getTheme() {
    return localStorage.getItem(KEYS.THEME) || 'light';
  }

  function setTheme(theme) {
    localStorage.setItem(KEYS.THEME, theme);
  }

  function getSavedBooklets() {
    return safeParse(localStorage.getItem(KEYS.SAVED_BOOKLETS), []);
  }

  function nextPrintNumber() {
    const current = parseInt(localStorage.getItem(KEYS.PRINT_COUNTER) || '0', 10) || 0;
    const next = current + 1;
    localStorage.setItem(KEYS.PRINT_COUNTER, String(next));
    return `#${String(next).padStart(3, '0')}`;
  }

  let remoteSyncActive = false;
  let remoteNextPrintNo = null;

  function isRemoteSyncActive() {
    return remoteSyncActive;
  }

  function peekNextPrintNumber() {
    if (remoteSyncActive && remoteNextPrintNo) return remoteNextPrintNo;
    const current = parseInt(localStorage.getItem(KEYS.PRINT_COUNTER) || '0', 10) || 0;
    return `#${String(current + 1).padStart(3, '0')}`;
  }

  function saveBooklet(entry) {
    const list = getSavedBooklets();
    const existingIdx = list.findIndex((b) => b.printNo && b.printNo === entry.printNo);
    if (existingIdx >= 0) {
      list[existingIdx] = entry;
    } else {
      list.unshift(entry);
    }
    if (list.length > 50) list.length = 50;
    localStorage.setItem(KEYS.SAVED_BOOKLETS, JSON.stringify(list));
    return list;
  }

  function deleteBooklet(id) {
    const list = getSavedBooklets().filter((b) => b.id !== id);
    localStorage.setItem(KEYS.SAVED_BOOKLETS, JSON.stringify(list));
    return list;
  }

  async function syncBookletsFromServer() {
    try {
      const res = await fetch('api/booklets.php', { cache: 'no-store' });
      if (!res.ok) throw new Error(`HTTP ${res.status}`);
      const data = await res.json();
      if (!data || !data.ok || !Array.isArray(data.booklets)) throw new Error('Ungültige Antwort');
      remoteSyncActive = true;
      remoteNextPrintNo = data.nextPrintNo || null;
      localStorage.setItem(KEYS.SAVED_BOOKLETS, JSON.stringify(data.booklets));
      return { synced: true, booklets: data.booklets, nextPrintNo: remoteNextPrintNo };
    } catch {
      remoteSyncActive = false;
      return { synced: false, booklets: getSavedBooklets(), nextPrintNo: peekNextPrintNumber() };
    }
  }

  async function saveBookletSynced(entry) {
    try {
      const res = await fetch('api/booklets.php', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify(entry),
      });
      if (!res.ok) throw new Error(`HTTP ${res.status}`);
      const data = await res.json();
      if (data && data.ok && data.booklet) {
        remoteSyncActive = true;
        remoteNextPrintNo = data.nextPrintNo || null;
        saveBooklet(data.booklet);
        return { synced: true, booklet: data.booklet };
      }
    } catch {
      remoteSyncActive = false;
    }
    if (!entry.printNo) entry.printNo = nextPrintNumber();
    saveBooklet(entry);
    return { synced: false, booklet: entry };
  }

  async function deleteBookletSynced(id) {
    deleteBooklet(id);
    try {
      await fetch(`api/booklets.php?id=${encodeURIComponent(id)}`, { method: 'DELETE' });
    } catch {
      // Offline-Fallback: lokal bereits gelöscht
    }
    return getSavedBooklets();
  }

  global.SudokuStorage = {
    saveActiveGame,
    loadActiveGame,
    clearActiveGame,
    getStats,
    recordGameResult,
    resetStats,
    getTheme,
    setTheme,
    getSavedBooklets,
    saveBooklet,
    deleteBooklet,
    nextPrintNumber,
    peekNextPrintNumber,
    isRemoteSyncActive,
    syncBookletsFromServer,
    saveBookletSynced,
    deleteBookletSynced,
    getSettings,
    saveSettings,
  };
})(window);
