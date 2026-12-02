// Service worker del panel (v2.26): guarda en el móvil lo necesario para que el panel abra
// también sin cobertura. Los datos de la base no pasan por aquí: los guarda el propio panel.
//  - panel.html, manifest e iconos: primero internet; si no hay, la copia guardada.
//  - jsPDF (cdnjs) y tipos de letra (Google Fonts): primero la copia guardada.
//  - Todo lo demás (web pública, Supabase…): pasa directo, como antes.
const CACHE = 'panel-suelos-v1';
const BASICOS = ['panel.html', 'manifest.json', 'icons/icon-192.png', 'icons/icon-512.png', 'icons/favicon-32.png', 'icons/apple-touch-icon.png'];

self.addEventListener('install', (event) => {
  event.waitUntil(caches.open(CACHE).then(c => Promise.all(BASICOS.map(u => c.add(u).catch(() => null)))));
  self.skipWaiting();
});

self.addEventListener('activate', (event) => {
  event.waitUntil(caches.keys().then(ks => Promise.all(ks.filter(k => k.startsWith('panel-suelos-') && k !== CACHE).map(k => caches.delete(k)))));
  self.clients.claim();
});

function esDelPanel(url) {
  if (url.origin !== self.location.origin) return false;
  const p = url.pathname;
  return p.endsWith('/panel.html') || p.endsWith('/panel') || p.endsWith('/manifest.json') || p.includes('/icons/');
}
function esLibreria(url) {
  return url.hostname === 'cdnjs.cloudflare.com' || url.hostname === 'fonts.googleapis.com' || url.hostname === 'fonts.gstatic.com';
}

self.addEventListener('fetch', (event) => {
  const req = event.request;
  if (req.method !== 'GET') return;
  const url = new URL(req.url);
  if (esDelPanel(url)) {
    event.respondWith(
      fetch(req).then(res => {
        if (res && res.ok) { const copia = res.clone(); caches.open(CACHE).then(c => c.put(req, copia)); }
        return res;
      }).catch(() => caches.match(req, { ignoreSearch: true }).then(r => r || caches.match('panel.html')))
    );
    return;
  }
  if (esLibreria(url)) {
    event.respondWith(
      caches.match(req).then(r => r || fetch(req).then(res => {
        if (res && (res.ok || res.type === 'opaque')) { const copia = res.clone(); caches.open(CACHE).then(c => c.put(req, copia)); }
        return res;
      }))
    );
  }
});
