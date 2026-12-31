// Deckforge service worker: lets the installed app (deck builder and life counter) open offline and pick up new versions as soon as you're online.
// Bump CACHE when this file's caching rules change; app updates don't need it, because app files are fetched network-first.
const CACHE = 'deckforge-v3';
const ART = 'deckforge-art';
const ART_MAX = 250;
const SHELL = ['./', './index.html', './life.html', './podsim.js', './practice.js', './intro3d.js', './manifest.webmanifest', './icons/favicon.svg', './icons/icon-192.png', './icons/icon-512.png', './icons/maskable-512.png', './icons/apple-touch-icon.png'];

self.addEventListener('install', e => {
  e.waitUntil(caches.open(CACHE).then(c => c.addAll(SHELL)).then(() => self.skipWaiting()));
});

self.addEventListener('activate', e => {
  e.waitUntil(caches.keys().then(keys => Promise.all(keys.filter(k => k !== CACHE && k !== ART).map(k => caches.delete(k)))).then(() => self.clients.claim()));
});

const keep = (req, res) => caches.open(CACHE).then(c => c.put(req, res));

// Keep the art cache to a sensible size by dropping the oldest pictures.
const trim = c => c.keys().then(keys => Promise.all(keys.slice(0, Math.max(0, keys.length - ART_MAX)).map(k => c.delete(k))));

self.addEventListener('fetch', e => {
  const req = e.request;
  if (req.method !== 'GET') return;
  const url = new URL(req.url);

  // Deckforge's own files: newest from the network, cached copy when offline.
  if (url.origin === location.origin) {
    const page = url.pathname.endsWith('/life.html') ? './life.html' : './index.html';
    e.respondWith(
      fetch(req).then(res => { if (res.ok) keep(req, res.clone()); return res; })
        .catch(() => caches.match(req, { ignoreSearch: true }).then(hit => hit || caches.match(page)))
    );
    return;
  }

  // Fonts: cached after first use so the app looks right offline.
  if (url.hostname === 'fonts.googleapis.com' || url.hostname === 'fonts.gstatic.com') {
    e.respondWith(caches.match(req).then(hit => hit || fetch(req).then(res => { keep(req, res.clone()); return res; })));
    return;
  }

  // Commander art (Scryfall art crops): kept after first use, so life counter backgrounds and banners show offline.
  if (url.hostname === 'cards.scryfall.io' && url.pathname.startsWith('/art_crop/')) {
    e.respondWith(caches.open(ART).then(c => c.match(req.url).then(hit => hit ||
      fetch(req.url, { mode: 'cors' }).then(res => { if (res.ok) c.put(req.url, res.clone()).then(() => trim(c)); return res; })
        .catch(() => fetch(req)))));
    return;
  }

  // Everything else (Scryfall API, EDHREC, exchange rates) goes straight to the network.
});
