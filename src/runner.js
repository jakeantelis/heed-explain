// One entry point for every place that runs Heed (Mac app, other apps). Takes text, returns a plain view of what to show.
// Reads only. Nothing is run, sent or saved.
(function (root) {
  'use strict';
  const need = (name, file) => root[name] || (typeof require === 'function' ? require(file) : null);
  const Message = need('HeedMessage', './message-check.js'), Link = need('HeedLink', './link-check.js');
  const Command = need('PasteCheck', './paste-check.js'), Summary = need('HeedSummary', './summary.js');
  const safe = s => (/[^\x00-\x7f]/.test(s) ? 'a name with letters from other alphabets' : s);
  const plural = (n, one, many) => (n === 1 ? one : many);

  function detect(text) {
    const t = String(text).trim();
    if (/^(?:https?:\/\/|www\.)\S+$/i.test(t)) return 'link';
    if (/^\s*(sudo\s+)?(curl|wget|bash|sh|zsh|brew|npm|npx|pip3?|git|echo|eval|python3?|osascript|xattr|chmod|rm|sed|cat|ls|cd|tar|unzip)\b/.test(t) && /[|;&$`]|\s-{1,2}\w/.test(t)) return 'command';
    return 'message';
  }

  function run(text, forced) {
    const mode = forced || detect(text);
    const found = mode === 'command' ? Command.explain(text) : mode === 'link' ? Link.checkLink(text) : Message.checkMessage(text);
    if (found.empty) return { empty: true, mode };
    const blocks = []; let headline = '';
    if (mode === 'message') {
      found.matches.sort((x, y) => Math.min(...x.phrases.map(p => p.start)) - Math.min(...y.phrases.map(p => p.start)));
      found.matches.forEach((m, i) => blocks.push({ title: (i + 1) + '. ' + m.label, body: m.note, learn: m.learn, phrases: m.phrases.map(p => p.text) }));
      for (const l of found.links) blocks.push({ title: l.text, body: (l.site ? 'The website is really ' + safe(l.site) + '. ' : '') + l.notes.join(' ') });
      for (const g of found.general) blocks.push({ title: 'Also', body: g });
      const n = found.matches.length;
      headline = n ? (n === 1 ? 'One thing worth a second look' : n + ' things worth a second look') : 'Nothing it knows. That doesn’t mean it’s genuine.';
    } else if (mode === 'link') {
      for (const l of found.links) blocks.push({ title: l.text, body: (l.site ? 'The website is really ' + safe(l.site) + '. ' : '') + l.notes.join(' ') });
      const flagged = found.links.filter(l => l.flagged).length;
      headline = flagged ? flagged + plural(flagged, ' thing to notice about this link', ' things to notice about these links') : 'No strong pattern it knows. That doesn’t mean it’s all right to open.';
      if (!found.links.length) { headline = 'Heed found no link in that text.'; }
    } else {
      for (const s of found.steps) blocks.push({ title: s.code, body: s.notes.join(' ') });
      for (const w of found.warnings) blocks.push({ title: 'Be careful', body: w });
      headline = found.warnings.length ? found.warnings.length + plural(found.warnings.length, ' thing to be careful about', ' things to be careful about') : 'No pattern it knows. That doesn’t mean it’s all right to run.';
    }
    return { empty: false, mode, headline, blocks, limits: found.limits, summary: Summary.summarise(mode, found) };
  }

  const api = { run, detect };
  if (typeof module !== 'undefined') { module.exports = api; return; }
  root.HeedRun = api;
})(typeof window !== 'undefined' ? window : globalThis);
