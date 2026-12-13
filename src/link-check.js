// Heed link check: says in plain words where a link really goes.
// It only reads the text. Nothing is opened, sent or saved, and it never calls a link all right.
(function (root) {
  'use strict';

  const LIMIT = 5000;
  const Psl = typeof module !== 'undefined' ? require('./psl.js') : root.HeedPsl;
  const Lookalike = typeof module !== 'undefined' ? require('./lookalike.js') : root.HeedLookalike;
  const SHORTENERS = new Set(['bit.ly', 't.co', 'tinyurl.com', 'goo.gl', 'ow.ly', 'is.gd', 'buff.ly', 'cutt.ly', 'tiny.cc', 'shorturl.at', 'rb.gy', 't.ly', 'lnkd.in', 'rebrand.ly', 'qrco.de', 'me-qr.com', 'short.gy', 's.id', 'bl.ink', 'bit.do', 'v.gd', 'clck.ru', 'dub.sh', 'l.ead.me']);
  const LIMITS = 'This describes the text of the link. It cannot tell you whether a link is real or fake, and it gives no guarantee either way. Heed never opens the link, so it cannot see where it really leads. Finding nothing does not mean it is all right, and finding something does not prove it is a trap. If a message told you to click it, you can go to the company’s own website by typing the address yourself.';

  const SHORTENER_RE = [...SHORTENERS].map(d => d.replace(/\./g, '\\.')).join('|');
  const URL_PATTERN = new RegExp('\\b(?:https?:\\/\\/|www\\.)[^\\s"\'<>\\)\\]]+|\\b(?:' + SHORTENER_RE + ')\\/[^\\s"\'<>\\)\\]]+|\\b(?:javascript|data|file|vbscript):[^\\s"\'<>]+', 'gi');
  const BARE_PATTERN = /[a-z0-9](?:[a-z0-9-]*[a-z0-9])?(?:\.[a-z0-9](?:[a-z0-9-]*[a-z0-9])?)*\.[a-z]{2,24}\/[^\s"'<>)\]]*/gi;
  const isNumericHost = h => /^(?:\d{1,3}(?:\.\d{1,3}){3}|\d+|0x[0-9a-f]+|\[[0-9a-f:]+\])$/i.test(h);
  const RESERVED = new Set(['example', 'test', 'invalid', 'localhost']);
  const trimEnd = s => s.replace(/[.,;:!?]+$/, '');
  const clip = (s, n) => (s.length > n ? s.slice(0, n - 1) + '…' : s);

  const realSite = host => Psl.registrableDomain(host);

  // Uses the browser's own URL reader when there is one. Elsewhere (for example inside the Mac app) a small reader gives the same fields.
  function parseUrl(full) {
    if (typeof URL === 'function') return new URL(full);
    // Browsers treat a backslash like a slash, so this must too: otherwise "site\@bank" would read as the bank.
    const m = /^https?:\/\/([^/?#]*)/i.exec(full.replace(/\\/g, '/'));
    if (!m) throw new Error('not a web address');
    let auth = m[1], username = '', password = '';
    const at = auth.lastIndexOf('@');
    if (at >= 0) { const cred = auth.slice(0, at).split(':'); username = cred[0]; password = cred.slice(1).join(':'); auth = auth.slice(at + 1); }
    let hostname = '', port = '';
    if (auth.startsWith('[')) {
      const end = auth.indexOf(']');
      if (end < 0) throw new Error('not a web address');
      hostname = auth.slice(0, end + 1).toLowerCase();
      const rest = auth.slice(end + 1);
      if (rest && !/^:\d*$/.test(rest)) throw new Error('not a web address');
      port = rest ? rest.slice(1) : '';
    } else {
      const pm = /^(.*?)(?::(\d*))?$/.exec(auth);
      hostname = pm[1].toLowerCase(); port = pm[2] || '';
    }
    if (!hostname || /[\s<>\\^|{}]/.test(hostname)) throw new Error('not a web address');
    return { hostname, username, password, port };
  }

  function checkOne(raw) {
    const text = trimEnd(raw);
    const item = { text: clip(text, 160), host: '', site: '', notes: [], flagged: false };
    const lower = text.toLowerCase();
    const scheme = /^([a-z][a-z0-9+.-]*):/i.exec(text);
    if (scheme && !/^https?$/i.test(scheme[1])) {
      item.notes.push('This is not a normal web address. The start (“' + scheme[1].toLowerCase() + ':”) tells the browser to do something else, so it is not simply a page to visit.');
      item.flagged = true;
      return item;
    }
    let url;
    try { url = parseUrl(/^https?:\/\//i.test(text) ? text : 'https://' + text); } catch (e) { item.notes.push('Heed could not read this as a web address.'); item.flagged = true; return item; }
    const host = url.hostname.toLowerCase();
    item.host = host;
    item.site = realSite(host);
    const authority = text.replace(/^[a-z]+:\/\//i, '').split(/[/?#]/)[0];
    const numeric = isNumericHost(host);
    if (numeric) item.notes.push('It uses a bare number address instead of a named website. Real companies almost always use their name.');
    if (url.username || url.password || authority.includes('@')) item.notes.push('There is a name and an @ sign before the real address. Everything before the @ is ignored. The link actually goes to ' + host + '.');
    const shown = Lookalike.toUnicodeHost(host);
    if (/[^\x00-\x7f]/.test(shown)) {
      const plain = Lookalike.skeleton(shown);
      if (plain.changed && !/[^\x00-\x7f]/.test(plain.text)) { item.notes.push('Some letters in this address come from other alphabets and look like ordinary ones. Read as plain letters, it would say “' + plain.text + '”. A real company would use its own name.'); item.imitates = plain.text; }
      else item.notes.push('The address uses special characters from other alphabets. Some can look like ordinary letters, so it can look like a name you know when it is not.');
    }
    if (/^http:\/\//i.test(text)) item.notes.push('It uses an unprotected web address (http), which others on the way can alter.');
    if (SHORTENERS.has(host)) item.notes.push('This is a shortened link. It hides where it goes, and Heed cannot tell where.');
    if (url.port && !['80', '443'].includes(url.port)) item.notes.push('It uses an unusual connection number (' + url.port + '), which ordinary websites rarely do.');
    const front = item.site !== host && !numeric ? host.slice(0, host.length - item.site.length - 1).split('.') : [];
    if (front.some(l => ['com', 'net', 'org', 'gov', 'edu', 'co', 'io'].includes(l)) || front.length >= 3) { item.notes.push('The start of this address looks like a well-known website, but it is only a name placed in front. The real website is ' + item.site + '.'); item.lookalike = true; }
    if (item.site !== host && !item.lookalike && !SHORTENERS.has(host) && !numeric) item.notes.push('The website really belongs to ' + item.site + '. Everything in front of that is just a name its owner picked, and it can say anything, even the name of a company you know.');
    if (/[\u0000-\u0008\u000b-\u001f\u007f-\u009f\u00ad\u200b-\u200f\u202a-\u202e\u2060-\u2064\u2066-\u2069\ufeff]/.test(raw)) item.notes.push('It contains invisible or control characters, which can make it read differently from how it looks.');
    item.flagged = item.notes.length > 0 && item.notes.some(n => !n.startsWith('The website really belongs'));
    if (!item.notes.length) item.notes.push('Heed did not spot a pattern it knows. That does not mean the link is all right to open.');
    return item;
  }

  function extract(text) {
    const found = [];
    for (const m of text.matchAll(URL_PATTERN)) found.push({ text: trimEnd(m[0]), start: m.index, end: m.index + trimEnd(m[0]).length });
    // Addresses written without https:// or www, such as "usps-help.example.com/pay". Needs a real ending (com, net, ...) and a slash, so file names and sentences are left alone.
    const taken = found.map(f => [f.start, f.end]);
    for (const m of text.matchAll(BARE_PATTERN)) {
      const t = trimEnd(m[0]), host = t.split(/[/?#]/)[0].toLowerCase();
      if (taken.some(([s, e]) => m.index < e && m.index + t.length > s)) continue;
      if (m.index > 0 && /[@\w.-]/.test(text[m.index - 1])) continue;
      if (!(Psl.isTld(host.split('.').pop()) || RESERVED.has(host.split('.').pop()))) continue;
      found.push({ text: t, start: m.index, end: m.index + t.length });
    }
    found.sort((a, b) => a.start - b.start);
    return found;
  }

  function checkLink(input) {
    const result = { empty: false, truncated: false, links: [], limits: LIMITS };
    let text = String(input == null ? '' : input).trim();
    if (!text) { result.empty = true; return result; }
    if (text.length > LIMIT) { text = text.slice(0, LIMIT); result.truncated = true; }
    let found = extract(text).map(f => f.text);
    if (!found.length && !/\s/.test(text) && text.includes('.')) found = [text];
    const seen = new Set();
    for (const f of found) { if (seen.has(f) || result.links.length >= 10) continue; seen.add(f); result.links.push(checkOne(f)); }
    return result;
  }

  const isShortener = host => SHORTENERS.has(String(host || '').toLowerCase());
  const api = { checkLink, extract, isShortener, LIMIT, LIMITS };
  if (typeof module !== 'undefined') { module.exports = api; return; }
  root.HeedLink = api;
})(typeof window !== 'undefined' ? window : globalThis);
