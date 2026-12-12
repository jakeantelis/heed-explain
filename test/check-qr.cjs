const assert = require('node:assert/strict'); const fs = require('node:fs'); const path = require('node:path'); const zlib = require('node:zlib');
const { decode } = require('../src/qr.js'); const { checkLink } = require('../src/link-check.js'); const { checkMessage } = require('../src/message-check.js');
// Tiny reader for the 8-bit grey PNGs in test/fixtures (made by a QR generator, not by Heed).
function readPng(file) { const b = fs.readFileSync(path.join(__dirname, 'fixtures', file)); let p = 8, w = 0, h = 0; const idat = []; while (p < b.length) { const len = b.readUInt32BE(p), type = b.toString('latin1', p + 4, p + 8); if (type === 'IHDR') { w = b.readUInt32BE(p + 8); h = b.readUInt32BE(p + 12); } if (type === 'IDAT') idat.push(b.subarray(p + 8, p + 8 + len)); p += 12 + len; }
  const raw = zlib.inflateSync(Buffer.concat(idat)); const rgba = new Uint8ClampedArray(w * h * 4); for (let y = 0; y < h; y++) for (let x = 0; x < w; x++) { const v = raw[y * (w + 1) + 1 + x]; const o = (y * w + x) * 4; rgba[o] = rgba[o + 1] = rgba[o + 2] = v; rgba[o + 3] = 255; } return { rgba, w, h }; }
let q = readPng('qr-link.png'); const link = decode(q.rgba, q.w, q.h);
assert.equal(link, 'https://paypal.com.account-check.example/login');
const lk = checkLink(link).links[0]; assert.equal(lk.site, 'account-check.example'); assert.equal(lk.flagged, true);
q = readPng('qr-message.png'); const msg = decode(q.rgba, q.w, q.h); assert.match(msg, /gift cards/); assert.ok(checkMessage(msg).matches.length >= 2);
q = readPng('no-qr.png'); assert.equal(decode(q.rgba, q.w, q.h), null);
assert.equal(decode(new Uint8ClampedArray(4), 100, 100), null); assert.equal(decode(new Uint8ClampedArray(0), 0, 0), null);
console.log('PASS: QR codes read from pictures, links and messages inside them go through the normal checks, noise gives nothing');
