// Service worker mínimo — su única función es cumplir el requisito de Chrome
// para que el panel se pueda "Instalar" como app. No cachea nada todavía,
// simplemente deja pasar las peticiones normales a internet.

self.addEventListener('install', (event) => {
  self.skipWaiting();
});

self.addEventListener('activate', (event) => {
  self.clients.claim();
});

self.addEventListener('fetch', (event) => {
  event.respondWith(fetch(event.request));
});
