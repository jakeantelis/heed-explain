// Tests for the photo and sound file reader, using small files built in memory.
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const { checkFile, LIMITS } = require('../src/file-check.js');

const VERDICT = /\b(is|are) (a )?(scam|fake|safe|genuine|real|authentic|deepfake|ai[- ]generated)\b|\bwas made by (an )?ai\b|\bdefinitely\b|\bguarantee[sd]?\b|\bproven?\b/i;
const bytes = a => Uint8Array.from(a);
const str = s => Array.from(s, c => c.charCodeAt(0));
const le32 = n => [n & 255, (n >> 8) & 255, (n >> 16) & 255, (n >> 24) & 255];
const le16 = n => [n & 255, (n >> 8) & 255];
const be32 = n => [(n >>> 24) & 255, (n >> 16) & 255, (n >> 8) & 255, n & 255];

// Build a little-endian TIFF block with Make, Model, Software, and a GPS block.
function tiff({ gps = true } = {}) {
  const ascii = s => [...str(s), 0];
  const make = ascii('Acme Phone'), model = ascii('Model One'), soft = ascii('PhotoEdit 3');
  const nIfd0 = gps ? 4 : 3;
  const ifd0Size = 2 + nIfd0 * 12 + 4;
  let off = 8 + ifd0Size;
  const makeOff = off; off += make.length;
  const modelOff = off; off += model.length;
  const softOff = off; off += soft.length;
  const gpsOff = off;
  const entry = (tag, type, count, val) => [...le16(tag), ...le16(type), ...le32(count), ...le32(val)];
  let ifd0 = [...le16(nIfd0), ...entry(0x010f, 2, make.length, makeOff), ...entry(0x0110, 2, model.length, modelOff), ...entry(0x0131, 2, soft.length, softOff)];
  if (gps) ifd0 = [...ifd0, ...entry(0x8825, 4, 1, gpsOff)];
  ifd0 = [...ifd0, ...le32(0)];
  let data = [...make, ...model, ...soft];
  if (gps) {
    // GPS IFD: LatRef, Lat, LonRef, Lon. Values placed after the IFD.
    const n = 4, size = 2 + n * 12 + 4, vals = gpsOff + size;
    const latVals = [40, 1, 42, 1, 0, 1].flatMap(x => le32(x)); // 40 deg 42 min 0 sec
    const lonVals = [74, 1, 0, 1, 0, 1].flatMap(x => le32(x));  // 74 deg 0 min 0 sec
    const g = [...le16(n),
      ...entry(1, 2, 2, 0x4e), // 'N\0' packed into the 4 value bytes
      ...entry(2, 5, 3, vals),
      ...entry(3, 2, 2, 0x57), // 'W\0'
      ...entry(4, 5, 3, vals + 24), ...le32(0)];
    data = [...data, ...g, ...latVals, ...lonVals];
  }
  return [0x49, 0x49, 0x2a, 0, ...le32(8), ...ifd0, ...data];
}
const jpeg = (t, extra = []) => {
  const exif = [...str('Exif'), 0, 0, ...t];
  const len = exif.length + 2;
  return bytes([0xff, 0xd8, 0xff, 0xe1, (len >> 8) & 255, len & 255, ...exif, ...extra, 0xff, 0xda, 0, 2, 0xff, 0xd9]);
};

// A phone photo with a place and a camera name.
let r = checkFile(jpeg(tiff()));
assert.equal(r.kind, 'photo'); assert.equal(r.format, 'JPEG');
const get = (res, k) => (res.facts.find(f => f[0] === k) || [])[1];
assert.equal(get(r, 'Camera or phone'), 'Acme Phone Model One');
assert.equal(get(r, 'Program that saved it'), 'PhotoEdit 3');
assert.match(get(r, 'Where it was taken'), /^40\.7000° N, 74\.0000° W$/);
assert.equal(r.sensitive, true);
assert.ok(r.notes.some(n => /where it was taken/.test(n)));

// Same photo without a place.
r = checkFile(jpeg(tiff({ gps: false })));
assert.equal(get(r, 'Where it was taken'), undefined); assert.equal(r.sensitive, false);

// A JPEG with no details says so, and says it proves nothing.
r = checkFile(bytes([0xff, 0xd8, 0xff, 0xdb, 0, 2, 0xff, 0xd9]));
assert.match(r.notes.join(' '), /no hidden details/);
assert.match(r.notes.join(' '), /does not tell you whether/);

// A file that labels itself as computer-made, through XMP.
const xmp = 'http://ns.adobe.com/xap/1.0/\u0000<x:xmpmeta><rdf:Description xmp:CreatorTool="Some Image Maker" Iptc4xmpExt:DigitalSourceType="http://cv.iptc.org/newscodes/digitalsourcetype/trainedAlgorithmicMedia"/></x:xmpmeta>';
const seg = [0xff, 0xe1, ((xmp.length + 2) >> 8) & 255, (xmp.length + 2) & 255, ...str(xmp)];
r = checkFile(bytes([0xff, 0xd8, ...seg, 0xff, 0xda, 0, 2, 0xff, 0xd9]));
assert.equal(r.found.aiLabel, true); assert.equal(get(r, 'Program named in the file'), 'Some Image Maker');
assert.match(r.notes.join(' '), /file describing itself/);
assert.match(r.notes.join(' '), /missing label tells you nothing/);

// PNG with a stored prompt.
const chunk = (type, data) => [...be32(data.length), ...str(type), ...data, 0, 0, 0, 0];
const png = bytes([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a, ...chunk('IHDR', new Array(13).fill(0)), ...chunk('tEXt', [...str('parameters'), 0, ...str('a calm lake, steps: 20')]), ...chunk('IEND', [])]);
r = checkFile(png);
assert.equal(r.format, 'PNG'); assert.equal(get(r, 'parameters'), 'a calm lake, steps: 20');
assert.match(r.notes.join(' '), /prompt from a picture-making tool/);

// WebP with no details, HEIC that cannot be read, unknown, empty, too big.
assert.equal(checkFile(bytes([...str('RIFF'), 4, 0, 0, 0, ...str('WEBP')])).format, 'WebP');
assert.match(checkFile(bytes([0, 0, 0, 24, ...str('ftypheic'), 0, 0, 0, 0])).notes.join(' '), /cannot read the details of HEIC/);
assert.equal(checkFile(bytes(str('hello world, plain text'))).kind, 'unknown');
assert.equal(checkFile(new Uint8Array(0)).empty, true);

// Sound: WAV with length and quality, MP3 with an encoder name.
const wav = bytes([...str('RIFF'), ...le32(36 + 16000), ...str('WAVE'), ...str('fmt '), ...le32(16), ...le16(1), ...le16(1), ...le32(8000), ...le32(16000), ...le16(2), ...le16(16), ...str('data'), ...le32(16000), ...new Array(16000).fill(0)]);
r = checkFile(wav);
assert.equal(r.kind, 'audio'); assert.equal(get(r, 'Length'), '1 seconds'); assert.match(get(r, 'Sound quality'), /8000 Hz, mono/);
const frame = (id, text) => [...str(id), ...be32(text.length + 1), 0, 0, 0, ...str(text)];
const tag = [...frame('TSSE', 'VoiceTool 2'), ...frame('TIT2', 'Hello')];
const id3 = bytes([...str('ID3'), 3, 0, 0, 0, 0, (tag.length >> 7) & 127, tag.length & 127, ...tag, 0xff, 0xfb, 0x90, 0]);
r = checkFile(id3);
assert.equal(r.format, 'MP3'); assert.equal(get(r, 'Program that made it'), 'VoiceTool 2'); assert.equal(get(r, 'Title'), 'Hello');
assert.ok(r.clues.length >= 3); assert.ok(/proves nothing/.test(r.clues.join(" "))); assert.ok(r.next.length >= 3);
assert.match(r.notes.join(' '), /cannot tell whether a voice belongs to a person/);
const bare = checkFile(bytes([0xff, 0xfb, 0x90, 0, 0, 0, 0, 0]));
assert.match(bare.notes.join(' '), /tells you nothing either way/);

// Wording: never a verdict, never certain. Limits line says what Heed cannot do.
for (const res of [checkFile(jpeg(tiff())), checkFile(png), checkFile(wav), checkFile(id3), bare]) {
  const ours = [...res.notes, ...res.clues, ...res.next].join(' ');
  assert.doesNotMatch(ours, VERDICT, ours.slice(0, 60));
  assert.doesNotMatch(ours, /\b(fake|deepfake)\b/i);
}
assert.match(LIMITS, /cannot tell you whether/); assert.match(LIMITS, /no guarantee either way/); assert.match(LIMITS, /Finding nothing does not mean/);

// The shareable summary of a file never contains the place or serial number.
const { summarise } = require('../src/summary.js');
const sumP = summarise('file', checkFile(jpeg(tiff())));
assert.match(sumP, /Heed looked at a picture \(JPEG\)/); assert.doesNotMatch(sumP, /40\.7000|74\.0000|Acme|Model One/);
assert.match(summarise('file', checkFile(id3)), /Heed looked at a recording/);

// Odd bytes never crash.
for (let i = 0; i < 300; i++) {
  const n = Math.floor(Math.random() * 400);
  const junk = Uint8Array.from({ length: n }, () => Math.floor(Math.random() * 256));
  for (const head of [[], [0xff, 0xd8, 0xff], [0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a], str('RIFF'), str('ID3')]) checkFile(Uint8Array.from([...head, ...junk]));
}
// A truncated EXIF block with huge claimed counts is survived.
checkFile(bytes([0xff, 0xd8, 0xff, 0xe1, 0, 40, ...str('Exif'), 0, 0, 0x49, 0x49, 0x2a, 0, 8, 0, 0, 0, 0xff, 0xff, 1, 0, 2, 0, 0xff, 0xff, 0xff, 0x7f]));


// Everyday commands get a one-line description from tldr-pages, with credit and a safety hedge.
const { explain } = require('../src/paste-check.js');
const tl = require('../src/data/tldr-data.js');
assert.ok(Object.keys(tl).length > 150);
const e = explain('jq . data.json');
assert.match(e.steps[0].notes.join(' '), /Description from tldr-pages/);
assert.match(e.steps[0].notes.join(' '), /does not say whether this particular use is safe/);
assert.equal(e.steps[0].unknown, false);
assert.match(explain('zzqx --flag').steps[0].notes.join(' '), /don’t recognise/);
const tsrc = fs.readFileSync(path.join(__dirname, '..', 'src', 'data', 'tldr-data.js'), 'utf8');
assert.match(tsrc, /CC BY 4\.0/); assert.match(fs.readFileSync(path.join(__dirname, '..', 'THIRD_PARTY_NOTICES.md'), 'utf8'), /tldr-pages/);

// No network or storage calls in the reader.
const src = fs.readFileSync(path.join(__dirname, '..', 'src', 'file-check.js'), 'utf8');
assert.doesNotMatch(src, /\b(fetch|XMLHttpRequest|WebSocket|localStorage|sessionStorage|indexedDB|innerHTML|eval|sendBeacon)\b/);
console.log('PASS: photo and sound details read, wording never certain, damaged files survived');
