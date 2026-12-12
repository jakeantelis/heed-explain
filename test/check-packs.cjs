// Packs are optional downloads: data only, small enough, checked by hash, with a license and a credit.
const assert = require('node:assert'); const fs = require('node:fs'); const path = require('node:path');
const m = JSON.parse(fs.readFileSync(path.join(__dirname, '..', 'web', 'packs.json'), 'utf8'));
assert.ok(m.maxPackBytes <= 314572800, 'pack size cap is at most 300 MB');
assert.ok(m.packs.length >= 1);
const notices = fs.readFileSync(path.join(__dirname, '..', 'THIRD_PARTY_NOTICES.md'), 'utf8');
for (const p of m.packs) {
  assert.ok(p.id && p.name && p.what && p.license && p.credit, 'each pack has a name, a plain description, a license and a credit: ' + p.id);
  assert.ok(p.bytes <= m.maxPackBytes, p.id + ' is within the size cap');
  assert.equal(p.files.reduce((n, f) => n + f.bytes, 0), p.bytes, p.id + ' size matches its files');
  for (const f of p.files) {
    assert.match(f.sha256, /^[0-9a-f]{64}$/, 'sha256 for ' + f.path);
    assert.ok(!f.path.includes('..') && !path.isAbsolute(f.path), 'safe path ' + f.path);
    assert.ok(/\.(json|txt|onnx)$/.test(f.path), 'data files only (no programs): ' + f.path);
  }
  assert.ok(/whisper/i.test(notices), 'Whisper is credited in THIRD_PARTY_NOTICES.md');
}
// The list must carry a valid signature from the key whose public half is in packs.js.
const crypto = require('node:crypto');
const js = fs.readFileSync(path.join(__dirname, '..', 'web', 'packs.js'), 'utf8');
const pub = /PUBLIC_KEY = '([^']+)'/.exec(js)[1];
const key = crypto.createPublicKey({ key: Buffer.concat([Buffer.from('302a300506032b6570032100', 'hex'), Buffer.from(pub, 'base64')]), format: 'der', type: 'spki' });
const listBytes = fs.readFileSync(path.join(__dirname, '..', 'web', 'packs.json')), sigBytes = Buffer.from(fs.readFileSync(path.join(__dirname, '..', 'web', 'packs.json.sig'), 'utf8').trim(), 'base64');
assert.ok(crypto.verify(null, listBytes, key, sigBytes), 'packs.json is signed with the pack key (run node tools/sign-packs.cjs after any change)');
assert.ok(!crypto.verify(null, Buffer.concat([listBytes, Buffer.from(' ')]), key, sigBytes), 'a changed list fails the signature');
assert.ok(!fs.readdirSync(path.join(__dirname, '..')).some(f => /\.(pem|key)$/.test(f)), 'no private key file in the repo');
const html = fs.readFileSync(path.join(__dirname, '..', 'web', 'index.html'), 'utf8');
assert.equal((/connect-src ([^;"]*);/.exec(html) || [])[1], "'self' https://packs.stillsentry.com", 'the page may connect only to itself and Heed’s own pack host');
console.log('PASS: packs list is within the size cap, every file has a hash, only data files, license and credit present');
