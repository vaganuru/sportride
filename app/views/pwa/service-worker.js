// ThumpNation service worker: makes the site installable and keeps ride pages,
// route maps and the ride-day list readable without signal (e.g. high passes on the Leh road).
const VERSION = "v4"
const STATIC = `tn-static-${VERSION}`
const PAGES = "tn-pages-v1"
const TILES = "tn-tiles-v1"
const MAX_TILES = 600
const OFFLINE_URL = "/offline"

// Pages that are safe and useful to keep offline. Sign-in, forms and most of admin are never cached.
const CACHEABLE_PAGES = [
  /^\/$/,
  /^\/rides\/?$/,
  /^\/rides\/\d+\/?$/,
  /^\/my-rides\/?$/,
  /^\/responsibilities\/?$/,
  /^\/admin\/rides\/\d+\/check_ins\/?$/
]

self.addEventListener("install", (event) => {
  event.waitUntil(
    caches.open(STATIC)
      .then((cache) => cache.addAll([OFFLINE_URL, "/icon-192.png"]))
      .then(() => self.skipWaiting())
  )
})

self.addEventListener("activate", (event) => {
  event.waitUntil(
    caches.keys()
      .then((keys) => Promise.all(keys
        .filter((key) => key.startsWith("tn-static-") && key !== STATIC)
        .map((key) => caches.delete(key))))
      .then(() => self.clients.claim())
  )
})

// Signing out clears saved pages, so the next person on a shared phone sees nothing private.
self.addEventListener("message", (event) => {
  if (event.data === "forget-pages") event.waitUntil(caches.delete(PAGES))
})

self.addEventListener("fetch", (event) => {
  const request = event.request
  if (request.method !== "GET") return
  const url = new URL(request.url)

  // Map tiles the rider has already looked at: keep a bounded copy (no bulk downloading).
  if (url.hostname.endsWith("tile.openstreetmap.org")) {
    event.respondWith(cacheFirst(request, TILES, MAX_TILES))
    return
  }

  if (url.origin !== self.location.origin) return

  // Videos stream in pieces (Range requests, 206 answers) that can't be stored in a cache:
  // let the browser fetch them directly, or the player gets an error.
  if (request.headers.has("range") || request.destination === "video" || request.destination === "audio" ||
      /\.(mp4|webm|mov|m4v|mp3|ogg)$/i.test(url.pathname)) return

  // Fingerprinted assets and icons never change: cache first.
  if (url.pathname.startsWith("/assets/") || /^\/(icon|apple-touch)/.test(url.pathname)) {
    event.respondWith(cacheFirst(request, STATIC))
    return
  }

  if (request.mode === "navigate") {
    event.respondWith(networkFirstPage(request, url))
  }
})

async function cacheFirst(request, cacheName, maxEntries) {
  const cache = await caches.open(cacheName)
  const cached = await cache.match(request)
  if (cached) return cached
  try {
    const response = await fetch(request)
    if ((response.ok && response.status !== 206) || response.type === "opaque") {
      await cache.put(request, response.clone())
      if (maxEntries) trim(cache, maxEntries)
    }
    return response
  } catch (error) {
    return cached || Response.error()
  }
}

async function networkFirstPage(request, url) {
  const cacheable = CACHEABLE_PAGES.some((pattern) => pattern.test(url.pathname))
  try {
    const response = await fetch(request)
    if (cacheable && response.ok && !response.redirected) {
      const cache = await caches.open(PAGES)
      await cache.put(url.pathname, response.clone())
    }
    return response
  } catch (error) {
    const cache = await caches.open(PAGES)
    return (await cache.match(url.pathname)) ||
           (await caches.match(OFFLINE_URL)) ||
           new Response("Offline", { status: 503, headers: { "Content-Type": "text/plain" } })
  }
}

async function trim(cache, maxEntries) {
  const keys = await cache.keys()
  for (let i = 0; i < keys.length - maxEntries; i++) await cache.delete(keys[i])
}
