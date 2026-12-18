/**
 * Sudoku Pure Web – PWA Service Worker (Offline-Unterstützung)
 * - App-Dateien: Network-First mit Cache-Fallback (Updates erscheinen sofort, offline voll spielbar)
 * - API (/api/): Immer live (kein veralteter DB-Cache; storage.js übernimmt Offline-Fallback)
 */
const CACHE_NAME = 'sudoku-pure-pwa-v1';

const CORE_ASSETS = [
  './',
  './index.html',
  './manifest.json',
  './favicon.png',
  './icons/icon-192.png',
  './icons/icon-512.png',
  './css/styles.css',
  './js/storage.js',
  './js/sudoku-engine.js',
  './js/multi-sudoku-engine.js',
  './js/qr-codec.js',
  './js/print-studio.js',
  './js/scanner.js',
  './js/pdf-importer.js',
  './js/app.js',
];

self.addEventListener('install', (event) => {
  event.waitUntil(
    caches.open(CACHE_NAME).then((cache) => cache.addAll(CORE_ASSETS)).then(() => self.skipWaiting())
  );
});

self.addEventListener('activate', (event) => {
  event.waitUntil(
    caches.keys().then((keys) =>
      Promise.all(keys.filter((k) => k !== CACHE_NAME).map((k) => caches.delete(k)))
    ).then(() => self.clients.claim())
  );
});

self.addEventListener('fetch', (event) => {
  const req = event.request;
  if (req.method !== 'GET') return;

  const url = new URL(req.url);

  // MySQL-Sync API niemals aus dem Service-Worker-Cache bedienen
  if (url.pathname.includes('/api/')) {
    return;
  }

  // Gleiche Origin: Network-First mit Cache-Fallback
  if (url.origin === self.location.origin) {
    event.respondWith(
      fetch(req)
        .then((res) => {
          if (res && res.status === 200) {
            const copy = res.clone();
            caches.open(CACHE_NAME).then((cache) => cache.put(req, copy));
          }
          return res;
        })
        .catch(() => caches.match(req).then((cached) => cached || caches.match('./index.html')))
    );
    return;
  }

  // Externe CDN-Skripte (QR, Confetti etc.): Cache-First mit Network-Fallback
  event.respondWith(
    caches.match(req).then((cached) => {
      if (cached) return cached;
      return fetch(req).then((res) => {
        if (res && res.status === 200) {
          const copy = res.clone();
          caches.open(CACHE_NAME).then((cache) => cache.put(req, copy));
        }
        return res;
      });
    })
  );
});
