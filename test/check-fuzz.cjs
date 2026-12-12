// Junk-in, nothing-breaks: random and oversized input must never crash or hang any check.
const assert = require('assert');
const fs = require('fs'), path = require('path');
const R = require('../src/runner.js');
const { checkFile } = require('../src/file-check.js');
let seed = 12345; const rnd = () => (seed = (seed * 1664525 + 1013904223) % 4294967296) / 4294967296;
const pick = a => a[Math.floor(rnd() * a.length)];
const frags = ['https://', 'http://', 'www.', '.com', 'paypal', 'pаypal', '|', '| bash', 'curl ', 'sudo ', 'rm -rf /', '$(', '`', '"', "'", '\\', '\u0000', '‮', '​', '😀', '+1 555', '(555) 010', 'URGENT', 'act now', 'gift card', 'wire', 'Subject:', 'Received: from', '<', '>', '{', '[', '%', '&', '=', '\n', '\t', 'xn--', '::1', '1.2.3.4', '999.999.999.999', 'a'.repeat(5000), '((((((((((', '<<EOF', ';;', '&&', '||'];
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
const dir = path.join(__dirname, 'fixtures');
if (fs.existsSync(dir)) for (const f of fs.readdirSync(dir).filter(x => /\.(png|jpe?g)$/.test(x))) { const b = fs.readFileSync(path.join(dir, f)); for (let k = 0; k < b.length; k += Math.max(1, Math.floor(b.length / 100))) timed(() => checkFile(new Uint8Array(b.subarray(0, k)), f)); }
assert.ok(slowest < 2000, 'a check took ' + slowest + ' ms on junk input');
console.log('PASS: junk, huge and cut-off input never crashes or hangs any check (slowest ' + slowest + ' ms)');
