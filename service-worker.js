// Service worker del panel (v2.26): guarda en el móvil lo necesario para que el panel abra
// también sin cobertura. Desde la v2.27 también enseña los avisos de leads nuevos (Web Push). Los datos de la base no pasan por aquí: los guarda el propio panel.
//  - panel.html, manifest e iconos: primero internet; si no hay, la copia guardada.
//  - jsPDF (cdnjs) y tipos de letra (Google Fonts): primero la copia guardada.
//  - Todo lo demás (web pública, Supabase…): pasa directo, como antes.
const CACHE = 'panel-suelos-v2';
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

// ---------- Avisos de leads nuevos (v2.27) ----------
// Los manda la Edge Function «aviso-lead-suelos»; aquí solo se enseñan y se abre el panel al tocarlos.
self.addEventListener('push', (event) => {
  let d = {};
  try { d = event.data ? event.data.json() : {}; } catch (e) { d = { cuerpo: event.data ? event.data.text() : '' }; }
  const titulo = d.titulo || 'Nuevo cliente';
  event.waitUntil(self.registration.showNotification(titulo, {
    body: d.cuerpo || 'Toca para verlo',
    icon: 'icons/icon-192.png',
    badge: 'icons/icon-192.png',
    tag: d.etiqueta || 'lead',
    renotify: true,
    vibrate: [120, 60, 120],
    data: { url: 'panel.html?abrir=leads' }
  }));
});

self.addEventListener('notificationclick', (event) => {
  event.notification.close();
  const destino = (event.notification.data && event.notification.data.url) || 'panel.html?abrir=leads';
  event.waitUntil((async () => {
    const ventanas = await self.clients.matchAll({ type: 'window', includeUncontrolled: true });
    const panel = ventanas.find(c => new URL(c.url).pathname.endsWith('/panel.html'));
    if (panel) {
      await panel.focus();
      panel.postMessage({ tipo: 'abrir-leads' });
      return;
    }
    await self.clients.openWindow(destino);
  })());
});
