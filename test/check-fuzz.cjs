// Junk-in, nothing-breaks: random and oversized input must never crash or hang any check.
const assert = require('assert');
const fs = require('fs'), path = require('path');
const R = require('../src/runner.js');
const { checkFile } = require('../src/file-check.js');
let seed = 12345; const rnd = () => (seed = (seed * 1664525 + 1013904223) % 4294967296) / 4294967296;
const pick = a => a[Math.floor(rnd() * a.length)];
const frags = ['https://', 'http://', 'www.', '.com', 'paypal', 'pаypal', '|', '| bash', 'curl ', 'sudo ', 'rm -rf /', '$(', '`', '"', "'", '\\', '\u0000', '\u202e', '\u200b', '😀', '+1 555', '(555) 010', 'URGENT', 'act now', 'gift card', 'wire', 'Subject:', 'Received: from', '<', '>', '{', '[', '%', '&', '=', '\n', '\t', 'xn--', '::1', '1.2.3.4', '999.999.999.999', 'a'.repeat(5000), '((((((((((', '<<EOF', ';;', '&&', '||'];
const modes = [undefined, 'message', 'link', 'command', 'number', 'headers'];
let slowest = 0;
const timed = (f) => { const t = Date.now(); f(); slowest = Math.max(slowest, Date.now() - t); };
for (let i = 0; i < 2500; i++) {
  let s = ''; const k = 1 + Math.floor(rnd() * 12); for (let j = 0; j < k; j++) s += pick(frags) + (rnd() < .4 ? ' ' : '');
  timed(() => { JSON.stringify(R.run(s, pick(modes))); });
}
for (const m of modes) for (const s of ['', ' ', 'a'.repeat(200000), 'http://' + 'a.'.repeat(30000) + 'com', 'curl ' + '| '.repeat(5000), 'urgent '.repeat(30000), '('.repeat(20000), 'Received: from x\n'.repeat(5000), '\u0000\u0001', '+' + '1'.repeat(10000), '$('.repeat(3000)]) timed(() => { JSON.stringify(R.run(s, m)); });
const heads = [[0xff, 0xd8, 0xff, 0xe1], [0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a], [...Buffer.from('RIFF')], [...Buffer.from('ID3')], [...Buffer.from('OggS')], [0, 0, 0, 0x20, ...Buffer.from('ftypM4A ')], [...Buffer.from('II*\0')]];
for (let i = 0; i < 1500; i++) {
  const h = pick(heads), b = Buffer.alloc(Math.floor(rnd() * rnd() * 20000) + h.length); Buffer.from(h).copy(b, 0);
  for (let j = h.length; j < b.length; j++) b[j] = Math.floor(rnd() * 256);
  timed(() => { JSON.stringify(checkFile(new Uint8Array(b), 'x.' + pick(['jpg', 'png', 'wav', 'mp3', 'm4a']))); });
}
// Zips: random bytes after a zip start, and a real end record pointing at random directory bytes.
const { checkZip, checkZipText } = require('../src/zip-check.js');
for (let i = 0; i < 3000; i++) {
  const body = Buffer.alloc(Math.floor(rnd() * rnd() * 3000));
  for (let j = 0; j < body.length; j++) body[j] = rnd() < .3 ? pick([0x50, 0x4b, 1, 2, 5, 6, 0, 0xff, 46, 47, 92]) : Math.floor(rnd() * 256);
  if (body.length > 50 && rnd() < .8) Buffer.from([0x50, 0x4b, 1, 2]).copy(body, 0);
  const end = Buffer.alloc(22); end.writeUInt32LE(0x06054b50, 0);
  end.writeUInt16LE(Math.floor(rnd() * 65536), 10);
  end.writeUInt32LE(rnd() < .7 ? body.length : Math.floor(rnd() * 4294967296), 12);
  end.writeUInt32LE(Math.floor(rnd() * 4294967296), 16);
  const z = new Uint8Array(Buffer.concat([body, end]));
  timed(() => { JSON.stringify(checkZip(z, z.length)); JSON.stringify(checkFile(new Uint8Array(Buffer.concat([Buffer.from([0x50, 0x4b, 3, 4]), z])))); });
}
// Worst cases: a full-size tail of nothing, and very long awkward names.
for (const b of [new Uint8Array(4 * 1024 * 1024), new Uint8Array(4 * 1024 * 1024).fill(0x50)]) timed(() => checkZip(b, b.length));
for (const nm of [' '.repeat(60000) + 'x', '.'.repeat(60000) + 'exe', 'a.pdf' + ' .'.repeat(30000) + 'z', '../'.repeat(20000)]) {
  const name = Buffer.from(nm), h = Buffer.alloc(46); h.writeUInt32LE(0x02014b50, 0); h.writeUInt16LE(name.length, 28);
  const end = Buffer.alloc(22); end.writeUInt32LE(0x06054b50, 0); end.writeUInt16LE(1, 10); end.writeUInt32LE(46 + name.length, 12);
  timed(() => checkZip(new Uint8Array(Buffer.concat([h, name, end])), 100000));
}
assert.equal(checkZipText('', 0).readable, false);

const dir = path.join(__dirname, 'fixtures');
if (fs.existsSync(dir)) for (const f of fs.readdirSync(dir).filter(x => /\.(png|jpe?g)$/.test(x))) { const b = fs.readFileSync(path.join(dir, f)); for (let k = 0; k < b.length; k += Math.max(1, Math.floor(b.length / 100))) timed(() => checkFile(new Uint8Array(b.subarray(0, k)), f)); }
assert.ok(slowest < 2000, 'a check took ' + slowest + ' ms on junk input');
console.log('PASS: junk, huge and cut-off input never crashes or hangs any check (slowest ' + slowest + ' ms)');
