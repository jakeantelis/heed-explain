// Spots letters from other alphabets that look like ordinary ones, using Unicode's confusables data
// (src/data/confusables-data.js). Reads text only. Nothing is fetched, sent or saved.
(function (root) {
  'use strict';
  const data = typeof module !== 'undefined' ? require('./data/confusables-data.js') : root.HeedConfusablesData;
  const map = new Map();
  for (const line of data.split('\n')) { const i = line.indexOf(':'); if (i > 0) map.set(parseInt(line.slice(0, i), 16), line.slice(i + 1)); }

  // Punycode (RFC 3492): turns "xn--pypal-4ve" back into the letters it stands for.
  function punyDecode(input) {
    const base = 36, tMin = 1, tMax = 26, skew = 38, damp = 700;
    const out = [];
    let n = 128, i = 0, bias = 72;
    let b = input.lastIndexOf('-');
    if (b < 0) b = 0;
    for (let j = 0; j < b; j++) { if (input.charCodeAt(j) >= 0x80) return null; out.push(input.charCodeAt(j)); }
    const digit = c => (c >= 48 && c <= 57 ? c - 22 : c >= 65 && c <= 90 ? c - 65 : c >= 97 && c <= 122 ? c - 97 : base);
    const adapt = (delta, count, first) => {
      delta = first ? Math.floor(delta / damp) : delta >> 1;
      delta += Math.floor(delta / count);
      let k = 0;
      while (delta > ((base - tMin) * tMax) >> 1) { delta = Math.floor(delta / (base - tMin)); k += base; }
      return k + Math.floor(((base - tMin + 1) * delta) / (delta + skew));
    };
    for (let idx = b > 0 ? b + 1 : 0; idx < input.length;) {
      const oldi = i;
      for (let w = 1, k = base; ; k += base) {
        if (idx >= input.length) return null;
        const d = digit(input.charCodeAt(idx++));
        if (d >= base) return null;
        i += d * w;
        const t = k <= bias ? tMin : k >= bias + tMax ? tMax : k - bias;
        if (d < t) break;
        w *= base - t;
      }
      const len = out.length + 1;
      bias = adapt(i - oldi, len, oldi === 0);
      n += Math.floor(i / len);
      i %= len;
      if (n > 0x10ffff) return null;
      out.splice(i++, 0, n);
    }
    return String.fromCodePoint(...out);
  }

  // "xn--pypal-4ve.example" -> the letters the address would show in a browser.
  function toUnicodeHost(host) {
    return host.split('.').map(label => {
      if (!/^xn--/i.test(label)) return label;
      try { return punyDecode(label.slice(4).toLowerCase()) || label; } catch (e) { return label; }
    }).join('.');
  }

  // Reads the text as plain letters where other alphabets imitate them.
  function skeleton(text) {
    let out = '', changed = 0, unknown = 0;
    for (const ch of String(text).toLowerCase()) {
      const cp = ch.codePointAt(0);
      if (cp < 0x80) { out += ch; continue; }
      const plain = map.get(cp);
      if (plain !== undefined) { out += plain; changed++; } else { out += ch; unknown++; }
    }
    return { text: out, changed, unknown };
  }

  const api = { toUnicodeHost, skeleton, punyDecode };
  if (typeof module !== 'undefined') { module.exports = api; return; }
  root.HeedLookalike = api;
})(typeof window !== 'undefined' ? window : globalThis);
