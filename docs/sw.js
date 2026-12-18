const CACHE_NAME = 'atlet-pwa-v8';
const MEDIA_CACHE = 'atlet-media-v2';
const ML_CACHE = 'atlet-ml-runtime-v1';
const USER_VAULT_CACHE = 'atlet-user-vault-v1';

const PRECACHE_ASSETS = [
  './',
  './index.html',
  './manifest.webmanifest',
  './css/app.css',
  './js/constants.js',
  './js/profileStore.js',
  './js/storage.js',
  './js/engines.js',
  './js/foodVision.js',
  './js/visionStorage.js',
  './js/visionSegmentation.js',
  './js/localVisionEngine.js',
  './js/anatomyData.js',
  './js/charts.js',
  './js/activeWorkout.js',
  './js/views.js',
  './js/app.js',
  './icons/apple-touch-icon.png',
  './icons/icon-192.png',
  './icons/icon-512.png',
  './data/exercises.json',
  './data/programs.json',
  './data/foods_ru.json',
  './data/recipes.json',
  './data/articles.json',
  './data/food_taxonomy.json',
  './data/food_prototypes_meta.json',
  './data/food_prototypes_f16.bin',
  './media/programs/cover_fullbody.jpg',
  './media/programs/cover_upper_lower.jpg',
  './media/programs/cover_ppl.jpg',
  './media/programs/cover_classic_split.jpg',
  './media/programs/cover_beginner.jpg',
  './media/programs/cover_strength.jpg',
  './media/programs/cover_hypertrophy.jpg',
  './media/programs/cover_chest.jpg',
  './media/programs/cover_back.jpg',
  './media/programs/cover_shoulders.jpg',
  './media/programs/cover_arms.jpg',
  './media/programs/cover_legs.jpg',
  './media/programs/cover_glutes.jpg',
  './media/programs/cover_dumbbells.jpg',
  './media/programs/cover_bodyweight.jpg',
  './media/programs/cover_return.jpg'
];

self.addEventListener('install', (event) => {
  event.waitUntil(
    caches.open(CACHE_NAME).then((cache) => cache.addAll(PRECACHE_ASSETS))
  );
  self.skipWaiting();
});

self.addEventListener('activate', (event) => {
  event.waitUntil(
    caches.keys().then((keys) =>
      Promise.all(
        keys
          .filter((k) => k !== CACHE_NAME && k !== MEDIA_CACHE && k !== ML_CACHE && k !== USER_VAULT_CACHE)
          .map((k) => caches.delete(k))
      )
    )
  );
  self.clients.claim();
});

self.addEventListener('fetch', (event) => {
  const req = event.request;
  if (req.method !== 'GET') return;

  const url = new URL(req.url);
  if (url.origin === 'https://cdn.jsdelivr.net' && (url.pathname.includes('onnxruntime-web') || url.pathname.includes('tesseract'))) {
    event.respondWith(
      caches.open(ML_CACHE).then((cache) =>
        cache.match(req).then((cached) => {
          if (cached) return cached;
          return fetch(req).then((res) => {
            if (res && res.ok) cache.put(req, res.clone());
            return res;
          });
        })
      )
    );
    return;
  }
  if (url.origin !== self.location.origin) return;

  // Cache-first for media assets (exercise start/end photos & dish photos)
  if (url.pathname.includes('/media/')) {
    event.respondWith(
      caches.open(MEDIA_CACHE).then((cache) =>
        cache.match(req).then((cached) => {
          if (cached) return cached;
          return fetch(req).then((res) => {
            if (res && res.ok) cache.put(req, res.clone());
            return res;
          });
        })
      )
    );
    return;
  }

  // Network-first for HTML/CSS/JS so updates apply immediately online (with offline cache fallback)
  if (
    req.mode === 'navigate' ||
    url.pathname.endsWith('.js') ||
    url.pathname.endsWith('.css') ||
    url.pathname.endsWith('.html')
  ) {
    event.respondWith(
      fetch(req)
        .then((res) => {
          if (res && res.ok) {
            const copy = res.clone();
            caches.open(CACHE_NAME).then((cache) => cache.put(req, copy));
          }
          return res;
        })
        .catch(() => caches.match(req).then((c) => c || caches.match('./index.html')))
    );
    return;
  }

  event.respondWith(
    caches.match(req).then((cached) => {
      if (cached) {
        fetch(req)
          .then((fresh) => {
            if (fresh && fresh.ok) {
              caches.open(CACHE_NAME).then((cache) => cache.put(req, fresh.clone()));
            }
          })
          .catch(() => {});
        return cached;
      }
      return fetch(req)
        .then((res) => {
          if (res && res.ok) {
            const copy = res.clone();
            caches.open(CACHE_NAME).then((cache) => cache.put(req, copy));
          }
          return res;
        })
        .catch(() => caches.match('./index.html'));
    })
  );
});
