/* Heed: turns the data read from a picture's content credentials (C2PA) into plain words.
   Pure logic, no dependencies. The reading itself is done by the c2pa-web library (MIT), loaded
   only on the web page and only when a picture carries credentials. See THIRD_PARTY_NOTICES.md.
   Heed describes what the credentials CLAIM. It never says a picture is real, fake or computer-made as a fact. */
(function (root) {
  'use strict';

  const LIMITS = 'Content credentials are claims made by whoever signed them. Heed checks that the signature is intact, but it has no list of trusted signers, so it cannot tell you whether to trust the signer. Credentials can also be removed from a picture, so a picture with none tells you nothing either way.';

  const ACTIONS = {
    'c2pa.created': 'made a new picture', 'c2pa.edited': 'edited it', 'c2pa.opened': 'opened an earlier picture',
    'c2pa.placed': 'added another picture into it', 'c2pa.cropped': 'cropped it', 'c2pa.resized': 'changed its size',
    'c2pa.color_adjustments': 'changed color or brightness', 'c2pa.filtered': 'applied a filter', 'c2pa.drawing': 'drew on it',
    'c2pa.converted': 'saved it in another format', 'c2pa.transcoded': 'saved it in another format', 'c2pa.published': 'published it',
    'c2pa.repackaged': 'repackaged it', 'c2pa.redacted': 'hid some details', 'c2pa.orientation': 'turned it',
    'c2pa.produced': 'produced it', 'c2pa.removed': 'removed something from it', 'c2pa.watermarked': 'added a watermark'
  };
  const MISMATCH = /mismatch|invalid|malformed|missing|failure|tamper|notvalid/i;

  const clean = (v, n) => String(v == null ? '' : v).replace(/[\u0000-\u001f\u007f-\u009f\u202a-\u202e\u2066-\u2069]/g, ' ').replace(/\s+/g, ' ').trim().slice(0, n || 120);
  const list = x => Array.isArray(x) ? x : [];

  function describe(store) {
    const out = { present: false, facts: [], notes: [], aiLabel: false, problems: [], limits: LIMITS };
    const manifests = store && store.manifests;
    const activeKey = store && typeof store.active_manifest === 'string' ? store.active_manifest : '';
    const m = manifests && activeKey && Object.prototype.hasOwnProperty.call(manifests, activeKey) ? manifests[activeKey] : null;
    if (!m) { out.notes.push('No readable content credentials were found in this picture.'); return out; }
    out.present = true;

    const gens = list(m.claim_generator_info).map(g => clean(g && g.name, 60) + (g && g.version ? ' ' + clean(g.version, 20) : '')).filter(Boolean);
    const made = gens.length ? gens.slice(0, 2).join(', ') : clean(m.claim_generator, 80);
    if (made) out.facts.push(['Made with', made]);
    const sig = m.signature_info || {};
    const who = clean(sig.common_name || sig.issuer, 80);
    if (who) out.facts.push(['Signed by', who + (sig.issuer && sig.common_name && sig.issuer !== sig.common_name ? ' (issued by ' + clean(sig.issuer, 60) + ')' : '')]);
    if (sig.time) out.facts.push(['Signed on', clean(sig.time, 40).replace('T', ' ').replace(/\+00:00$|Z$/, ' UTC')]);

    const authors = [];
    const done = [];
    for (const a of list(m.assertions)) {
      const d = a && a.data;
      if (a && /CreativeWork/.test(a.label || '') && d) for (const p of list(d.author)) if (p && p.name) authors.push(clean(p.name, 60));
      if (a && /^c2pa\.actions/.test(a.label || '') && d) for (const act of list(d.actions)) {
        if (!act) continue;
        const key = String(act.action || '');
        const label = Object.prototype.hasOwnProperty.call(ACTIONS, key) ? ACTIONS[key] : (key ? clean(key.replace(/^c2pa\./, '').replace(/_/g, ' '), 40) : '');
        if (label && !done.includes(label)) done.push(label);
        const src = String(act.digitalSourceType || (act.parameters && act.parameters.digitalSourceType) || '');
        if (/trainedAlgorithmicMedia|algorithmicMedia/i.test(src)) out.aiLabel = true;
      }
    }
    if (authors.length) out.facts.push(['Credited to', authors.slice(0, 3).join(', ')]);
    if (done.length) out.facts.push(['Changes listed', done.slice(0, 8).join('; ')]);
    const ing = list(m.ingredients).length;
    if (ing) out.facts.push(['Made from', ing === 1 ? 'one earlier picture' : ing + ' earlier pictures']);

    for (const s of list(store.validation_status)) {
      const code = String(s && s.code || '');
      if (!code || /untrusted/i.test(code)) continue;
      if (MISMATCH.test(code) || /expired|revoked/i.test(code)) out.problems.push(code);
    }
    if (out.problems.length) {
      out.notes.push('The signature check found a problem (' + clean(out.problems.slice(0, 3).join(', '), 140) + '). This can mean the picture or its details changed after they were signed. It is a reason to be more careful, not proof of anything.');
    } else {
      out.notes.push('The signature is intact: the picture matches what was signed. That does not mean what the credentials say is true.');
    }
    if (out.aiLabel) out.notes.push('The credentials say a computer program (AI) was used to make or change part of this picture. That is what the signer chose to state.');
    out.notes.push('Heed has no list of trusted signers, so it can’t say whether to trust whoever signed this.');
    return out;
  }

  const api = { describe, LIMITS };
  if (typeof module !== 'undefined' && module.exports) module.exports = api; else root.HeedCredentials = api;
})(typeof window !== 'undefined' ? window : globalThis);
