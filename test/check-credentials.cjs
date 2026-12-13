const assert = require('node:assert/strict');
const fs = require('node:fs'); const path = require('node:path');
const { describe, LIMITS } = require('../src/credentials.js');
const fx = n => JSON.parse(fs.readFileSync(path.join(__dirname, 'fixtures', n), 'utf8'));

// Real data read from public C2PA test pictures (c2pa-rs fixtures, MIT or Apache-2.0).
const a = describe(fx('c2pa-CA.json'));
assert.equal(a.present, true);
const f = Object.fromEntries(a.facts);
assert.match(f['Made with'], /make_test_images/); assert.match(f['Signed by'], /C2PA/);
assert.match(f['Credited to'], /John Doe/); assert.match(f['Changes listed'], /changed color or brightness/); assert.match(f['Made from'], /one earlier picture/);
assert.equal(a.problems.length, 0, 'untrusted signer is not a problem, it is a note');
assert.match(a.notes.join(' '), /signature is intact/); assert.match(a.notes.join(' '), /no list of trusted signers/);

// A tampered picture is reported with care, not as a verdict.
const t = fx('c2pa-CA.json'); t.validation_status.push({ code: 'assertion.dataHash.mismatch' });
const tb = describe(t); assert.equal(tb.problems.length, 1); assert.match(tb.notes[0], /reason to be more careful, not proof/);

// The AI label is reported as a claim.
const ai = fx('c2pa-CA.json'); const act = ai.manifests[ai.active_manifest].assertions.find(x => /actions/.test(x.label));
act.data.actions.push({ action: 'c2pa.created', digitalSourceType: 'http://cv.iptc.org/newscodes/digitalsourcetype/trainedAlgorithmicMedia' });
const ab = describe(ai); assert.equal(ab.aiLabel, true); assert.match(ab.notes.join(' '), /what the signer chose to state/);

// Nothing there, junk, and hostile text never crash and never read as certain.
for (const bad of [null, {}, { manifests: {}, active_manifest: 'x' }, { active_manifest: 'a', manifests: { a: { claim_generator_info: [null, 5], assertions: [null, { label: 'c2pa.actions', data: { actions: [null, { action: '\u202eevil' }] } }], signature_info: { common_name: 'A\u0000B' } } } }]) {
  const r = describe(bad); assert.equal(typeof r.present, 'boolean');
  assert.ok(!/[\u0000-\u001f\u202a-\u202e]/.test(JSON.stringify(r.facts)));
}
const text = [LIMITS, ...a.notes, ...tb.notes, ...ab.notes].join(' ');
assert.ok(!/\b(is|are) (a )?(real|fake|genuine|authentic|safe|scam)\b/i.test(text), text);
assert.ok(!/\b(definitely|guaranteed|proves?)\b/i.test(text.replace(/not proof|proof of anything/g, '')));
console.log('PASS: content credentials described in plain words, tampering and AI labels reported as claims, junk survived');

// Guard rails that keep the page from ever contacting another site.
const html = fs.readFileSync(path.join(__dirname, '..', 'web', 'index.html'), 'utf8');
const app = fs.readFileSync(path.join(__dirname, '..', 'web', 'app.js'), 'utf8');
assert.match(html, /Content-Security-Policy/); assert.match(html, /connect-src 'self'/); assert.match(html, /default-src 'none'/); assert.doesNotMatch(html, /unsafe-inline/);
assert.ok(!/unsafe-eval(?!')/.test(html) && !/script-src[^;]*unsafe-inline/.test(html), 'no inline or eval scripts');
assert.match(app, /remoteManifestFetch: false/); assert.match(app, /ocspFetch: false/); assert.match(app, /verifyTrust: false/);
assert.ok(!/\b(fetch\s*\(|XMLHttpRequest|WebSocket|sendBeacon|EventSource)/.test(app), 'page code uses no network calls');
assert.equal((app.match(/import\s*\(/g) || []).length, 1, 'one local import only'); assert.match(app, /import\('\.\/vendor\/c2pa\/c2pa\.js'\)/);
console.log('PASS: page security policy blocks outside connections; remote lookups switched off');

// Voice to words stays on the device.
const voice = fs.readFileSync(path.join(__dirname, '..', 'web', 'voice.js'), 'utf8');
assert.match(voice, /allowRemoteModels = false/); assert.match(voice, /useWasmCache = false/);
assert.ok(!/https?:\/\//.test(voice.replace(/\/\* [\s\S]*?\*\//, '').replace(/\/\/ .*$/gm, '')), 'no web addresses in voice.js');
assert.ok(!/\b(fetch\s*\((?!'models\/')|XMLHttpRequest|WebSocket|sendBeacon)/.test(voice), 'voice.js only checks for its own model file');
console.log('PASS: voice to words is set to stay on the device');

// Packs: the only requests are for the list (packs.json) and the pack files named in it; no addresses are written in the code.
const packs = fs.readFileSync(path.join(__dirname, '..', 'web', 'packs.js'), 'utf8').replace(/\/\* [\s\S]*?\*\//, '').replace(/\/\/ .*$/gm, '');
assert.ok(!/https?:\/\//.test(packs), 'no web addresses in packs.js');
assert.equal((packs.match(/\bfetch\s*\(/g) || []).length, 3, 'packs.js makes exactly three kinds of request: the list, its signature, and the pack files');
assert.match(packs, /fetch\('packs\.json\.sig'/); assert.match(packs, /name: 'Ed25519'/);
assert.match(packs, /fetch\('packs\.json'/); assert.match(packs, /sha256/i); assert.ok(!/XMLHttpRequest|WebSocket|sendBeacon/.test(packs));
const sw = fs.readFileSync(path.join(__dirname, '..', 'web', 'sw.js'), 'utf8');
assert.ok(!/XMLHttpRequest|WebSocket|sendBeacon/.test(sw) && /url\.origin !== self\.location\.origin/.test(sw), 'the service worker only answers this page\'s own requests');
console.log('PASS: packs download only what packs.json names and check every file');

// The microphone is only used on a button press and always released.
assert.match(app, /getUserMedia\(\{ audio: true \}\)/); assert.match(app, /stream\.getTracks\(\)\.forEach\(t => t\.stop\(\)\)/); assert.match(app, /never saved or sent|nothing is saved or sent/i);
assert.equal((app.match(/getUserMedia/g) || []).length, 1, 'one place asks for the microphone');
assert.ok(app.indexOf('HeedVoice.available()', app.indexOf('async function toggleMic')) > 0 && app.indexOf('HeedVoice.available()', app.indexOf('async function toggleMic')) < app.indexOf('getUserMedia'), 'the speech tool is checked before the microphone is asked for');
console.log('PASS: microphone only on a button press, always released');

// Reading words in pictures stays on the device.
const ocr = fs.readFileSync(path.join(__dirname, '..', 'web', 'ocr.js'), 'utf8');
assert.ok(!/https?:\/\//.test(ocr.replace(/\/\* [\s\S]*?\*\//, '').replace(/\/\/ .*$/gm, '')), 'no web addresses in ocr.js');
assert.match(ocr, /workerPath: BASE/); assert.match(ocr, /corePath: BASE/); assert.match(ocr, /langPath: BASE/);
assert.match(html, /worker-src 'self' blob:/);
console.log('PASS: reading words in pictures loads only from this page');
