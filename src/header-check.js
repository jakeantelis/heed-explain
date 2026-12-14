/* Heed: reads the technical details at the top of an email ("show original" / "view source") and points out
   what is worth a second look, in plain words. Pure logic, no dependencies, nothing is sent anywhere.
   It describes what the headers say. It cannot tell whether the email is genuine. */
(function (root) {
  'use strict';
  const LIMITS = 'Heed reads what the headers say. Headers can be forged, and a message can pass every check and still be misleading, because people who want to mislead can set up their own domains that pass. If it finds nothing, that does not mean the email is genuine. If it finds something, that does not prove it is a scam. Check by contacting the company or person using a contact you already have.';

  // Pure JS base64 -> UTF-8 decoder (works identically in browsers, Node, and Mac JavaScriptCore without atob/Buffer).
  const B64 = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/';
  function decodeB64(input, maxBytes) {
    const clean = String(input || '').replace(/[^A-Za-z0-9+/=]/g, '').slice(0, (maxBytes || 24000) * 2);
    const bytes = [];
    for (let i = 0; i + 3 < clean.length && bytes.length < (maxBytes || 24000); i += 4) {
      const a = B64.indexOf(clean[i]), b = B64.indexOf(clean[i + 1]);
      const c = clean[i + 2] === '=' ? -1 : B64.indexOf(clean[i + 2]);
      const d = clean[i + 3] === '=' ? -1 : B64.indexOf(clean[i + 3]);
      if (a < 0 || b < 0) break;
      bytes.push((a << 2) | (b >> 4));
      if (c >= 0) bytes.push(((b & 15) << 4) | (c >> 2));
      if (d >= 0) bytes.push(((c & 3) << 6) | d);
    }
    let pct = '';
    for (let i = 0; i < bytes.length; i++) pct += (bytes[i] < 16 ? '%0' : '%') + bytes[i].toString(16);
    try { return decodeURIComponent(pct); } catch (e) {
      let s = ''; for (let i = 0; i < bytes.length; i++) s += String.fromCharCode(bytes[i]); return s;
    }
  }
  function decodeRFC2047(s) {
    return String(s || '').replace(/=\?([^?]{1,40})\?([bqBQ])\?([^?\s]{1,400})\?=/g, (_, cs, enc, val) => {
      if (enc.toUpperCase() === 'B') return decodeB64(val, 400);
      const qp = val.replace(/_/g, ' ').replace(/=([0-9A-Fa-f]{2})/g, '%$1');
      try { return decodeURIComponent(qp); } catch (e) { return val.replace(/_/g, ' '); }
    });
  }

  function parse(text) {
    const lines = String(text || '').slice(0, 200000).replace(/\r/g, '').split('\n');
    const h = Object.create(null);
    let cur = '', headerCount = 0;
    for (const line of lines) {
      if (/^\s*$/.test(line)) { if (headerCount) break; else continue; }
      if (/^[ \t]/.test(line) && cur && h[cur] && h[cur].length) {
        const last = h[cur].length - 1;
        if (h[cur][last].length < 4000) h[cur][last] += ' ' + line.trim();
        continue;
      }
      const m = /^([A-Za-z][A-Za-z0-9-]{1,40}):\s?(.*)$/.exec(line);
      if (m) {
        cur = m[1].toLowerCase();
        if (!h[cur]) {
          if (headerCount >= 200) { cur = ''; continue; }
          h[cur] = [];
          headerCount++;
        }
        if (h[cur].length < 20) h[cur].push(m[2].trim().slice(0, 4000));
      } else { cur = ''; }
    }
    // Real header values are short. Long ones are cut so the address patterns below cannot stall on them.
    for (const k of Object.keys(h)) h[k] = h[k].slice(0, 20).map(v => decodeRFC2047(v.slice(0, 2000)));
    return h;
  }
  function looksLikeHeaders(text) {
    const t = String(text); if (t.length < 40) return false;
    const h = parse(t); const n = Object.keys(h).length;
    return n >= 3 && ['received', 'return-path', 'authentication-results', 'received-spf', 'dkim-signature', 'message-id', 'reply-to', 'arc-authentication-results'].some(k => h[k]);
  }
  const addrOf = v => { const m = /<([^<>\s]+@[^<>\s]+)>/.exec(v || '') || /([^\s<>"',;]+@[^\s<>"',;]+)/.exec(v || ''); return m ? m[1].toLowerCase() : ''; };
  const nameOf = v => { const m = /^\s*"?([^"<]*?)"?\s*</.exec(v || ''); return m ? m[1].trim() : ''; };
  const domOf = a => a.includes('@') ? a.slice(a.lastIndexOf('@') + 1).replace(/[>\s]/g, '') : '';
  const clip = (s, n) => String(s).replace(/[\u0000-\u001f\u200b-\u200f\u202a-\u202e\u2066-\u2069\ufeff]/g, ' ').slice(0, n);
  const resultOf = (text, key) => { const m = new RegExp('\\b' + key + '=([a-z]+)', 'i').exec(text || ''); return m ? m[1].toLowerCase() : ''; };

  function checkHeaders(text, lookalike) {
    const t = String(text || '').slice(0, 200000); if (!t.trim()) return { empty: true };
    const h = parse(t);
    if (!Object.keys(h).length) return { empty: true };
    const first = k => (h[k] && h[k][0]) || '';
    const out = { empty: false, facts: [], notes: [], flagged: 0, limits: LIMITS };
    const from = first('from'), fa = addrOf(from), fd = domOf(fa), fn = nameOf(from);
    if (from) out.facts.push(['From', clip(from, 120)]);
    if (first('subject')) out.facts.push(['Subject', clip(first('subject'), 100)]);
    const rt = addrOf(first('return-path')), rd = domOf(rt);
    const rp = addrOf(first('reply-to')), rpd = domOf(rp);
    if (first('reply-to')) out.facts.push(['Replies go to', clip(first('reply-to'), 120)]);
    if (first('return-path')) out.facts.push(['Bounces go to', clip(first('return-path'), 120)]);
    const hops = (h.received || []).length; if (hops) out.facts.push(['Passed through', hops + (hops === 1 ? ' mail server' : ' mail servers')]);
    const note = (s, flag) => { out.notes.push(s); if (flag) out.flagged++; };

    const FREE_MAIL = new Set(['gmail.com', 'googlemail.com', 'yahoo.com', 'outlook.com', 'hotmail.com', 'live.com', 'aol.com', 'icloud.com', 'me.com', 'proton.me', 'protonmail.com', 'gmx.com', 'mail.com']);
    if (fd && rpd && fd !== rpd && !rpd.endsWith('.' + fd) && !fd.endsWith('.' + rpd)) {
      if (!FREE_MAIL.has(fd) && FREE_MAIL.has(rpd)) {
        note('Replies would go to a free webmail address (' + rp + ') even though the message came from ' + fd + ' — a common pattern in invoice and boss impersonation.', true);
      } else {
        note('Replies would go to a different address (' + rp + ') than the one it came from (' + fa + '). Some real services do this, and it is also a way to collect replies somewhere else.', true);
      }
    }
    if (fn && /[\w-]+\.[a-z]{2,}|@/i.test(fn)) {
      const shown = (/[\w.+-]+@[\w.-]+|[\w-]+(?:\.[\w-]+)+/.exec(fn) || [''])[0].toLowerCase();
      const shownDom = shown.replace(/^.*@/, '');
      const sameDom = fd === shownDom || fd.endsWith('.' + shownDom) || shownDom.endsWith('.' + fd);
      if (shownDom && fd && !sameDom) note('The name shown (“' + clip(fn, 60) + '”) looks like an address or website, but the message was sent from ' + fd + '.', true);
    }
    if (fd && rd && fd !== rd && !rd.endsWith('.' + fd) && !fd.endsWith('.' + rd)) note('The technical sending address (' + rd + ') is a different domain from the visible one (' + fd + '). This is common for newsletters and sending services, so on its own it means little.', false);
    const auth = (h['authentication-results'] || []).join(' ') + ' ' + (first('received-spf'));
    const recSpf = /^\s*(pass|fail|softfail|neutral|none|permerror|temperror)\b/i.exec(first('received-spf'));
    for (const [k, label, bad] of [['spf', 'SPF (is the sending server allowed to send for this domain?)', 'The server that sent this is not one the domain lists as allowed.'], ['dkim', 'DKIM (is the message signed and unchanged?)', 'The message’s signature is missing or did not match.'], ['dmarc', 'DMARC (does the domain’s own policy agree?)', 'The domain’s own policy was not met.']]) {
      const r = resultOf(auth, k) || (k === 'spf' && recSpf ? recSpf[1].toLowerCase() : ''); if (!r) continue;
      out.facts.push([k.toUpperCase(), r]);
      if (['fail', 'softfail', 'permerror', 'temperror'].includes(r)) note(label + ': ' + r + '. ' + bad, true);
      else if (['none', 'neutral'].includes(r)) note(label + ': ' + r + '. There was nothing to check against.', false);
    }
    if (!/\b(spf|dkim|dmarc)=/i.test(auth) && !recSpf) note('No results from the sender checks (SPF, DKIM, DMARC) were found in these details. They may have been left out when copying.', false);
    else if (!out.notes.some(n => /: (fail|softfail|permerror|temperror|none|neutral)\b/.test(n))) note('The sender checks passed. That only shows the message was not forged to look like it came from that domain.', false);
    if (fd && typeof lookalike === 'function') { try { const l = lookalike(fd); if (l && l.flagged) note('The sending domain ' + (l.site ? '(really ' + l.site + ') ' : '') + 'is worth a second look: ' + l.notes.join(' '), true); } catch (e) {} }
    if (rpd && rpd !== fd && typeof lookalike === 'function') { try { const l = lookalike(rpd); if (l && l.flagged) note('The reply-to domain ' + (l.site ? '(really ' + l.site + ') ' : '') + 'is worth a second look: ' + l.notes.join(' '), true); } catch (e) {} }
    return out;
  }

  // Extracts the Subject and readable text/links from the body of a full email (.eml / Show Original),
  // decoding base64 text/plain and text/html MIME parts while skipping binary attachments.
  function extractBody(text) {
    const raw = String(text || '').slice(0, 200000).replace(/\r\n?/g, '\n');
    const sep = raw.indexOf('\n\n');
    const h = parse(raw);
    const subj = (h.subject && h.subject[0]) ? h.subject[0].trim() : '';
    let body = sep >= 0 ? raw.slice(sep + 2, sep + 60002).trim() : '';
    const cleanMarkup = s => s
      .replace(/=\n/g, '')
      .replace(/=3D/gi, '=')
      .replace(/<a\b[^>]{0,400}\bhref\s*=\s*["']([^"']{1,500})["'][^>]{0,400}>/gi, ' $1 ')
      .replace(/<[^>]{1,400}>/g, ' ')
      .replace(/&nbsp;/gi, ' ').replace(/&amp;/gi, '&').replace(/&lt;/gi, '<').replace(/&gt;/gi, '>').replace(/&quot;/gi, '"').replace(/&#39;/g, "'")
      .replace(/[ \t]{2,}/g, ' ')
      .trim();
    if (body) {
      const topCT = (h['content-type'] && h['content-type'][0]) || '';
      const topCTE = (h['content-transfer-encoding'] && h['content-transfer-encoding'][0]) || '';
      const bMatch = /boundary\s*=\s*"?([^";\s]+)"?/i.exec(topCT);
      if (bMatch) {
        const chunks = body.split('--' + bMatch[1]).slice(1, 12);
        const decodedParts = [];
        for (const ch of chunks) {
          const pSep = ch.indexOf('\n\n'); if (pSep < 0) continue;
          const pHead = ch.slice(0, pSep), pBody = ch.slice(pSep + 2).trim();
          if (!/content-type:\s*text\/(plain|html)/i.test(pHead)) continue;
          if (/content-disposition:\s*attachment/i.test(pHead)) continue;
          const isB64 = /content-transfer-encoding:\s*base64/i.test(pHead);
          const txt = isB64 ? decodeB64(pBody, 16000) : pBody.slice(0, 20000);
          const cleaned = cleanMarkup(txt);
          if (cleaned) decodedParts.push(cleaned);
        }
        body = decodedParts.join('\n');
      } else if (/base64/i.test(topCTE) && (!topCT || /text\/(plain|html)/i.test(topCT))) {
        body = cleanMarkup(decodeB64(body, 16000));
      } else {
        const lines = body.split('\n').filter(l => {
          const s = l.trim();
          if (/^--[A-Za-z0-9'()+_,-./:=? ]{4,80}(--)?$/.test(s)) return false;
          if (/^(content-(type|transfer-encoding|disposition|id)|mime-version):/i.test(s)) return false;
          if (s.length >= 60 && /^[A-Za-z0-9+/=]+$/.test(s)) return false;
          return true;
        });
        body = cleanMarkup(lines.join('\n'));
      }
    }
    const parts = [];
    if (subj) parts.push(subj);
    if (body) parts.push(body);
    return parts.join('\n').slice(0, 5000);
  }

  const api = { checkHeaders, looksLikeHeaders, parse, extractBody, LIMITS };
  if (typeof module !== 'undefined' && module.exports) module.exports = api; else root.HeedHeaders = api;
})(typeof window !== 'undefined' ? window : globalThis);
