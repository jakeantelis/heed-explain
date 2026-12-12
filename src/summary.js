// Builds a short plain-text summary of a Heed result, for sharing with someone who can help.
// It lists what Heed noticed and the short phrases it matched. It never includes the full pasted text.
// Reads results only. Nothing is sent or saved.
(function (root) {
  'use strict';

  const CLOSING = 'Heed gives clues, not verdicts. It cannot tell you whether this is real or fake, and it gives no guarantee either way. Check another way: contact the company or person using a number or website you already have.';
  const safe = s => (/[^\x00-\x7f]/.test(s) ? 'a name with letters from other alphabets' : s);
  const clip = (s, n) => (s.length > n ? s.slice(0, n - 1) + '…' : s);

  function summarise(mode, found) {
    const lines = [];
    if (!found || found.empty) return '';
    if (mode === 'message') {
      lines.push('Heed noticed ' + (found.matches.length ? found.matches.length + (found.matches.length === 1 ? ' thing' : ' things') : 'nothing it knows') + ' in a message:');
      found.matches.forEach((m, i) => {
        const phrases = m.phrases.map(p => '“' + clip(p.text, 60) + '”').join(', ');
        lines.push((i + 1) + '. ' + m.label + ': ' + phrases + '. ' + m.note);
      });
      for (const l of found.links || []) lines.push('Link: ' + clip(l.text, 80) + (l.site ? ' (the website is really ' + safe(l.site) + ')' : '') + '. ' + l.notes.join(' '));
      for (const g of found.general || []) lines.push(g);
    } else if (mode === 'file') {
      // Notes only. The details inside a file (such as a place) are never copied.
      lines.push('Heed looked at a ' + (found.kind === 'audio' ? 'recording' : found.kind === 'photo' ? 'picture' : 'file') + (found.format ? ' (' + found.format + ')' : '') + ':');
      for (const n of found.notes) lines.push('- ' + n);
      for (const n of found.next || []) lines.push('- ' + n);
    } else if (mode === 'link') {
      lines.push('Heed looked at a link:');
      for (const l of found.links) lines.push('- ' + clip(l.text, 80) + (l.site ? ' (the website is really ' + safe(l.site) + ')' : '') + '. ' + l.notes.join(' '));
      if (!found.links.length) lines.push('Heed found no link in the text.');
    } else if (mode === 'number') {
      lines.push('Heed looked at a phone number:');
      for (const n of found.numbers) lines.push('- ' + clip(n.text, 30) + '. ' + n.notes.join(' '));
      if (!found.numbers.length) lines.push('Heed found no phone number in the text.');
    } else if (mode === 'headers') {
      lines.push('Heed looked at the details of an email:');
      for (const n of found.notes) lines.push('- ' + n);
    } else {
      lines.push('Heed looked at a Terminal command:');
      for (const s of found.steps) lines.push('- ' + clip(s.code, 80) + ': ' + s.notes.join(' '));
      for (const w of found.warnings) lines.push(w);
    }
    lines.push('', CLOSING, 'Made with Heed, by StillSentry (stillsentry.com).');
    return lines.join('\n');
  }

  const api = { summarise, CLOSING };
  if (typeof module !== 'undefined') { module.exports = api; return; }
  root.HeedSummary = api;
})(typeof window !== 'undefined' ? window : globalThis);
