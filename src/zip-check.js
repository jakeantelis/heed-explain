// Lists the names inside a zip file and describes what to notice about them, in plain words.
// Reads only the list at the end of the file. Nothing is unpacked, opened, run, sent or saved.
// It never looks inside the packed files, and it gives no verdict.
(function (root) {
  'use strict';

  const LIMITS = 'This reads only the list of names inside the zip. It does not unpack it or look inside the files, so it cannot tell you whether anything in it is all right to open. Finding nothing in the names does not mean it is fine.';
  const TAIL = 4 * 1024 * 1024; // how much of the end of the file callers should hand over
  const MAX_ENTRIES = 20000, MANY = 2000, SHOWN = 4;

  const PROGRAM = 'exe|msi|bat|cmd|com|scr|pif|cpl|js|jse|vbs|vbe|wsf|wsh|lnk|hta|jar|ps1|psm1|reg|sh|command|tool|scpt|applescript|workflow|terminal|pkg|mpkg|dmg|iso|img|apk';
  const DOCUMENT = 'pdf|docx?|xlsx?|pptx?|odt|txt|rtf|csv|jpe?g|png|gif|heic|webp|mp3|mp4|m4a|mov|wav|zip|html?';
  const PROGRAM_END = new RegExp('\\.(' + PROGRAM + ')$', 'i');
  const DOUBLE = new RegExp('\\.(' + DOCUMENT + ')[\\s.]*\\.(' + PROGRAM + ')$', 'i');
  const PADDED = new RegExp('[\\s\\u00a0\\u2000-\\u200a\\u3000]{5,}\\.[a-z0-9]{1,12}$', 'i');
  const TURNS = /[\u202a-\u202e\u2066-\u2069]/;
  const HIDDEN = /[\u0000-\u001f\u007f-\u009f\u200b-\u200f\u202a-\u202e\u2060-\u2069\ufeff]/g;

  const u16 = (b, o) => b[o] | (b[o + 1] << 8);
  const u32 = (b, o) => (b[o] | (b[o + 1] << 8) | (b[o + 2] << 16) | (b[o + 3] << 24)) >>> 0;
  const human = n => n < 1024 ? n + ' bytes' : n < 1048576 ? (n / 1024).toFixed(0) + ' KB' : n < 1073741824 ? (n / 1048576).toFixed(1) + ' MB' : (n / 1073741824).toFixed(1) + ' GB';
  const clean = s => { const t = s.replace(HIDDEN, '').replace(/\s+/g, ' ').trim(); return t.length > 60 ? t.slice(0, 28) + '…' + t.slice(-28) : t; };

  // Names are read as UTF-8 when they are valid UTF-8, otherwise one byte per letter.
  // Written by hand because the Mac app's JavaScript engine has no TextDecoder.
  function decode(b, o, n, utf8) {
    let s = '';
    if (utf8) {
      let p = '';
      for (let i = o; i < o + n; i++) p += (b[i] < 16 ? '%0' : '%') + b[i].toString(16);
      try { return decodeURIComponent(p); } catch (e) { /* not valid text: fall through */ }
    }
    for (let i = o; i < o + n; i++) s += String.fromCharCode(b[i]);
    return s;
  }

  // Does this look like the start of a zip file?
  const isZip = b => b.length > 3 && b[0] === 0x50 && b[1] === 0x4b && ((b[2] === 3 && b[3] === 4) || (b[2] === 5 && b[3] === 6) || (b[2] === 7 && b[3] === 8));

  // The end record sits in the last 64 KB, followed only by its own comment.
  function findEnd(b) {
    let fallback = -1;
    for (let i = b.length - 22; i >= 0 && i >= b.length - 22 - 65535; i--) {
      if (b[i] !== 0x50 || b[i + 1] !== 0x4b || b[i + 2] !== 5 || b[i + 3] !== 6) continue;
      if (i + 22 + u16(b, i + 20) === b.length) return i;
      if (fallback < 0) fallback = i;
    }
    return fallback;
  }

  // Returns { entries, total, locked } or { error }.
  function readList(b) {
    const end = findEnd(b);
    if (end < 0) return { error: 'Heed could not find the list of names in this zip. The file may be cut off or damaged.' };
    const count = u16(b, end + 10), size = u32(b, end + 12), offset = u32(b, end + 16);
    const zip64 = (end >= 20 && u32(b, end - 20) === 0x07064b50) || count === 0xffff || size === 0xffffffff || offset === 0xffffffff;
    if (zip64) return { error: 'This zip uses the extra-large format, and Heed cannot read its list of names.' };
    let o = end - size;
    if (o < 0) return { error: 'The list of names in this zip is too long for Heed to read.' };
    const entries = []; let total = 0, seen = 0;
    while (o + 46 <= end && seen < MAX_ENTRIES && u32(b, o) === 0x02014b50) {
      const flags = u16(b, o + 8), unpacked = u32(b, o + 24), n = u16(b, o + 28), extra = u16(b, o + 30), comment = u16(b, o + 32);
      if (o + 46 + n > end) break;
      if (unpacked === 0xffffffff) return { error: 'This zip uses the extra-large format, and Heed cannot read its list of names.' };
      entries.push({ name: decode(b, o + 46, n, true), locked: !!(flags & 1) });
      total += unpacked; seen++;
      o += 46 + n + extra + comment;
    }
    if (!entries.length && (count || size)) return { error: 'The list of names in this zip is damaged, so Heed could not read it.' };
    return { entries, total, count: Math.max(count, entries.length), partial: entries.length < count };
  }

  const examples = list => {
    const names = []; for (const n of list) { const c = clean(n); if (c && !names.includes(c)) names.push(c); if (names.length === SHOWN) break; }
    return names.join(', ') + (list.length > names.length ? ' and ' + (list.length - names.length) + ' more' : '');
  };

  function checkZip(bytes, totalSize) {
    const b = bytes instanceof Uint8Array ? bytes : new Uint8Array(bytes || 0);
    const size = totalSize || b.length;
    const out = { empty: false, kind: 'zip', format: 'ZIP', readable: false, flagged: 0, facts: [['Kind of file', 'Zip file'], ['Size', human(size)]], notes: [], clues: [], next: [], limits: LIMITS, tooBig: false, headline: '' };
    const list = readList(b);
    if (list.error) {
      out.notes.push(list.error + ' That is not a sign of anything either way. If you did not expect this file, ask the sender through a number or app you already have.');
      out.headline = 'Heed couldn’t read the list inside this zip.';
      return out;
    }
    out.readable = true;

    const locked = [], programs = [], disguised = [], turned = [], climbing = [], apps = new Set(), files = [];
    let office = false, macros = false;
    for (const e of list.entries) {
      const name = e.name;
      const parts = name.split(/[\/\\]/);
      if (/^[\/\\]|^[a-z]:/i.test(name) || parts.includes('..')) climbing.push(name);
      if (parts[0] === '__MACOSX' || parts[parts.length - 1] === '.DS_Store') continue;
      if (name === '[Content_Types].xml') office = true;
      if (/(^|\/)vbaProject\.bin$/i.test(name)) macros = true;
      const appAt = parts.findIndex((p, i) => i < parts.length - 1 && /\.app$/i.test(p));
      if (appAt >= 0) apps.add(parts[appAt]);
      if (/[\/\\]$/.test(name)) continue;
      files.push(name);
      if (e.locked) locked.push(name);
      // Only the end of a name decides what it is. Keeping it short also keeps very long names quick to check.
      const base = parts[parts.length - 1], bare = base.replace(HIDDEN, '').replace(/\s{5,}/g, '     ').slice(-120).replace(/[\s.]+$/, '');
      if (TURNS.test(base)) turned.push(base);
      if (appAt >= 0) continue; // the app is described once, not file by file
      if (DOUBLE.test(bare) || (PADDED.test(bare) && PROGRAM_END.test(bare))) disguised.push(base);
      else if (PROGRAM_END.test(bare)) programs.push(base);
    }

    out.facts.push(['Files inside', String(files.length) + (list.partial ? ' read (the list is longer)' : '')]);
    out.facts.push(['Size once unpacked', human(list.total)]);
    if (office) { out.format = 'Office document'; out.facts[0][1] = 'Office document (built like a zip)'; }

    const flag = (label, names, note) => { out.flagged++; if (label) out.facts.push([label, examples(names)]); out.notes.push(note); };
    if (disguised.length) flag('Names made to look like something else', disguised, 'At least one name is made to look like a document or picture but ends like a program or script. The last ending is the one that counts.');
    if (turned.length) flag('Names with hidden characters', turned, 'At least one name holds hidden characters that change the order the letters appear in, so it can look like a different kind of file than it is.');
    if (programs.length) flag('Programs or scripts inside', programs, 'It holds programs or scripts. Opening one of those runs it. Only open it if you were expecting it and know what it is for.');
    if (apps.size) flag('Apps inside', [...apps], 'It holds an app. Opening an app lets it run on your computer. Be sure you know who made it and why you have it.');
    if (macros) flag('', [], 'This document holds macros, which are small programs inside a document. Do not turn them on unless you were expecting them.');
    if (locked.length) flag('Locked with a password', locked, 'Some or all of it is locked with a password, so nothing can look inside those files before you open them. A password sent along with the file is worth pausing over.');
    if (climbing.length) flag('Names that reach outside the folder', climbing, 'At least one name is written to land outside the folder you unpack into. Ordinary zip files do not do this.');
    if (list.total > 1073741824 && list.total > size * 100) flag('', [], 'It unpacks to far more than its size (' + human(list.total) + '). Unpacking it could fill up your storage.');
    if (list.count > MANY) flag('', [], 'It holds thousands of items, which is a lot to look through. Unpacking it can bury one file you would otherwise notice.');

    if (!out.flagged) out.notes.push('Heed did not spot a pattern it knows in the names. It did not look inside any of the files, so that does not mean they are all right to open.');
    if (files.length) out.facts.push([files.length > SHOWN ? 'Some of the names' : 'Names inside', examples(files)]);
    out.next = ['If you did not expect this file, do not open it. Ask the sender through a number or app you already have.'];
    out.headline = out.flagged ? (out.flagged === 1 ? 'One thing worth a second look' : out.flagged + ' things worth a second look') : 'Nothing stood out in the names. That doesn’t mean it’s all right to open.';
    return out;
  }

  // The Mac app hands the bytes over as one character per byte.
  function checkZipText(text, totalSize) {
    const b = new Uint8Array(text.length);
    for (let i = 0; i < text.length; i++) b[i] = text.charCodeAt(i) & 255;
    return checkZip(b, totalSize);
  }

  const api = { checkZip, checkZipText, isZip, TAIL, LIMITS };
  if (typeof module !== 'undefined') { module.exports = api; return; }
  root.HeedZip = api;
})(typeof window !== 'undefined' ? window : globalThis);
