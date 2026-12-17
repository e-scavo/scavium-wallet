// Retire old Flutter registrations at the original script URL.
// Never delete origin storage, IndexedDB, localStorage or CacheStorage.
// Do not force navigation or reload an open Wallet.
self.addEventListener('install', event => {
  event.waitUntil(self.skipWaiting());
});
self.addEventListener('activate', event => {
  event.waitUntil(self.registration.unregister());
});
