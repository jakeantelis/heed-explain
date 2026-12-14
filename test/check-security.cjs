// Run: node test/check-security.cjs  (or: npm test). Regressions from the security review. All inputs are made up.
const assert = require('node:assert/strict');
const fs = require('node:fs');

// The reader used where there is no built-in URL (the Mac app) must agree with browsers about backslashes, %00, and bracketed IPv6.
const URLReader = globalThis.URL; globalThis.URL = undefined;
const { checkLink } = require('../src/link-check.js');
const hosts = JSON.stringify(checkLink('https://evil.example\\@paypal.com/login'));
const nulLink = checkLink('https://evil.example%00.bank.com/login');
const ipv6Link = checkLink('https://[2606:4700:4700::1111]/login');
globalThis.URL = URLReader;
assert.match(hosts, /"host":"evil\.example"/);
assert.equal(nulLink.links[0].flagged, true);
assert.notEqual(nulLink.links[0].site, 'bank.com');
assert.equal(ipv6Link.links[0].host, '[2606:4700:4700::1111]');
console.log('PASS: backslash, %00 host, and bracketed IPv6 links are handled safely');

// C2PA credentials lookup must never resolve prototype properties (toString / constructor).
const { describe } = require('../src/credentials.js');
const protoCred = describe({ active_manifest: 'toString', manifests: {} });
assert.equal(protoCred.present, false);
const actCred = describe({
  active_manifest: 'm1',
  manifests: { m1: { assertions: [{ label: 'c2pa.actions', data: { actions: [{ action: 'toString' }, { action: 'constructor' }] } }] } }
});
assert.ok(!JSON.stringify(actCred).includes('[native code]'));
console.log('PASS: credentials lookup ignores prototype property names');

// A very long header line must not stall the check.
const { checkHeaders, looksLikeHeaders } = require('../src/header-check.js');
const long = 'From: ' + '<'.repeat(100000) + 'a@'.repeat(20000) + '\nReply-To: ' + 'a@'.repeat(40000) + '\nMessage-ID: <1@example.test>\nReceived: from x\n';
let t = Date.now(); checkHeaders(long, () => null);
assert.ok(Date.now() - t < 1500, 'headers took ' + (Date.now() - t) + ' ms');
console.log('PASS: very long header lines are read quickly');

// Prototype-property header names (Constructor, toString, valueOf, __proto__) must never crash parse/looksLikeHeaders/checkHeaders.
for (const badHeader of [
  'Constructor: ' + 'a'.repeat(50),
  'toString: ' + 'b'.repeat(50) + '\n folded continuation',
  'valueOf: ' + 'c'.repeat(50),
  'hasOwnProperty: ' + 'd'.repeat(50),
  'From: a@example.test\nConstructor: oops\nReceived: from mail.example.test\nMessage-ID: <1@example.test>'
]) {
  assert.doesNotThrow(() => looksLikeHeaders(badHeader));
  assert.doesNotThrow(() => checkHeaders(badHeader, () => null));
}
assert.equal(looksLikeHeaders('Constructor: ' + 'a'.repeat(50)), false);
console.log('PASS: prototype-property header names never crash header checks');

// A photo whose tags all point at the same long text must not stall the check.
const { checkFile } = require('../src/file-check.js');
const n = 300, text = 100000, tiff = Buffer.alloc(8 + 2 + n * 12 + 4 + text, 65);
tiff.write('II'); tiff.writeUInt16LE(42, 2); tiff.writeUInt32LE(8, 4); tiff.writeUInt16LE(n, 8);
for (let i = 0; i < n; i++) { const e = 10 + i * 12; tiff.writeUInt16LE(i + 1, e); tiff.writeUInt16LE(2, e + 2); tiff.writeUInt32LE(text, e + 4); tiff.writeUInt32LE(10 + n * 12 + 4, e + 8); }
const app1 = Buffer.concat([Buffer.from('Exif\0\0'), tiff.subarray(0, 60000)]);
const big = Buffer.alloc(8 + 2 + n * 12 + 4 + 45000, 65); tiff.copy(big, 0, 0, 10 + n * 12 + 4);
for (let i = 0; i < n; i++) big.writeUInt32LE(45000, 10 + i * 12 + 4);
const seg = Buffer.concat([Buffer.from([0xff, 0xe1, ((big.length + 8) >> 8) & 255, (big.length + 8) & 255]), Buffer.from('Exif\0\0'), big]);
const jpeg = Buffer.concat([Buffer.from([0xff, 0xd8]), ...Array(60).fill(seg), Buffer.from([0xff, 0xd9])]);
t = Date.now(); checkFile(new Uint8Array(jpeg), jpeg.length);
assert.ok(Date.now() - t < 1500, 'photo took ' + (Date.now() - t) + ' ms');
console.log('PASS: a photo built to stall the reader is read quickly');

assert.match(fs.readFileSync(__dirname + '/../web/packs.js', 'utf8'), /got > f\.bytes/);
console.log('PASS: a pack download stops as soon as it is larger than listed');
