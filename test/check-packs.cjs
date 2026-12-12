// Packs are optional downloads: data only, small enough, checked by hash, with a licence and a credit.
const assert = require('node:assert'); const fs = require('node:fs'); const path = require('node:path');
const m = JSON.parse(fs.readFileSync(path.join(__dirname, '..', 'web', 'packs.json'), 'utf8'));
assert.ok(m.maxPackBytes <= 314572800, 'pack size cap is at most 300 MB');
assert.ok(m.packs.length >= 1);
const notices = fs.readFileSync(path.join(__dirname, '..', 'THIRD_PARTY_NOTICES.md'), 'utf8');
for (const p of m.packs) {
  assert.ok(p.id && p.name && p.what && p.licence && p.credit, 'each pack has a name, a plain description, a licence and a credit: ' + p.id);
  assert.ok(p.bytes <= m.maxPackBytes, p.id + ' is within the size cap');
  assert.equal(p.files.reduce((n, f) => n + f.bytes, 0), p.bytes, p.id + ' size matches its files');
  for (const f of p.files) {
    assert.match(f.sha256, /^[0-9a-f]{64}$/, 'sha256 for ' + f.path);
    assert.ok(!f.path.includes('..') && !path.isAbsolute(f.path), 'safe path ' + f.path);
    assert.ok(/\.(json|txt|onnx)$/.test(f.path), 'data files only (no programs): ' + f.path);
  }
  assert.ok(/whisper/i.test(notices), 'Whisper is credited in THIRD_PARTY_NOTICES.md');
}
const html = fs.readFileSync(path.join(__dirname, '..', 'web', 'index.html'), 'utf8');
assert.match(html, /connect-src 'self'/, 'the page still allows connections only to itself');
console.log('PASS: packs list is within the size cap, every file has a hash, only data files, licence and credit present');
