/* Odieman Tools app: keeps the app page and the tools you downloaded on this device, so they open without internet. */
var SHELL = 'odm-shell-v1';
var TOOLS = 'odm-tools';
var SHELL_FILES = ['./', './index.html', './manifest.webmanifest', './icon-192.png', './icon-512.png', './icon-maskable-512.png'];

self.addEventListener('install', function (e) {
  e.waitUntil(caches.open(SHELL).then(function (c) { return c.addAll(SHELL_FILES); }).then(function () { return self.skipWaiting(); }));
});

self.addEventListener('activate', function (e) {
  e.waitUntil(caches.keys().then(function (keys) {
    return Promise.all(keys.filter(function (k) { return k.indexOf('odm-shell-') === 0 && k !== SHELL; }).map(function (k) { return caches.delete(k); }));
  }).then(function () { return self.clients.claim(); }));
});

self.addEventListener('fetch', function (e) {
  var req = e.request;
  if (req.method !== 'GET') return;
  var url = new URL(req.url);
  if (url.origin !== self.location.origin) return;
  var base = self.registration.scope;               // .../app/
  if (req.url.indexOf(base) !== 0) return;
  var rest = req.url.slice(base.length);

  // A downloaded tool: only ever served from this device's copy.
  if (rest.indexOf('open/') === 0) {
    e.respondWith(caches.open(TOOLS).then(function (c) { return c.match(req, { ignoreSearch: true }); }).then(function (hit) {
      return hit || Response.redirect(base + '?missing=' + encodeURIComponent(rest.split('?')[0].replace('open/', '')), 302);
    }));
    return;
  }

  // The app page: newest copy when online, saved copy when offline.
  if (req.mode === 'navigate' || rest === '' || rest.indexOf('index.html') === 0) {
    e.respondWith(fetch(req).then(function (r) {
      var copy = r.clone(); caches.open(SHELL).then(function (c) { c.put('./index.html', copy); }); return r;
    }).catch(function () { return caches.match('./index.html'); }));
    return;
  }

  e.respondWith(caches.match(req).then(function (hit) { return hit || fetch(req); }));
});
