// Keeps a copy of QR Ops on the device so that it opens without a connection.
//
// Online, the app always comes from the network, so nobody gets stuck on an old
// version. After each visit the page asks for a new copy, which replaces the
// previous one only when every file has arrived.
'use strict';

const APP_PREFIX = 'qr-ops-app-';
const LIBRARIES = 'qr-ops-libraries';
const COMPLETE = 'offline-copy-complete';
const NETWORK_TIMEOUT_MS = 5000;

// Files the page may not have requested yet when the copy is made.
const APP_FILES = [
  './',
  'manifest.json',
  'favicon.png',
  'version.json',
  'icons/Icon-192.png',
  'icons/Icon-512.png',
  'icons/Icon-maskable-192.png',
  'icons/Icon-maskable-512.png',
  'assets/shaders/ink_sparkle.frag',
  'assets/shaders/stretch_effect.frag',
];

// Readers of images and PDFs. Text recognition is much bigger, so it is kept
// only after its first use.
const READERS = [
  'https://cdn.jsdelivr.net/npm/zxing-wasm@3.1.3/dist/iife/reader/index.js',
  'https://fastly.jsdelivr.net/npm/zxing-wasm@3.1.3/dist/reader/zxing_reader.wasm',
  'https://cdn.jsdelivr.net/npm/pdfjs-dist@4.10.38/legacy/build/pdf.min.mjs',
  'https://cdn.jsdelivr.net/npm/pdfjs-dist@4.10.38/legacy/build/pdf.worker.min.mjs',
  'https://cdn.jsdelivr.net/npm/jsqr@1.4.0/dist/jsQR.js',
];

// Their addresses carry a version, so a stored file never goes out of date.
const LIBRARY_HOSTS = [
  'www.gstatic.com',
  'fonts.gstatic.com',
  'cdn.jsdelivr.net',
  'fastly.jsdelivr.net',
];

const scope = self.registration.scope;
const isLibrary = url => LIBRARY_HOSTS.includes(new URL(url).hostname);

self.addEventListener('install', () => self.skipWaiting());

self.addEventListener('activate', event => {
  event.waitUntil((async () => {
    // Left behind by the worker that Flutter used to generate.
    for (const name of await caches.keys()) {
      if (name.startsWith('flutter-')) await caches.delete(name);
    }
    await self.clients.claim();
  })());
});

self.addEventListener('message', event => {
  if (event.data?.type !== 'save-offline-copy') return;
  event.waitUntil(saveCopy(event.data.urls ?? []).then(
    () => event.source?.postMessage({ type: 'offline-copy-ready' }),
    error => console.info('QR Ops: cópia offline adiada.', String(error)),
  ));
});

self.addEventListener('fetch', event => {
  const { request } = event;
  if (request.method !== 'GET' || !request.url.startsWith('http')) return;
  if (isLibrary(request.url)) {
    event.respondWith(library(request.url));
  } else if (request.url.startsWith(scope)) {
    event.respondWith(appFile(request));
  }
});

async function library(url) {
  const cache = await caches.open(LIBRARIES);
  const stored = await cache.match(url);
  if (stored) return stored;
  // CORS is requested even for plain scripts: other responses cannot be checked
  // for errors nor reused by code that reads their content.
  const response = await fetch(url, { mode: 'cors', credentials: 'omit' });
  if (response.status === 200) {
    await cache.put(url, response.clone()).catch(() => {});
  }
  return response;
}

// Once the network fails, the rest of the page comes from the same copy instead
// of waiting for each file or mixing two versions.
let offlineUntil = 0;

async function appFile(request) {
  const navigating = request.mode === 'navigate';
  const key = navigating ? scope : request.url;
  if (!navigating && Date.now() < offlineUntil) {
    const stored = await fromCopy(key);
    if (stored) return stored;
  }
  const network = fetch(request).then(response => {
    if (response.status >= 500) throw new Error(`HTTP ${response.status}`);
    return response;
  });
  try {
    const response = await (navigating ? withTimeout(network) : network);
    if (navigating) offlineUntil = 0;
    return response;
  } catch (error) {
    const stored = await fromCopy(key);
    if (!stored) return network;
    offlineUntil = Date.now() + 30000;
    return stored;
  }
}

function withTimeout(promise) {
  return new Promise((resolve, reject) => {
    const timer = setTimeout(
      () => reject(new Error('Sem resposta da rede.')),
      NETWORK_TIMEOUT_MS,
    );
    promise.then(resolve, reject).finally(() => clearTimeout(timer));
  });
}

async function currentCopy() {
  const names = (await caches.keys()).filter(name => name.startsWith(APP_PREFIX));
  for (const name of names.sort().reverse()) {
    const cache = await caches.open(name);
    if (await cache.match(scope + COMPLETE)) return { name, cache };
  }
  return null;
}

async function fromCopy(key) {
  return (await currentCopy())?.cache.match(key);
}

let saving = null;
function saveCopy(pageUrls) {
  saving ??= doSaveCopy(pageUrls).finally(() => { saving = null; });
  return saving;
}

async function doSaveCopy(pageUrls) {
  const urls = new Set(APP_FILES.map(path => new URL(path, scope).href));
  const libraries = new Set(READERS);
  for (const url of pageUrls) {
    if (isLibrary(url)) libraries.add(url);
    else if (url.startsWith(scope)) urls.add(url);
  }

  const files = await Promise.all([...urls].map(async url => {
    const response = await fetch(url, { cache: 'no-cache' });
    // A file that no longer exists must not stop the others.
    if (response.status === 404) return null;
    if (response.status !== 200) throw new Error(`${url}: ${response.status}`);
    return { url, response, body: await response.blob() };
  }));
  const found = files.filter(Boolean);
  if (!found.some(file => file.url === scope)) throw new Error('Página ausente.');

  const previous = await currentCopy();
  if (!previous || await hasChanged(previous.cache, found)) {
    const name = `${APP_PREFIX}${Date.now()}`;
    const cache = await caches.open(name);
    for (const { url, response, body } of found) {
      await cache.put(url, new Response(body, { headers: response.headers }));
    }
    await cache.put(scope + COMPLETE, new Response('ok'));
    for (const old of await caches.keys()) {
      if (old.startsWith(APP_PREFIX) && old !== name) await caches.delete(old);
    }
  }

  await Promise.all([...libraries].map(library));
  await removeOldEngines(libraries);
}

async function hasChanged(cache, files) {
  for (const { url, body } of files) {
    const stored = await cache.match(url);
    if (!stored) return true;
    const [before, after] = await Promise.all([
      stored.arrayBuffer(),
      body.arrayBuffer(),
    ]);
    if (before.byteLength !== after.byteLength) return true;
    const a = new Uint8Array(before);
    const b = new Uint8Array(after);
    if (a.some((byte, index) => byte !== b[index])) return true;
  }
  return false;
}

// Each Flutter release brings its own graphics engine, of several megabytes.
async function removeOldEngines(inUse) {
  const isEngine = url => url.includes('/flutter-canvaskit/');
  if (![...inUse].some(isEngine)) return;
  const cache = await caches.open(LIBRARIES);
  for (const { url } of await cache.keys()) {
    if (isEngine(url) && !inUse.has(url)) await cache.delete(url);
  }
}
