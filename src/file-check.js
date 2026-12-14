// Reads the details stored inside a photo or a sound file and describes them in plain words.
// Works on bytes already in memory. Nothing is run, sent or saved.
// It cannot tell whether a picture or voice is real or computer-made, and it never says so.
(function (root) {
  'use strict';

  const LIMITS = 'This reads the details stored inside the file. It cannot tell you whether a picture or recording is real or fake, and it gives no guarantee either way. Finding nothing does not mean it is genuine, and finding something does not prove it is. Anyone can add, change or remove these details.';
  const MAX_BYTES = 60 * 1024 * 1024;

  const clean = (s, n) => String(s).replace(/[\u0000-\u001f\u007f-\u009f\u200b-\u200f\u202a-\u202e\u2066-\u2069\ufeff]/g, ' ').replace(/\s+/g, ' ').trim().slice(0, n || 100);
  const ascii = (b, o, n) => { let s = ''; for (let i = 0; i < n && o + i < b.length; i++) s += String.fromCharCode(b[o + i]); return s; };
  const u32be = (b, o) => ((b[o] << 24) | (b[o + 1] << 16) | (b[o + 2] << 8) | b[o + 3]) >>> 0;
  const u32le = (b, o) => ((b[o + 3] << 24) | (b[o + 2] << 16) | (b[o + 1] << 8) | b[o]) >>> 0;
  const u16le = (b, o) => b[o] | (b[o + 1] << 8);
  const utf8 = (b, o, n) => { try { return new TextDecoder('utf-8').decode(b.subarray(o, o + n)); } catch (e) { return ascii(b, o, n); } };

  function detect(b) {
    if (b.length > 3 && b[0] === 0xff && b[1] === 0xd8 && b[2] === 0xff) return { kind: 'photo', format: 'JPEG' };
    if (ascii(b, 0, 8) === '\u0089PNG\r\n\u001a\n') return { kind: 'photo', format: 'PNG' };
    if (ascii(b, 0, 4) === 'RIFF' && ascii(b, 8, 4) === 'WEBP') return { kind: 'photo', format: 'WebP' };
    if (ascii(b, 0, 4) === 'RIFF' && ascii(b, 8, 4) === 'WAVE') return { kind: 'audio', format: 'WAV' };
    if (ascii(b, 0, 3) === 'ID3' || (b[0] === 0xff && (b[1] & 0xe0) === 0xe0)) return { kind: 'audio', format: 'MP3' };
    if (ascii(b, 4, 4) === 'ftyp') {
      const brand = ascii(b, 8, 4);
      if (/^(heic|heix|hevc|mif1|msf1|avif)/.test(brand)) return { kind: 'photo', format: /avif/.test(brand) ? 'AVIF' : 'HEIC', unreadable: true };
      return { kind: 'audio', format: /^M4A|^M4B/.test(brand) ? 'M4A' : 'MP4 audio' };
    }
    if (ascii(b, 0, 4) === 'OggS') return { kind: 'audio', format: 'Ogg' };
    if (ascii(b, 0, 4) === 'fLaC') return { kind: 'audio', format: 'FLAC' };
    return { kind: 'unknown', format: '' };
  }

  // ---------- TIFF / EXIF ----------
  const TYPE_SIZE = { 1: 1, 2: 1, 3: 2, 4: 4, 5: 8, 7: 1, 9: 4, 10: 8 };
  function tiffValue(d, type, count, o, le) {
    if (type === 2) { let s = ''; for (let i = 0; i < count && i < 300; i++) { const c = d.getUint8(o + i); if (c === 0) break; s += String.fromCharCode(c); } return clean(s); }
    const out = [];
    for (let i = 0; i < Math.min(count, 8); i++) {
      if (type === 3) out.push(d.getUint16(o + i * 2, le));
      else if (type === 4) out.push(d.getUint32(o + i * 4, le));
      else if (type === 5) { const den = d.getUint32(o + i * 8 + 4, le); out.push(den ? d.getUint32(o + i * 8, le) / den : 0); }
      else out.push(d.getUint8(o + i));
    }
    return out;
  }
  function readIfd(d, base, off, le) {
    const res = {};
    if (base + off + 2 > d.byteLength) return res;
    const n = d.getUint16(base + off, le);
    for (let i = 0; i < n && i < 300; i++) {
      const e = base + off + 2 + i * 12;
      if (e + 12 > d.byteLength) break;
      const tag = d.getUint16(e, le), type = d.getUint16(e + 2, le), count = d.getUint32(e + 4, le);
      const size = (TYPE_SIZE[type] || 1) * count;
      if (count > 100000) continue;
      const vo = size <= 4 ? e + 8 : base + d.getUint32(e + 8, le);
      if (vo < 0 || vo + size > d.byteLength) continue;
      res[tag] = tiffValue(d, type, count, vo, le);
    }
    return res;
  }
  function readExif(bytes, start, info) {
    if (info.exif) return; // a real picture has one block; repeats are only read once
    try {
      const d = new DataView(bytes.buffer, bytes.byteOffset + start, bytes.length - start);
      const bo = d.getUint16(0);
      const le = bo === 0x4949; if (!le && bo !== 0x4d4d) return;
      const ifd0 = readIfd(d, 0, d.getUint32(4, le), le);
      const exif = ifd0[0x8769] ? readIfd(d, 0, ifd0[0x8769][0], le) : {};
      const gps = ifd0[0x8825] ? readIfd(d, 0, ifd0[0x8825][0], le) : {};
      info.exif = true;
      const str = v => (typeof v === 'string' && v ? v : '');
      info.make = str(ifd0[0x010f]); info.model = str(ifd0[0x0110]); info.software = str(ifd0[0x0131]);
      info.artist = str(ifd0[0x013b]); info.copyright = str(ifd0[0x8298]);
      info.date = str(exif[0x9003]) || str(ifd0[0x0132]);
      info.lens = str(exif[0xa434]);
      info.serial = str(exif[0xa431]);
      if (gps[2] && gps[4] && gps[2].length >= 3 && gps[4].length >= 3) {
        const conv = v => v[0] + v[1] / 60 + v[2] / 3600;
        const lat = conv(gps[2]) * (str(gps[1]) === 'S' ? -1 : 1), lon = conv(gps[4]) * (str(gps[3]) === 'W' ? -1 : 1);
        if (isFinite(lat) && isFinite(lon) && Math.abs(lat) <= 90 && Math.abs(lon) <= 180) info.gps = { lat, lon };
      }
    } catch (e) { /* damaged details are skipped */ }
  }

  function readXmp(text, info) {
    info.xmp = true;
    const tool = /CreatorTool(?:="([^"]{1,120})"|>([^<]{1,120})<)/.exec(text);
    if (tool) info.creatorTool = clean(tool[1] || tool[2], 80);
    if (/DigitalSourceType[^]{0,200}?(trainedAlgorithmicMedia|compositeWithTrainedAlgorithmicMedia|algorithmicMedia)/i.test(text) || /trainedAlgorithmicMedia/i.test(text)) info.aiLabel = true;
  }

  function readJpeg(b, info) {
    let o = 2;
    while (o + 4 <= b.length) {
      if (b[o] !== 0xff) break;
      const marker = b[o + 1];
      if (marker === 0xda || marker === 0xd9) break;
      if (marker >= 0xd0 && marker <= 0xd8) { o += 2; continue; }
      const len = (b[o + 2] << 8) | b[o + 3];
      const seg = o + 4;
      if (len < 2) break;
      if (marker === 0xe1 && ascii(b, seg, 6) === 'Exif\u0000\u0000') readExif(b, seg + 6, info);
      else if (marker === 0xe1 && ascii(b, seg, 28) === 'http://ns.adobe.com/xap/1.0/') readXmp(utf8(b, seg + 29, Math.min(len - 31, 300000)), info);
      else if (marker === 0xeb && ascii(b, seg, 2) === 'JP') { const t = ascii(b, seg, Math.min(len, 400)); if (/jumb|c2pa/i.test(t)) info.credentials = true; }
      o += 2 + len;
    }
  }

  function readPng(b, info) {
    let o = 8, count = 0;
    while (o + 8 <= b.length && count++ < 500) {
      const len = u32be(b, o), type = ascii(b, o + 4, 4), data = o + 8;
      if (len > b.length) break;
      if (type === 'tEXt') {
        const z = b.indexOf(0, data);
        if (z > 0 && z < data + len) info.text.push([clean(ascii(b, data, z - data), 40), clean(ascii(b, z + 1, data + len - z - 1), 160)]);
      } else if (type === 'iTXt') {
        const z = b.indexOf(0, data);
        if (z > 0 && z < data + len) {
          const key = clean(ascii(b, data, z - data), 40);
          if (b[z + 1] === 0) { // not compressed
            let p = z + 3; for (let k = 0; k < 2 && p < data + len; k++) { p = b.indexOf(0, p) + 1; if (p === 0) break; }
            if (p > 0 && p <= data + len) {
              const text = utf8(b, p, Math.min(data + len - p, 300000));
              if (key === 'XML:com.adobe.xmp') readXmp(text, info); else info.text.push([key, clean(text, 160)]);
            }
          }
        }
      } else if (type === 'eXIf') readExif(b, data, info);
      else if (type === 'caBX') info.credentials = true;
      else if (type === 'IDAT') { /* picture data: details can still follow */ }
      o = data + len + 4;
    }
  }

  function readWebp(b, info) {
    let o = 12, count = 0;
    while (o + 8 <= b.length && count++ < 200) {
      const type = ascii(b, o, 4), len = u32le(b, o + 4), data = o + 8;
      if (len > b.length) break;
      if (type === 'EXIF') readExif(b, ascii(b, data, 6) === 'Exif\u0000\u0000' ? data + 6 : data, info);
      else if (type === 'XMP ') readXmp(utf8(b, data, Math.min(len, 300000)), info);
      o = data + len + (len & 1);
    }
  }

  const fmtCoord = g => Math.abs(g.lat).toFixed(4) + '° ' + (g.lat < 0 ? 'S' : 'N') + ', ' + Math.abs(g.lon).toFixed(4) + '° ' + (g.lon < 0 ? 'W' : 'E');

  function describePhoto(format, info, size) {
    const facts = [['Kind of file', format], ['Size', human(size)]];
    const notes = [];
    if (info.make || info.model) facts.push(['Camera or phone', clean((info.make + ' ' + info.model).trim(), 80)]);
    if (info.lens) facts.push(['Lens', info.lens]);
    if (info.date) facts.push(['Date and time', info.date]);
    if (info.gps) facts.push(['Where it was taken', fmtCoord(info.gps)]);
    if (info.serial) facts.push(['Camera serial number', info.serial]);
    if (info.artist) facts.push(['Owner or author', info.artist]);
    if (info.copyright) facts.push(['Copyright note', info.copyright]);
    if (info.software) facts.push(['Program that saved it', info.software]);
    if (info.creatorTool) facts.push(['Program named in the file', info.creatorTool]);
    for (const [k, v] of info.text || []) facts.push([k || 'Text note', v]);

    if (info.gps) notes.push('This picture says where it was taken. If you send the original file, the person who gets it can see that place. Many apps remove this when you share, but not all of them do.');
    if (info.serial) notes.push('A camera serial number is stored in the file. It can link pictures to the same camera.');
    if (info.date || info.make || info.model) notes.push('It names the phone or camera and when the picture was taken. These details are easy to add or change, so they are clues and not proof.');
    if (info.software || info.creatorTool) notes.push('A program name is stored in the file. Editing programs, and some picture-making tools, put their name here. Many do not, and the name can be removed or changed.');
    if (info.aiLabel) notes.push('The file carries a label saying it was made by a computer program. That is the file describing itself. Labels like this can be added or removed by anyone, so a missing label tells you nothing.');
    if ((info.text || []).some(t => /^(parameters|prompt|workflow|sd-metadata|invokeai)/i.test(t[0]))) notes.push('The file stores text that looks like settings or a prompt from a picture-making tool. That is a strong hint about how it was made, but it can be copied or faked.');
    if (info.credentials) notes.push('The file contains a content-credentials label. Where Heed can read it, the details are shown separately. Treat it as a lead to follow up and not as proof.');
    if (!facts.some(f => !['Kind of file', 'Size'].includes(f[0])) && !info.credentials && !info.aiLabel) {
      notes.push('Heed found no hidden details in this picture. Many apps and websites strip them, and so can anyone. That does not tell you whether the picture is real or computer-made.');
    }
    return { facts, notes };
  }

  // ---------- audio ----------
  function readWav(b, info) {
    let o = 12, count = 0, fmt = null, dataSize = 0;
    while (o + 8 <= b.length && count++ < 100) {
      const type = ascii(b, o, 4), len = u32le(b, o + 4), data = o + 8;
      if (type === 'fmt ' && len >= 16) fmt = { channels: u16le(b, data + 2), rate: u32le(b, data + 4), bits: u16le(b, data + 14) };
      else if (type === 'data') { dataSize = len; }
      else if (type === 'LIST' && ascii(b, data, 4) === 'INFO') {
        let p = data + 4;
        while (p + 8 <= data + len && p + 8 <= b.length) {
          const id = ascii(b, p, 4), l = u32le(b, p + 4);
          const val = clean(ascii(b, p + 8, Math.min(l, 120)), 100);
          if (id === 'ISFT' && val) info.software = val; else if (id === 'INAM' && val) info.title = val; else if (id === 'IART' && val) info.artist = val;
          p += 8 + l + (l & 1);
        }
      }
      o = data + len + (len & 1);
    }
    if (fmt) { info.channels = fmt.channels; info.rate = fmt.rate; info.bits = fmt.bits; if (fmt.rate && fmt.channels && fmt.bits && dataSize) info.seconds = dataSize / (fmt.rate * fmt.channels * (fmt.bits / 8)); }
  }

  function readId3(b, info) {
    if (ascii(b, 0, 3) !== 'ID3') return;
    const ver = b[3];
    const size = ((b[6] & 0x7f) << 21) | ((b[7] & 0x7f) << 14) | ((b[8] & 0x7f) << 7) | (b[9] & 0x7f);
    let o = 10; const end = Math.min(10 + size, b.length);
    while (o + 10 <= end && b[o] !== 0) {
      const id = ascii(b, o, 4);
      const l = ver === 4 ? ((b[o + 4] & 0x7f) << 21) | ((b[o + 5] & 0x7f) << 14) | ((b[o + 6] & 0x7f) << 7) | (b[o + 7] & 0x7f) : u32be(b, o + 4);
      const data = o + 10;
      if (l <= 0 || data + l > end) break;
      if (id[0] === 'T' && id !== 'TXXX') {
        const enc = b[data]; let text;
        if (enc === 1 || enc === 2) { try { text = new TextDecoder(enc === 2 ? 'utf-16be' : 'utf-16le').decode(b.subarray(data + 1, data + l)); } catch (e) { text = ''; } }
        else if (enc === 3) text = utf8(b, data + 1, l - 1); else text = ascii(b, data + 1, l - 1);
        text = clean(text, 100);
        if (id === 'TSSE' || id === 'TENC') info.software = info.software || text;
        else if (id === 'TIT2') info.title = text; else if (id === 'TPE1') info.artist = text;
      }
      o = data + l;
    }
  }

  function readMp4(b, info) {
    const limit = Math.min(b.length, 4 * 1024 * 1024);
    for (let i = 4; i + 24 < limit; i++) {
      if (b[i] === 0xa9 && b[i + 1] === 0x74 && b[i + 2] === 0x6f && b[i + 3] === 0x6f) {
        const size = u32be(b, i + 4);
        if (ascii(b, i + 8, 4) === 'data' && size > 16 && size < 400) { info.software = clean(utf8(b, i + 24, size - 16), 100); }
        break;
      }
    }
  }

  const CLUES = [
    'The ask comes first: urgency, secrecy, or a request for money, codes or gift cards matters more than how the voice sounds.',
    'A better test than listening: ask something only the real person would know, or say you will call them back on a number you already have.',
    'Odd rhythm, repeated phrases or strange pronunciation can happen with computer-made voices, but good ones have none of these, and real people on bad lines have all of them. So hearing nothing odd proves nothing, and hearing something odd proves nothing either.'
  ];

  function describeAudio(format, info, size) {
    const facts = [['Kind of file', format], ['Size', human(size)]];
    if (info.seconds) facts.push(['Length', Math.round(info.seconds) + ' seconds']);
    if (info.rate) facts.push(['Sound quality', info.rate + ' Hz' + (info.channels ? ', ' + (info.channels === 1 ? 'mono' : info.channels === 2 ? 'stereo' : info.channels + ' channels') : '')]);
    if (info.title) facts.push(['Title', info.title]);
    if (info.artist) facts.push(['Artist or speaker', info.artist]);
    if (info.software) facts.push(['Program that made it', info.software]);
    const notes = ['Heed cannot tell whether a voice belongs to a person or was made by a computer, and no tool can promise that. Voice copies are now good enough to fool people and detectors.'];
    if (info.software) notes.push('The file names the program that made it. Some voice and recording tools leave a name like this, but most files have none and it is easy to remove.');
    else notes.push('No program name was found inside the file. That tells you nothing either way, since most recordings carry none.');
    return { facts, notes };
  }

  const NEXT_AUDIO = [
    'If a voice asks for money, codes or secrecy: hang up, then call the person back on a number you already have.',
    'Agree a family code word now. A real relative will not mind being asked for it.',
    'Take your time. Real emergencies can survive a two-minute check.'
  ];

  const human = n => n < 1024 ? n + ' bytes' : n < 1048576 ? (n / 1024).toFixed(0) + ' KB' : (n / 1048576).toFixed(1) + ' MB';

  function checkFile(bytes, totalSize) {
    const b = bytes instanceof Uint8Array ? bytes : new Uint8Array(bytes || 0);
    if (!b.length) return { empty: true };
    const size = totalSize || b.length;
    // Zip files are read by zip-check.js, which only needs the list at the end of the file.
    const Zip = root.HeedZip || (typeof require === 'function' ? require('./zip-check.js') : null);
    if (Zip && Zip.isZip(b) && b.length >= size) return Zip.checkZip(b, size);
    const out = { empty: false, kind: 'unknown', format: '', facts: [], notes: [], clues: [], next: [], limits: LIMITS, tooBig: false };
    if (size > MAX_BYTES) { out.tooBig = true; out.notes.push('This file is too large to read in the page. Heed reads files up to 60 MB.'); return out; }
    const det = detect(b); out.kind = det.kind; out.format = det.format;
    if (det.kind === 'unknown') { out.notes.push('Heed can read JPEG, PNG and WebP pictures and WAV, MP3 and M4A sound files, and list what is inside a zip. This looks like something else.'); return out; }
    if (det.kind === 'photo') {
      if (det.unreadable) { out.facts.push(['Kind of file', det.format], ['Size', human(size)]); out.notes.push('Heed cannot read the details of ' + det.format + ' pictures yet. Try a JPEG, PNG or WebP copy.'); return out; }
      const info = { text: [] };
      try { if (det.format === 'JPEG') readJpeg(b, info); else if (det.format === 'PNG') readPng(b, info); else readWebp(b, info); } catch (e) { /* damaged file: describe what was read */ }
      const d = describePhoto(det.format, info, size);
      out.facts = d.facts; out.notes = d.notes; out.sensitive = !!(info.gps || info.serial);
      out.found = { gps: info.gps || null, aiLabel: !!info.aiLabel, credentials: !!info.credentials };
      return out;
    }
    const info = {};
    try { if (det.format === 'WAV') readWav(b, info); else if (det.format === 'MP3') readId3(b, info); else if (det.format === 'M4A' || det.format === 'MP4 audio') readMp4(b, info); } catch (e) { /* damaged file */ }
    const d = describeAudio(det.format, info, size);
    out.facts = d.facts; out.notes = d.notes; out.clues = CLUES.slice(); out.next = NEXT_AUDIO.slice();
    return out;
  }

  const api = { checkFile, detect, LIMITS, MAX_BYTES, CLUES };
  if (typeof module !== 'undefined') { module.exports = api; return; }
  root.HeedFile = api;
})(typeof window !== 'undefined' ? window : globalThis);
