// Tests for the zip name lister, using tiny zip files built in memory.
const assert = require('node:assert/strict');
const fs = require('node:fs'), path = require('node:path');
const { checkFile } = require('../src/file-check.js');

const VERDICT = /\b(is|are) (a )?(scam|fake|safe|genuine|real|authentic|malware|a virus)\b|\bmalicious\b|\bdefinitely\b|\bguarantee[sd]?\b|\bproven?\b/i;
const PLATFORM = /\b(windows|linux|android|iphone|ios|phone|mac|macos)\b/i;

// A stored (not compressed) zip. Each item: { name, data, locked, unpacked }.
function zip(items, { comment = '', zip64 = false, prefix = 0, count } = {}) {
  const le16 = n => Buffer.from([n & 255, (n >> 8) & 255]);
  const le32 = n => { const b = Buffer.alloc(4); b.writeUInt32LE(n >>> 0); return b; };
  const locals = [], central = []; let off = 0;
  for (const it of items) {
    const name = Buffer.from(it.name, 'utf8'), data = Buffer.from(it.data || 'x'), flags = (it.locked ? 1 : 0) | 0x800;
    const local = Buffer.concat([le32(0x04034b50), le16(20), le16(flags), le16(0), le32(0), le32(0), le32(data.length), le32(it.unpacked ?? data.length), le16(name.length), le16(0), name, data]);
    central.push(Buffer.concat([le32(0x02014b50), le16(20), le16(20), le16(flags), le16(0), le32(0), le32(0), le32(data.length), le32(it.unpacked ?? data.length), le16(name.length), le16(0), le16(0), le16(0), le16(0), le32(0), le32(off), name]));
    locals.push(local); off += local.length;
  }
  const cd = Buffer.concat(central), n = count ?? items.length, c = Buffer.from(comment);
  const locator = zip64 ? Buffer.concat([le32(0x07064b50), le32(0), le32(0), le32(0), le32(1)]) : Buffer.alloc(0);
  const end = Buffer.concat([le32(0x06054b50), le16(0), le16(0), le16(n), le16(n), le32(cd.length), le32(off), le16(c.length), c]);
  return new Uint8Array(Buffer.concat([Buffer.alloc(prefix, 'p'), ...locals, cd, locator, end]));
}
const read = (items, opts) => checkFile(zip(items, opts));
const all = r => r.headline + ' ' + r.notes.join(' ') + ' ' + r.facts.map(f => f.join(': ')).join(' | ') + ' ' + r.next.join(' ');
const fact = (r, k) => (r.facts.find(f => f[0] === k) || [])[1];
const seen = [];
const check = (r) => { seen.push(r); return r; };

// An ordinary zip: listed, nothing flagged, and no claim that it is fine.
let r = check(read([{ name: 'holiday/' }, { name: 'holiday/beach.jpg' }, { name: 'holiday/notes.txt' }, { name: '__MACOSX/holiday/._beach.jpg' }, { name: 'site/app.min.js.map' }, { name: 'a.tar.gz' }]));
assert.equal(r.kind, 'zip'); assert.equal(r.flagged, 0); assert.equal(fact(r, 'Files inside'), '4');
assert.match(r.headline, /Nothing stood out/); assert.match(r.notes[0], /does not mean/);

r = check(read([{ name: 'invoice.pdf.exe' }, { name: 'photo.jpg                    .scr' }]));
assert.equal(r.flagged, 1); assert.match(fact(r, 'Names made to look like something else'), /invoice\.pdf\.exe/); assert.match(all(r), /photo\.jpg \.scr/);

r = check(read([{ name: 'ann\u202egpj.exe' }]));
assert.match(all(r), /hidden characters/); assert.doesNotMatch(all(r), /\u202e/);

r = check(read([{ name: 'setup.msi' }, { name: 'a.js' }, { name: 'b.js' }, { name: 'c.sh' }, { name: 'd.vbs' }, { name: 'e.bat' }, { name: 'Tool.app/Contents/MacOS/run.sh' }]));
assert.equal(r.flagged, 2); assert.match(fact(r, 'Programs or scripts inside'), /and 2 more$/); assert.equal(fact(r, 'Apps inside'), 'Tool.app');

r = check(read([{ name: 'statement.pdf', locked: true }]));
assert.equal(r.flagged, 1); assert.match(all(r), /password/);

r = check(read([{ name: '../../start.txt' }, { name: '/etc/thing' }, { name: 'a\\..\\b.txt' }]));
assert.match(all(r), /outside the folder/);

r = check(read([{ name: 'big.bin', unpacked: 4000000000 }]));
assert.match(all(r), /unpacks to far more/);

r = check(read(Array.from({ length: 2500 }, (_, i) => ({ name: 'f' + i }))));
assert.match(all(r), /thousands/);

r = check(read([{ name: '[Content_Types].xml' }, { name: 'word/vbaProject.bin' }]));
assert.equal(r.format, 'Office document'); assert.match(fact(r, 'Kind of file'), /Office document/); assert.match(all(r), /macros/);

// A comment after the end record, and extra bytes in front of the zip.
assert.equal(read([{ name: 'x.exe' }], { comment: 'hello PK\u0005\u0006 there' }).flagged, 1);
const front = zip([{ name: 'x.exe' }], { prefix: 500 }); front[0] = 0x50; front[1] = 0x4b; front[2] = 3; front[3] = 4;
assert.equal(checkFile(front).flagged, 1);

// Cannot be read: extra-large format, cut off, junk. Each says so and flags nothing.
r = check(read([{ name: 'x.exe' }], { zip64: true })); assert.equal(r.readable, false); assert.match(all(r), /extra-large/);
r = check(checkFile(zip([{ name: 'x.exe' }]).subarray(0, 40))); assert.equal(r.readable, false); assert.match(all(r), /cut off or damaged/);
r = check(checkFile(Uint8Array.from([0x50, 0x4b, 3, 4, 1, 2, 3, 4, 5, 6, 7, 8]))); assert.equal(r.readable, false); assert.equal(r.flagged, 0);

// Only the end of a large file is handed over, with its real size.
const { checkZip, checkZipText } = require('../src/zip-check.js');
const whole = zip([{ name: 'a.exe', data: 'y'.repeat(5000) }]);
r = checkZip(whole.subarray(whole.length - 200), 900000000); assert.equal(r.flagged, 1); assert.equal(fact(r, 'Size'), '858.3 MB');
assert.equal(checkZipText(Buffer.from(zip([{ name: 'café.exe' }])).toString('latin1'), 100).flagged, 1);
assert.match(all(checkZipText(Buffer.from(zip([{ name: 'café.exe' }])).toString('latin1'), 100)), /café\.exe/);

// Wording: never a verdict, never a platform name, and names stay out of the copied summary.
const { summarize } = require('../src/summary.js');
for (const x of seen) {
  const words = x.headline + ' ' + x.notes.join(' ') + ' ' + x.next.join(' ') + ' ' + x.limits + ' ' + x.facts.map(f => f[0]).join(' ');
  assert.doesNotMatch(words, VERDICT, words); assert.doesNotMatch(words, PLATFORM, words);
}
assert.doesNotMatch(summarize('file', read([{ name: 'secret-name.pdf.exe' }])), /secret-name/);

const src = fs.readFileSync(path.join(__dirname, '..', 'src', 'zip-check.js'), 'utf8');
assert.doesNotMatch(src, /\b(fetch|XMLHttpRequest|WebSocket|localStorage|sessionStorage|indexedDB|innerHTML|eval|sendBeacon|TextDecoder\()\b/);
console.log('PASS: zip names listed and explained without unpacking, wording never certain, damaged zips survived');
