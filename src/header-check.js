/* Heed: reads the technical details at the top of an email ("show original" / "view source") and points out
   what is worth a second look, in plain words. Pure logic, no dependencies, nothing is sent anywhere.
   It describes what the headers say. It cannot tell whether the email is genuine. */
(function (root) {
  'use strict';
  const LIMITS = 'Heed reads what the headers say. Headers can be forged, and a message can pass every check and still be misleading, because people who want to mislead can set up their own domains that pass. If it finds nothing, that does not mean the email is genuine. If it finds something, that does not prove it is a scam. Check by contacting the company or person using a contact you already have.';

  function parse(text) {
    const lines = String(text).replace(/\r/g, '').split('\n'); const h = {}; let cur = '';
    for (const line of lines) {
      if (/^\s*$/.test(line)) { if (Object.keys(h).length) break; else continue; }
      if (/^[ \t]/.test(line) && cur) { h[cur][h[cur].length - 1] += ' ' + line.trim(); continue; }
      const m = /^([A-Za-z][A-Za-z0-9-]{1,40}):\s?(.*)$/.exec(line);
      if (m) { cur = m[1].toLowerCase(); (h[cur] = h[cur] || []).push(m[2].trim()); } else { cur = ''; }
    }
    // Real header values are short. Long ones are cut so the address patterns below cannot stall on them.
    for (const k of Object.keys(h)) h[k] = h[k].slice(0, 20).map(v => v.slice(0, 2000));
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

    if (fd && rpd && fd !== rpd && !rpd.endsWith('.' + fd) && !fd.endsWith('.' + rpd)) note('Replies would go to a different address (' + rp + ') than the one it came from (' + fa + '). Some real services do this, and it is also a way to collect replies somewhere else.', true);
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
    return out;
  }

  // Extracts the Subject and readable text/links from the body of a full email (.eml / Show Original), skipping base64 blobs.
  function extractBody(text) {
    const raw = String(text || '').slice(0, 200000).replace(/\r\n?/g, '\n');
    const sep = raw.indexOf('\n\n');
    const h = parse(raw);
    const subj = (h.subject && h.subject[0]) ? h.subject[0].trim() : '';
    let body = sep >= 0 ? raw.slice(sep + 2, sep + 40002).trim() : '';
    if (body) {
      const lines = body.split('\n').filter(l => {
        const s = l.trim();
        if (/^--[A-Za-z0-9'()+_,-./:=? ]{4,80}(--)?$/.test(s)) return false;
        if (/^(content-(type|transfer-encoding|disposition|id)|mime-version):/i.test(s)) return false;
        if (s.length >= 60 && /^[A-Za-z0-9+/=]+$/.test(s)) return false;
        return true;
      });
      body = lines.join('\n')
        .replace(/=\n/g, '')
        .replace(/=3D/gi, '=')
        .replace(/<a\b[^>]{0,400}\bhref\s*=\s*["']([^"']{1,500})["'][^>]{0,400}>/gi, ' $1 ')
        .replace(/<[^>]{1,400}>/g, ' ')
        .replace(/&nbsp;/gi, ' ').replace(/&amp;/gi, '&').replace(/&lt;/gi, '<').replace(/&gt;/gi, '>').replace(/&quot;/gi, '"').replace(/&#39;/g, "'")
        .replace(/[ \t]{2,}/g, ' ')
        .trim();
    }
    const parts = [];
    if (subj) parts.push(subj);
    if (body) parts.push(body);
    return parts.join('\n').slice(0, 5000);
  }

  const api = { checkHeaders, looksLikeHeaders, parse, extractBody, LIMITS };
  if (typeof module !== 'undefined' && module.exports) module.exports = api; else root.HeedHeaders = api;
})(typeof window !== 'undefined' ? window : globalThis);
