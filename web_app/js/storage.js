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
  };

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

  global.SudokuStorage = {
    saveActiveGame,
    loadActiveGame,
    clearActiveGame,
    getStats,
    recordGameResult,
    resetStats,
    getTheme,
    setTheme,
  };
})(window);
