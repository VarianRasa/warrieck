// Temporary service-worker kill switch.
//
// This project no longer ships a generated Flutter service worker
// (deprecated by the Flutter web build). Browsers that still hold the
// old service worker from a previous deploy keep serving stale cached
// resources, which can surface as a blank page. This script replaces
// that old worker: on activation it deletes all caches, unregisters
// itself, and reloads open clients so they load fresh assets directly
// from the network/hosting.
self.addEventListener('install', () => {
  self.skipWaiting();
});

self.addEventListener('activate', async () => {
  const cacheNames = await caches.keys();
  await Promise.all(cacheNames.map((name) => caches.delete(name)));
  await self.registration.unregister();
  const clients = await self.clients.matchAll({ type: 'window' });
  clients.forEach((client) => client.navigate(client.url));
});
