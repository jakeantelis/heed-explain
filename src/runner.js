// One entry point for every place that runs Heed (Mac app, other apps). Takes text, returns a plain view of what to show.
// Reads only. Nothing is run, sent or saved.
(function (root) {
  'use strict';
  const need = (name, file) => root[name] || (typeof require === 'function' ? require(file) : null);
  const Message = need('HeedMessage', './message-check.js'), Link = need('HeedLink', './link-check.js');
  const Command = need('PasteCheck', './paste-check.js'), Summary = need('HeedSummary', './summary.js');
  const Phone = need('HeedPhone', './phone-check.js'), Headers = need('HeedHeaders', './header-check.js');
  const Guide = need('HeedGuide', './guide.js');
  const safe = s => (/[^\x00-\x7f]/.test(s) ? 'a name with letters from other alphabets' : s);
  const plural = (n, one, many) => (n === 1 ? one : many);

  function detect(text) {
    const t = String(text).replace(/\r\n/g, '\n').trim();
    if (Headers.looksLikeHeaders(t)) return 'headers';
    const digits = (t.match(/\d/g) || []).length;
    if (/^\+?[\d\s().\-]{7,24}$/.test(t) && digits >= 7 && digits <= 15) return 'number';
    if (/^(?:hxxps?:\/\/|https?:\/\/|www\.|applescript:)\S+$/i.test(t)) return 'link';
    if (/^\s*(sudo\s+)?(curl|wget|bash|sh|zsh|brew|npm|npx|pip3?|git|echo|eval|python3?|osascript|xattr|chmod|rm|sed|cat|ls|cd|tar|unzip)\b/.test(t) && /[|;&$`]|\s-{1,2}\w/.test(t)) return 'command';
    return 'message';
  }

  function run(text, forced) {
    const mode = forced || detect(text);
    const found = mode === 'command' ? Command.explain(text) : mode === 'link' ? Link.checkLink(text) : mode === 'number' ? Phone.checkNumber(text) : mode === 'headers' ? Headers.checkHeaders(text, d => { const x = Link.checkLink('https://' + d); return x.links && x.links[0]; }) : Message.checkMessage(text);
    if (found.empty) return { empty: true, mode };
    const blocks = []; let headline = '';
    if (mode === 'message') {
      found.matches.sort((x, y) => Math.min(...x.phrases.map(p => p.start)) - Math.min(...y.phrases.map(p => p.start)));
      found.matches.forEach((m, i) => blocks.push({ title: (i + 1) + '. ' + m.label, body: m.note, learn: m.learn, phrases: m.phrases.map(p => p.text) }));
      for (const l of found.links) blocks.push({ title: l.text, body: (l.wrappedSite ? '' : (l.site ? 'The website is really ' + safe(l.site) + '. ' : '')) + l.notes.join(' ') });
      for (const g of found.general) blocks.push({ title: 'Also', body: g });
      if (found.pattern) blocks.unshift({ title: 'Looks like: ' + found.pattern.name, body: found.pattern.how + ' Go to the source: ' + found.pattern.source + ' This is a best guess, not a verdict.' });
      const flaggedNums = Phone.findNumbers(text).filter(x => x.flagged);
      found.flaggedNumbers = flaggedNums;
      for (const num of flaggedNums) blocks.push({ title: 'The number ' + num.text, body: num.notes.join(' ') });
      const generalFlags = found.general.filter(g => !g.startsWith('Only the first '));
      const n = found.matches.length + found.links.filter(l => l.flagged).length + flaggedNums.length + generalFlags.length;
      if (Guide && (n >= 2 || found.links.some(l => l.devicePage) || found.matches.some(m => ['handoff', 'wallet', 'money', 'newbank', 'sendback', 'code', 'deposit', 'fee'].includes(m.id)))) blocks.push({ title: Guide.PAUSE.title, body: Guide.PAUSE.steps.join(' ') });
      headline = n ? (n === 1 ? 'One thing worth a second look' : n + ' things worth a second look') : 'Nothing stood out. That doesn’t mean it’s genuine.';
      if (!blocks.length) { // nothing to point at: say what would help, never that it is fine
        const words = text.trim().split(/\s+/).length;
        const short = (words <= 4 && !found.links.length && !/[0-9?!$]/.test(text)) || (words <= 2 && !found.links.length && !/[0-9!$]/.test(text)); // a name or a couple of words
        if (short) headline = 'I need a bit more to go on.';
        blocks.push(short ? { title: 'Paste the whole thing', body: 'A name or a few words don’t tell me much. Paste the full message, link or number and I’ll point out what to notice.' }
          : { title: 'What you can still do', body: 'If it asks for money, a code, a password or a click, check with the person or company using a number or website you already have.' });
      }
    } else if (mode === 'link') {
      for (const l of found.links) blocks.push({ title: l.text, body: (l.wrappedSite ? '' : (l.site ? 'The website is really ' + safe(l.site) + '. ' : '')) + l.notes.join(' ') });
      const flagged = found.links.filter(l => l.flagged).length;
      headline = flagged ? flagged + plural(flagged, ' thing to notice about this link', ' things to notice about these links') : 'Nothing stood out. That doesn’t mean it’s all right to open.';
      if (!found.links.length) { headline = 'Heed found no link in that text.'; }
    } else if (mode === 'number') {
      for (const n of found.numbers) blocks.push({ title: n.text, body: n.notes.join(' ') });
      const flagged = found.numbers.filter(n => n.flagged).length;
      headline = !found.numbers.length ? 'Heed found no phone number in that text.' : flagged ? (flagged === 1 ? 'One thing worth a second look' : flagged + ' things worth a second look') : 'Nothing stood out. That doesn’t mean it’s who it says.';
    } else if (mode === 'headers') {
      if (found.facts.length) blocks.push({ title: 'What the details say', body: found.facts.map(f => f[0] + ': ' + f[1]).join('. ') + '.' });
      for (const t of found.notes) blocks.push({ title: 'Note', body: t });
      let totalFlags = found.flagged;
      const bodyText = typeof Headers.extractBody === 'function' ? Headers.extractBody(text) : '';
      if (bodyText) {
        const msg = Message.checkMessage(bodyText);
        const bodyNums = Phone.findNumbers(bodyText).filter(x => x.flagged);
        const bodyGen = (msg.general || []).filter(g => !g.startsWith('Only the first '));
        const bodyFlags = (msg.matches || []).length + (msg.links || []).filter(l => l.flagged).length + bodyNums.length + bodyGen.length;
        if (bodyFlags > 0) {
          msg.matches.sort((x, y) => Math.min(...x.phrases.map(p => p.start)) - Math.min(...y.phrases.map(p => p.start)));
          if (msg.pattern) blocks.unshift({ title: 'Looks like: ' + msg.pattern.name, body: msg.pattern.how + ' Go to the source: ' + msg.pattern.source + ' This is a best guess, not a verdict.' });
          msg.matches.forEach((m, i) => blocks.push({ title: (i + 1) + '. ' + m.label, body: m.note, learn: m.learn, phrases: m.phrases.map(p => p.text) }));
          for (const l of msg.links) blocks.push({ title: l.text, body: (l.wrappedSite ? '' : (l.site ? 'The website is really ' + safe(l.site) + '. ' : '')) + l.notes.join(' ') });
          for (const g of bodyGen) blocks.push({ title: 'Also', body: g });
          for (const num of bodyNums) blocks.push({ title: 'The number ' + num.text, body: num.notes.join(' ') });
          if (Guide && (bodyFlags >= 2 || msg.links.some(l => l.devicePage) || msg.matches.some(m => ['handoff', 'wallet', 'money', 'newbank', 'sendback', 'code', 'deposit', 'fee'].includes(m.id)))) blocks.push({ title: Guide.PAUSE.title, body: Guide.PAUSE.steps.join(' ') });
          found.bodySummary = msg;
          found.bodySummary.flaggedNumbers = bodyNums;
          totalFlags += bodyFlags;
        }
      }
      headline = totalFlags ? (totalFlags === 1 ? 'One thing worth a second look' : totalFlags + ' things worth a second look') : 'Nothing stood out. That doesn’t mean it’s genuine.';
    } else {
      for (const s of found.steps) blocks.push({ title: s.code, body: s.notes.join(' ') });
      for (const w of found.warnings) blocks.push({ title: 'Be careful', body: w });
      headline = found.warnings.length ? found.warnings.length + plural(found.warnings.length, ' thing to be careful about', ' things to be careful about') : 'Nothing stood out. That doesn’t mean it’s all right to run.';
    }
    return { empty: false, mode, headline, blocks, limits: found.limits, summary: Summary.summarize(mode, found) };
  }

  const api = { run, detect };
  if (typeof module !== 'undefined') { module.exports = api; return; }
  root.HeedRun = api;
})(typeof window !== 'undefined' ? window : globalThis);
