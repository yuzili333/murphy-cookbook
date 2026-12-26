// Vite injects version and files from the production build.
// Never intercept video, API, upload or admin navigation requests.
const prefix = 'murphy-cookbook-';
const cacheName = prefix + version;
const base = self.registration.scope;
const assets = new Set(files.map((file) => new URL(file, base).href));
self.addEventListener('install', (event) => {
  event.waitUntil(caches.open(cacheName).then((cache) => cache.addAll([base, ...assets])));
});
self.addEventListener('activate', (event) => {
  event.waitUntil(
    (async () => {
      for (const key of await caches.keys()) {
        if (key.startsWith(prefix) && key !== cacheName) await caches.delete(key);
      }
      await self.clients.claim();
    })(),
  );
});
self.addEventListener('fetch', (event) => {
  const req = event.request;
  if (req.method !== 'GET') return;
  const url = new URL(req.url);
  const root = req.mode === 'navigate' && [base, base + 'index.html'].includes(url.origin + url.pathname);
  if (!root && !assets.has(req.url)) return;
  event.respondWith(
    (async () => {
      const cache = await caches.open(cacheName);
      if (root) {
        try {
          return await fetch(req);
        } catch {
          return (await cache.match(base, { ignoreVary: true })) || Response.error();
        }
      }
      return (await cache.match(req, { ignoreVary: true })) || fetch(req);
    })(),
  );
});
