/* Heed: optional downloads ("packs"). Data only (models and word lists), never programs.
   You choose what to add. The size and license are shown first. Every file is checked against the SHA-256 in packs.json
   before it is kept, and a pack can be removed at any time. Files are kept in this browser's own storage, on this device.
   Nothing about you is sent when a pack downloads; the only request is for the pack file itself. */
(function (root) {
  'use strict';
  const CACHE = 'heed-packs-v1', KEY = 'heed-packs-installed';
  // The list of packs is signed. Only a list signed with the private key kept by the maker is accepted (Ed25519).
  const PUBLIC_KEY = 'r/orrt71I5R0xm9IycyGUOuNKVKtAsnZLZhSJdp7ghc=';
  let manifest = null;

  const hex = buf => Array.from(new Uint8Array(buf)).map(b => b.toString(16).padStart(2, '0')).join('');
  const dirOf = p => new URL('./models/' + p.modelDir + '/', root.location.href).pathname;
  const readInstalled = () => { try { return JSON.parse(root.localStorage.getItem(KEY) || '[]'); } catch (e) { return []; } };
  const writeInstalled = list => { try { root.localStorage.setItem(KEY, JSON.stringify(list)); } catch (e) {} };

  const b64 = t => Uint8Array.from(atob(t.trim()), c => c.charCodeAt(0));
  async function load() {
    if (manifest) return manifest;
    const [r, rs] = await Promise.all([fetch('packs.json', { cache: 'no-cache' }), fetch('packs.json.sig', { cache: 'no-cache' })]);
    if (!r.ok || !rs.ok) throw new Error('Heed could not read the list of packs.');
    const bytes = await r.arrayBuffer(), sig = b64(await rs.text());
    const key = await crypto.subtle.importKey('raw', b64(PUBLIC_KEY), { name: 'Ed25519' }, false, ['verify']);
    if (!(await crypto.subtle.verify({ name: 'Ed25519' }, key, sig, bytes))) throw new Error('The list of packs is not signed by its maker, so Heed ignored it.');
    const m = JSON.parse(new TextDecoder().decode(bytes));
    for (const p of m.packs) if (p.bytes > m.maxPackBytes) throw new Error('A pack is larger than the size limit and was ignored.');
    manifest = m; return m;
  }
  const supported = () => !!(root.caches && navigator.serviceWorker && root.crypto && root.crypto.subtle);
  const installed = () => readInstalled();
  const isInstalled = id => readInstalled().includes(id);

  async function ensureWorker() {
    const reg = await navigator.serviceWorker.register('sw.js'); await navigator.serviceWorker.ready; return reg;
  }

  // Downloads, checks and keeps every file. progress(doneBytes, totalBytes, fileName). Throws on any mismatch and keeps nothing.
  async function install(id, progress) {
    const m = await load(); const p = m.packs.find(x => x.id === id); if (!p) throw new Error('Unknown pack.');
    if (!supported()) throw new Error('This browser cannot keep packs.');
    await ensureWorker();
    const cache = await caches.open(CACHE), base = new URL(m.base, root.location.href), dir = dirOf(p), kept = [];
    let done = 0;
    try {
      for (const f of p.files) {
        const resp = await fetch(new URL(p.modelDir + '/' + f.path, base).href, { cache: 'no-store' });
        if (!resp.ok) throw new Error('Could not download ' + f.path + '.');
        const reader = resp.body.getReader(), chunks = []; let got = 0;
        for (;;) { const { done: d, value } = await reader.read(); if (d) break; chunks.push(value); got += value.length; if (got > f.bytes) { await reader.cancel(); throw new Error(f.path + ' is larger than listed, so nothing was kept.'); } if (progress) progress(done + got, p.bytes, f.path); }
        const blob = new Blob(chunks), sum = hex(await crypto.subtle.digest('SHA-256', await blob.arrayBuffer()));
        if (got !== f.bytes || sum !== f.sha256) throw new Error(f.path + ' did not match its checksum, so nothing was kept.');
        const key = dir + f.path;
        await cache.put(key, new Response(blob, { headers: { 'content-type': /\.json$/.test(f.path) ? 'application/json' : 'application/octet-stream' } }));
        kept.push(key); done += f.bytes;
      }
    } catch (e) { for (const k of kept) await cache.delete(k); throw e; }
    writeInstalled(Array.from(new Set(readInstalled().concat(id))));
    return true;
  }

  async function remove(id) {
    const m = await load(); const p = m.packs.find(x => x.id === id); if (!p) return;
    const cache = await caches.open(CACHE), dir = dirOf(p);
    for (const f of p.files) await cache.delete(dir + f.path);
    writeInstalled(readInstalled().filter(x => x !== id));
  }

  // The speech model folder to use: an installed better model, otherwise the built-in one.
  function speechModel(fallback) {
    if (!manifest) return fallback;
    const p = manifest.packs.find(x => x.kind === 'speech-model' && isInstalled(x.id)); return p ? p.modelDir : fallback;
  }

  root.HeedPacks = { load, install, remove, installed, isInstalled, supported, speechModel };
})(typeof window !== 'undefined' ? window : globalThis);
