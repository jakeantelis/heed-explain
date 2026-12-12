/* Heed: serves optional pack files from this browser's own storage, so a pack you installed works offline.
   It only answers requests under models/ for packs that were installed, and passes everything else straight through.
   It never contacts anyone and stores nothing by itself. */
const CACHE = 'heed-packs-v1';
self.addEventListener('install', e => self.skipWaiting());
self.addEventListener('activate', e => e.waitUntil(self.clients.claim()));
self.addEventListener('fetch', e => {
  const url = new URL(e.request.url);
  if (url.origin !== self.location.origin || e.request.method !== 'GET' && e.request.method !== 'HEAD') return;
  if (!/\/models\/[^/]+\//.test(url.pathname)) return;
  e.respondWith((async () => {
    const cache = await caches.open(CACHE);
    const hit = await cache.match(url.pathname);
    return hit || fetch(e.request);
  })());
});
