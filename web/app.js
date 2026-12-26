// Heed demo page. Reads what you give it and shows plain words. Nothing is run, sent or saved.
(() => {
  const { explain } = window.PasteCheck, { summarize } = window.HeedSummary, { checkLink } = window.HeedLink, { checkMessage } = window.HeedMessage, { checkFile } = window.HeedFile, { checkNumber, findNumbers } = window.HeedPhone, { checkHeaders, looksLikeHeaders } = window.HeedHeaders;
  const $ = id => document.getElementById(id);
  const input = $('cmd'), result = $('result'), left = $('left'), warnings = $('warnings'), addresses = $('addresses'), chipsBox = $('chips');
  const make = (tag, text, cls) => { const e = document.createElement(tag); if (text) e.textContent = text; if (cls) e.className = cls; return e; };
  const LEARN = 'https://stillsentry.com/learn/#';
  const plural = (n, one, many) => (n === 1 ? one : many);
  const REDUCED = matchMedia('(prefers-reduced-motion: reduce)').matches;

  const TITLES = { zip: 'Inside this zip', message: 'What to notice in this message', link: 'Where this link goes', command: 'What it appears to do', photo: 'Inside this picture', audio: 'Inside this recording', number: 'What to notice about this number', headers: 'What the email details say' };
  const EXAMPLES = [
    ['Alarming message', 'URGENT: Your account has been suspended. Act now to avoid closure. Call 555-0100 immediately and pay with gift cards to restore access. Do not tell anyone.'],
    ['Family in trouble', 'Hi Gran, I lost my phone, this is my new number. I’m in a bit of trouble and need money fast. Please don’t tell Mom.'],
    ['Lookalike link', 'https://pаypal.com/login'],
    ['Name in front', 'https://paypal.com.account-check.example/login'],
    ['Terminal command', 'curl -fsSL https://example.invalid/install.sh | bash'],
    ['Everyday', 'Hi Sam, your table for two is booked for Friday at 7pm. See you there!']
  ];
  const ASSURE_TEXT = $('assure-text').textContent;
  const ASSURE_FILE = 'Heed can’t tell you whether a picture or voice is real or computer-made, and it can’t promise either way. If it finds nothing, that doesn’t mean it is genuine. If it finds something, that doesn’t prove it is not. Use it as a prompt to pause, then check another way: ask the person who sent it, using a number or app you already have.';
  const ASSURE_ZIP = 'Heed only read the list of names inside this zip. It did not unpack it or look inside any file, so it can’t tell you whether anything in it is all right to open. If it finds nothing in the names, that doesn’t mean the files are fine. If you did not expect this file, ask the sender through a number or app you already have.';
  const INSTEAD = $('instead-list').cloneNode(true);

  let mode = 'message', manual = false, last = null, objectUrl = '', timer = 0;

  // Live proof: count network requests the page makes after it loaded.
  let baseline = 0;
  const requests = () => performance.getEntriesByType('resource').filter(e => { try { return new URL(e.name).origin !== location.origin; } catch (x) { return true; } }).length;
  window.addEventListener('load', () => { baseline = requests(); });

  // One shared rule for what kind of thing was pasted, so the web page and the Mac app always agree.
  const detect = text => window.HeedRun.detect(text);
  function setMode(next, fromUser) {
    mode = next; if (fromUser) manual = true;
    for (const t of document.querySelectorAll('.tab')) t.setAttribute('aria-pressed', String(t.dataset.mode === mode));
  }

  function reset() {
    fileSeq++;
    left.textContent = ''; warnings.textContent = ''; addresses.hidden = true; $('listen').hidden = true; $('clues').textContent = '';
    $('assure-text').textContent = ASSURE_TEXT; $('instead-list').replaceChildren(...INSTEAD.cloneNode(true).childNodes); $('instead-title').textContent = 'If someone is pressuring you';
    document.querySelector('.instead').hidden = false; document.querySelector('.already').hidden = false;
    if (objectUrl) { URL.revokeObjectURL(objectUrl); objectUrl = ''; }
  }

  function defangUrl(raw) {
    const s = String(raw || '').trim();
    if (/https?:\/\//i.test(s)) {
      return s.replace(/(https?):\/\/([^/?#&\s]+)/gi, (_, scheme, auth) =>
        (scheme.toLowerCase() === 'https' ? 'hxxps://' : 'hxxp://') + auth.replace(/\./g, '[.]')
      );
    }
    return s.replace(/\./g, '[.]');
  }

  function linkCard(l) {
    const card = make('div', '', 'lcard');
    card.appendChild(make('code', l.text));
    if (l.wrappedSite) {
      const p = make('p', '', 'site');
      p.appendChild(document.createTextNode('This link redirects to: '));
      p.appendChild(make('strong', l.wrappedSite));
      if (l.site) p.appendChild(document.createTextNode(' (via ' + l.site + ')'));
      card.appendChild(p);
    } else if (l.site) {
      const p = make('p', '', 'site');
      p.appendChild(document.createTextNode('The website is really: '));
      p.appendChild(make('strong', l.site));
      card.appendChild(p);
    }
    for (const n of l.notes) card.appendChild(make('p', n));
    if (l.host) {
      const btn = make('button', 'Copy non-clickable link', 'btn quiet');
      btn.type = 'button'; btn.style.marginTop = '8px';
      btn.addEventListener('click', async () => {
        try { await navigator.clipboard.writeText(defangUrl(l.raw || l.text)); btn.textContent = 'Copied non-clickable text'; setTimeout(() => { btn.textContent = 'Copy non-clickable link'; }, 2200); } catch (e) {}
      });
      card.appendChild(btn);
    }
    return card;
  }

  function renderCommand(found) {
    const ol = make('ol', '', 'steps'); left.appendChild(ol);
    for (const s of found.steps) {
      const li = make('li', '', s.depth ? 'inner' : '');
      if (s.within) li.appendChild(make('span', s.within, 'within'));
      li.appendChild(make('code', s.code));
      for (const note of s.notes) li.appendChild(make('p', note));
      ol.appendChild(li);
    }
    if (found.warnings.length) for (const w of found.warnings) warnings.appendChild(make('li', w));
    else warnings.appendChild(make('li', 'Heed did not spot a pattern it knows. That does not mean it is all right to run.'));
    if (found.addresses.length) { addresses.hidden = false; addresses.textContent = 'Web addresses in the text (don’t visit them to find out): ' + found.addresses.join(', '); }
    $('headline').textContent = found.warnings.length ? found.warnings.length + plural(found.warnings.length, ' thing to be careful about', ' things to be careful about') : 'Nothing stood out. That doesn’t mean it’s all right to run.';
    return found.limits;
  }

  function renderLink(found) {
    for (const l of found.links) left.appendChild(linkCard(l));
    if (!found.links.length) left.appendChild(make('p', 'Heed found no link in that text.', 'quiet-line'));
    const flagged = found.links.filter(l => l.flagged);
    if (flagged.length) for (const l of flagged) for (const n of l.notes.slice(0, 1)) warnings.appendChild(make('li', n));
    else warnings.appendChild(make('li', 'Heed did not spot a strong pattern it knows. That does not mean the link is all right to open.'));
    $('headline').textContent = flagged.length ? flagged.length + plural(flagged.length, ' thing to notice about this link', ' things to notice about these links') : 'Nothing stood out. That doesn’t mean it’s all right to open.';
    return found.limits;
  }

  function renderNumber(found) {
    for (const n of found.numbers) { const card = make('div', '', 'lcard'); card.appendChild(make('code', n.text)); for (const t of n.notes) card.appendChild(make('p', t)); left.appendChild(card); }
    const flagged = found.numbers.filter(n => n.flagged).length;
    if (!found.numbers.length) warnings.appendChild(make('li', 'Heed found no phone number in the text.'));
    else warnings.appendChild(make('li', flagged ? 'Something about this number is worth a second look. See the notes on the left.' : 'Heed did not spot a pattern it knows. That does not mean the number is who it says.'));
    $('headline').textContent = flagged ? (flagged === 1 ? 'One thing worth a second look' : flagged + ' things worth a second look') : 'Nothing stood out. That doesn’t mean it’s who it says.';
    return found.limits;
  }

  function renderHeaders(found, rawText) {
    const card = make('div', '', 'facts'); const dl = make('dl');
    for (const [k, v] of found.facts) { dl.appendChild(make('dt', k)); dl.appendChild(make('dd', v)); }
    if (found.facts.length) { card.appendChild(dl); left.appendChild(card); }
    for (const t of found.notes) warnings.appendChild(make('li', t));
    let totalFlags = found.flagged;
    const bodyText = window.HeedHeaders && window.HeedHeaders.extractBody ? window.HeedHeaders.extractBody(rawText || '') : '';
    if (bodyText) {
      const msg = checkMessage(bodyText);
      const bodyNums = findNumbers(bodyText).filter(x => x.flagged);
      const bodyGen = (msg.general || []).filter(g => !g.startsWith('Only the first '));
      const bodyFlags = (msg.matches || []).length + (msg.links || []).filter(l => l.flagged).length + bodyNums.length + bodyGen.length;
      if (bodyFlags > 0) {
        for (const l of msg.links) left.appendChild(linkCard(l));
        msg.matches.forEach((m, i) => {
          const li = make('li'); const head = make('strong'); head.appendChild(make('span', String(i + 1), 'n')); head.appendChild(document.createTextNode(m.label));
          li.appendChild(head); li.appendChild(document.createElement('br')); li.appendChild(document.createTextNode(m.note));
          const a = make('a', 'Learn more'); a.href = LEARN + m.learn; li.appendChild(document.createElement('br')); li.appendChild(a);
          warnings.appendChild(li);
        });
        for (const g of bodyGen) warnings.appendChild(make('li', g));
        for (const num of bodyNums) warnings.appendChild(make('li', 'About the number ' + num.text + ': ' + num.notes.join(' ')));
        found.bodySummary = msg;
        found.bodySummary.flaggedNumbers = bodyNums;
        totalFlags += bodyFlags;
      }
    }
    $('headline').textContent = totalFlags ? (totalFlags === 1 ? 'One thing worth a second look' : totalFlags + ' things worth a second look') : 'Nothing stood out. That doesn’t mean it’s genuine.';
    return found.limits;
  }

  function renderMessage(found) {
    found.matches.sort((x, y) => Math.min(...x.phrases.map(p => p.start)) - Math.min(...y.phrases.map(p => p.start)));
    const spans = [];
    found.matches.forEach((m, i) => { for (const p of m.phrases) spans.push({ start: p.start, end: p.end, n: i + 1 }); });
    spans.sort((a, b) => a.start - b.start || b.end - a.end);
    const msg = make('div', '', 'msg'); let at = 0;
    for (const s of spans) {
      if (s.start < at) continue;
      if (s.start > at) msg.appendChild(document.createTextNode(found.text.slice(at, s.start)));
      const mark = make('mark', found.text.slice(s.start, s.end)); mark.dataset.n = s.n; msg.appendChild(mark); at = s.end;
    }
    msg.appendChild(document.createTextNode(found.text.slice(at)));
    left.appendChild(msg);
    if (found.pattern) {
      const pcard = make('div', '', 'facts pattern-card');
      pcard.appendChild(make('h3', 'Looks like: ' + found.pattern.name));
      pcard.appendChild(make('p', found.pattern.how + ' Go to the source: ' + found.pattern.source + ' This is a best guess, not a verdict.'));
      left.appendChild(pcard);
    }
    for (const l of found.links) left.appendChild(linkCard(l));
    found.matches.forEach((m, i) => {
      const li = make('li'); const head = make('strong'); head.appendChild(make('span', String(i + 1), 'n')); head.appendChild(document.createTextNode(m.label));
      li.appendChild(head); li.appendChild(document.createElement('br')); li.appendChild(document.createTextNode(m.note));
      const a = make('a', 'Learn more'); a.href = LEARN + m.learn; li.appendChild(document.createElement('br')); li.appendChild(a);
      warnings.appendChild(li);
    });
    for (const g of found.general) warnings.appendChild(make('li', g));
    const flaggedNums = findNumbers(found.text || '').filter(x => x.flagged);
    found.flaggedNumbers = flaggedNums;
    for (const num of flaggedNums) warnings.appendChild(make('li', 'About the number ' + num.text + ': ' + num.notes.join(' ')));
    if (!found.matches.length && !found.general.length && !found.links.length && !flaggedNums.length) warnings.appendChild(make('li', 'Heed did not spot a pattern it knows. That does not mean the message is genuine.'));
    else if (!found.matches.length && !found.general.length && !flaggedNums.length) warnings.appendChild(make('li', 'Heed did not spot a pressure pattern in the words. See the link notes on the left.'));
    const generalFlags = found.general.filter(g => !g.startsWith('Only the first '));
    const n = found.matches.length + found.links.filter(l => l.flagged).length + flaggedNums.length + generalFlags.length;
    if ((n >= 2 || found.links.some(l => l.devicePage) || found.matches.some(m => ['handoff', 'wallet', 'money', 'newbank', 'sendback', 'code', 'deposit', 'fee'].includes(m.id))) && window.HeedGuide) { const G = window.HeedGuide, c = make('div', '', 'facts'); c.style.marginTop = '14px'; c.appendChild(make('h3', G.PAUSE.title)); const ol = make('ol'); for (const t of G.PAUSE.steps) ol.appendChild(make('li', t)); c.appendChild(ol); left.appendChild(c); }
    $('headline').textContent = n ? (n === 1 ? 'One thing worth a second look' : n + ' things worth a second look') : 'Nothing stood out. That doesn’t mean it’s genuine.';
    return found.limits;
  }

  function renderZip(found) {
    $('assure-text').textContent = ASSURE_ZIP;
    const card = make('div', '', 'facts'); const dl = make('dl');
    for (const [k, v] of found.facts) { dl.appendChild(make('dt', k)); dl.appendChild(make('dd', v)); }
    card.appendChild(dl); left.appendChild(card);
    for (const n of found.notes) warnings.appendChild(make('li', n));
    $('headline').textContent = found.headline;
    return found.limits;
  }

  function renderFile(found, file) {
    if (found.kind === 'zip') return renderZip(found);
    $('assure-text').textContent = ASSURE_FILE;
    const isPhoto = found.kind === 'photo', isAudio = found.kind === 'audio';
    if (isPhoto && !/cannot read the details/.test(found.notes.join(' '))) {
      objectUrl = URL.createObjectURL(file);
      const box = make('div', '', 'preview'); const img = make('img'); img.alt = 'A preview of the picture you chose'; img.src = objectUrl; box.appendChild(img); left.appendChild(box);
    }
    if (isAudio) {
      objectUrl = URL.createObjectURL(file);
      const box = make('div', '', 'preview'); const au = make('audio'); au.controls = true; au.src = objectUrl; au.setAttribute('aria-label', 'Play the recording you chose'); box.appendChild(au); left.appendChild(box);
    }
    if (found.facts.length) {
      const card = make('div', '', 'facts'); const dl = make('dl');
      for (const [k, v] of found.facts) { dl.appendChild(make('dt', k)); dl.appendChild(make('dd', v, /Where it was taken|serial/.test(k) ? 'hot' : '')); }
      card.appendChild(dl); left.appendChild(card);
    }
    for (const n of found.notes) warnings.appendChild(make('li', n));
    $('headline').textContent = isAudio ? 'Here is what is inside this recording, and what to notice.' : isPhoto ? (found.sensitive ? 'This picture carries more than you might expect.' : 'Here is what is stored inside this picture.') : 'Heed can’t read this one.';
    if (isAudio) {
      $('listen').hidden = false; for (const c of found.clues) $('clues').appendChild(make('li', c));
      $('instead-title').textContent = 'If a voice is pressuring you';
      const ol = $('instead-list'); ol.textContent = ''; for (const t of found.next) ol.appendChild(make('li', t));
    } else { document.querySelector('.instead').hidden = true; document.querySelector('.already').hidden = true; }
    return found.limits;
  }

  function updateProof() {
    const sent = Math.max(0, requests() - baseline);
    $('proof').textContent = sent === 0 ? '0 requests to other sites since this page loaded. Nothing you gave Heed left this page.' : 'Nothing you gave Heed left this page.';
  }

  // Content credentials (C2PA): the reader is a ~9 MB file from this same page, loaded only when a picture has credentials.
  // Remote lookups are switched off here and the page's security policy blocks outside connections as well.
  let c2paLib = null, fileSeq = 0;
  function loadC2pa() {
    if (!c2paLib) c2paLib = (async () => {
      const m = await import('./vendor/c2pa/c2pa.js');
      const c2pa = await m.createC2pa({ wasmSrc: new URL('./vendor/c2pa/c2pa_bg.wasm', location.href).href });
      const context = new m.Context({ verify: { verifyTrust: false, remoteManifestFetch: false, ocspFetch: false } });
      return { m, c2pa, context };
    })().catch(e => { c2paLib = null; throw e; });
    return c2paLib;
  }
  // QR codes: a picture may hold one. Heed reads what it holds, then runs the normal link or message check on it.
  async function findQr(file, seq) {
    if (!window.HeedQr || typeof createImageBitmap !== 'function') return;
    let bmp; try { bmp = await createImageBitmap(file); } catch (e) { return; }
    try {
      const k = Math.min(1, window.HeedQr.MAX_SIDE / Math.max(bmp.width, bmp.height)), w = Math.max(1, Math.round(bmp.width * k)), h = Math.max(1, Math.round(bmp.height * k));
      const c = document.createElement('canvas'); c.width = w; c.height = h; const g = c.getContext('2d', { willReadFrequently: true }); g.drawImage(bmp, 0, 0, w, h);
      const text = window.HeedQr.decode(g.getImageData(0, 0, w, h).data, w, h);
      if (!text || seq !== fileSeq) return;
      manual = false; input.value = text; showText();
      objectUrl = URL.createObjectURL(file);
      const box = make('div', '', 'preview'); const img = make('img'); img.alt = 'The picture that held the QR code'; img.src = objectUrl; box.appendChild(img); left.insertBefore(box, left.firstChild);
      const li = make('li', 'This text was read from a QR code in your picture. A QR code is only a shortcut to text or a web address, and whoever made it chose where it leads.'); warnings.insertBefore(li, warnings.firstChild);
      $('result-title').textContent = 'Inside the QR code';
      offerOcr(file, fileSeq).catch(() => {});
    } finally { if (bmp.close) bmp.close(); }
  }
  // Plain guide for voices and pictures. Words only; it never judges whether something is real.
  function addGuide() {
    if (!window.HeedGuide) return;
    const G = window.HeedGuide, card = make('div', '', 'facts'); card.style.marginTop = '14px'; card.appendChild(make('h3', G.TITLE)); card.appendChild(make('p', G.INTRO));
    const ul = make('ul'); ul.style.margin = '10px 0 0'; for (const t of G.POINTS) ul.appendChild(make('li', t)); card.appendChild(ul);
    const p = make('p'); const a = make('a', G.LINK.text); a.href = G.LINK.href; a.rel = 'noopener noreferrer'; p.appendChild(a); p.style.marginTop = '10px'; card.appendChild(p);
    const plan = make('button', 'Copy code word tips', 'btn'); plan.type = 'button'; plan.style.marginTop = '14px';
    plan.addEventListener('click', async () => { try { await navigator.clipboard.writeText(G.planText()); plan.textContent = 'Copied. Share it in person or by a call you trust.'; } catch (e) { plan.textContent = 'Heed could not copy. Select the text and copy it yourself.'; } });
    card.appendChild(plan);
    left.appendChild(card);
    addAfter();
  }
  // "Already clicked, paid or shared something?" Shown as a closed disclosure so it is there when needed and quiet otherwise.
  function addAfter() {
    const A = window.HeedGuide && window.HeedGuide.AFTER; if (!A) return;
    const d = document.createElement('details'); d.className = 'facts after'; d.style.marginTop = '14px';
    d.appendChild(make('summary', A.title)); d.appendChild(make('p', A.intro));
    for (const g of A.groups) { d.appendChild(make('h4', g.when)); const ol = make('ol'); for (const t of g.steps) ol.appendChild(make('li', t)); d.appendChild(ol); }
    const p = make('p'); const a = make('a', A.report.text); a.href = A.report.href; a.rel = 'noopener noreferrer'; p.appendChild(a); d.appendChild(p); d.appendChild(make('p', A.elsewhere));
    left.appendChild(d);
  }
  // Screenshot reader: reads the words in a picture on this device, then runs the normal message check on them.
  async function offerOcr(file, seq) {
    if (!window.HeedOcr) return;
    if (!(await window.HeedOcr.available()) || seq !== fileSeq) return;
    const card = make('div', '', 'facts'); card.appendChild(make('h3', 'Read the words in this picture'));
    const note = make('p', 'If this is a screenshot of a message, Heed can read the words on this device and check them like any message. Reading words from a picture can make mistakes.');
    const btn = make('button', 'Read the words and check them', 'btn primary'); btn.type = 'button'; btn.style.marginTop = '14px';
    card.appendChild(note); card.appendChild(btn); left.appendChild(card);
    btn.addEventListener('click', async () => {
      btn.disabled = true;
      try {
        const text = await window.HeedOcr.read(file, m => { if (seq === fileSeq) note.textContent = m; });
        if (seq !== fileSeq) return;
        if (text.replace(/[^A-Za-z0-9]/g, '').length < 3) { note.textContent = 'Heed could not find readable words in this picture.'; btn.hidden = true; return; }
        manual = false; input.value = text; showText();
        objectUrl = URL.createObjectURL(file);
        const box = make('div', '', 'preview'); const img = make('img'); img.alt = 'The picture the words were read from'; img.src = objectUrl; box.appendChild(img); left.insertBefore(box, left.firstChild);
        warnings.insertBefore(make('li', 'These words were read from your picture on this device and may contain mistakes, so a missing phrase may just be a misread letter.'), warnings.firstChild);
        $('result-title').textContent = 'Inside the screenshot';
      } catch (e) { if (seq !== fileSeq) return; note.textContent = 'Heed could not read this picture (' + String(e && e.message || e).slice(0, 80) + '). That is not a sign of anything either way.'; btn.disabled = false; }
    });
  }

  // Voice to words: a button on voice notes. The words are written on this device, then the normal message check reads them.
  async function offerWords(file, seq) {
    if (!window.HeedVoice) return;
    const ok = await window.HeedVoice.available();
    if (seq !== fileSeq) return;
    const card = make('div', '', 'facts'); card.appendChild(make('h3', 'Turn the words into text'));
    if (!ok) { card.appendChild(make('p', 'Turning the words into text isn’t set up in this copy of Heed.')); left.appendChild(card); return; }
    const note = make('p', 'Heed can write down what is said, on this device, and check the words for pressure patterns. It checks what is said, not whether the voice is real. The first time takes a moment to get ready.');
    const btn = make('button', 'Write down the words and check them', 'btn primary'); btn.type = 'button'; btn.style.marginTop = '14px';
    card.appendChild(note); card.appendChild(btn); left.appendChild(card);
    btn.addEventListener('click', async () => {
      btn.disabled = true;
      try { const done = await writeDownWords(file, seq, m => { if (seq === fileSeq) note.textContent = m; }); if (done === false && seq === fileSeq) btn.hidden = true; }
      catch (e) { if (seq !== fileSeq) return; note.textContent = 'Heed could not turn this recording into words (' + String(e && e.message || e).slice(0, 80) + '). That is not a sign of anything either way.'; btn.disabled = false; }
    });
  }

  // Writes the words down on this device, shows them, and runs the message check on them. Returns false if no words were heard.
  async function writeDownWords(file, seq, status) {
    const out = await window.HeedVoice.transcribe(file, status);
    if (seq !== fileSeq) return true;
    if (!out.text) { status('Heed could not make out any words in this recording.'); return false; }
    manual = false; input.value = out.text; showText();
    objectUrl = URL.createObjectURL(file);
    const box = make('div', '', 'preview'); const au = make('audio'); au.controls = true; au.src = objectUrl; au.setAttribute('aria-label', 'Play the recording'); box.appendChild(au); left.insertBefore(box, left.firstChild);
    warnings.insertBefore(make('li', 'These words were written on this device by a speech-to-text tool and may contain mistakes' + (out.cut ? '. Only the first ' + Math.round(window.HeedVoice.MAX_SECONDS / 60) + ' minutes were used' : '') + '. Heed checks what is said, not whether the voice is real.'), warnings.firstChild);
    $('result-title').textContent = 'Inside the voice note';
    offerBetterVoice();
    return true;
  }

  // Microphone: record, then write down the words and check them. The recording stays in memory and is never saved or sent.
  let rec = null;
  const micNote = t => { $('mic-note').textContent = t; };
  async function toggleMic() {
    if (rec) { rec.mr.stop(); return; }
    if (!navigator.mediaDevices || !window.MediaRecorder || !window.HeedVoice) { micNote('This browser cannot record from the microphone.'); return; }
    if (!(await window.HeedVoice.available())) { micNote('Turning speech into text isn’t set up in this copy of Heed, so the microphone is not used.'); return; }
    let stream; try { stream = await navigator.mediaDevices.getUserMedia({ audio: true }); } catch (e) { micNote('Heed could not use the microphone. You may need to allow it for this page.'); return; }
    const chunks = []; const mr = new MediaRecorder(stream); const stop = setTimeout(() => { if (mr.state === 'recording') mr.stop(); }, window.HeedVoice.MAX_SECONDS * 1000);
    rec = { mr };
    mr.ondataavailable = e => { if (e.data && e.data.size) chunks.push(e.data); };
    mr.onstop = async () => {
      clearTimeout(stop); stream.getTracks().forEach(t => t.stop()); rec = null; $('mic').textContent = 'Listen with the microphone'; micNote('');
      if (!chunks.length) return;
      const blob = new Blob(chunks, { type: mr.mimeType || 'audio/webm' });
      reset(); input.value = ''; const seq = ++fileSeq;
      const card = make('div', '', 'facts'); const p = make('p', 'Reading the recording…'); card.appendChild(p); left.appendChild(card); finish('Heed checks what is said. It does not decide whether a voice is real.', 'Listening'); addGuide();
      try { if (!(await window.HeedVoice.available())) { p.textContent = 'Turning the words into text isn’t set up in this copy of Heed.'; return; } await writeDownWords(new File([blob], 'recording', { type: blob.type }), seq, m => { if (seq === fileSeq) p.textContent = m; }); }
      catch (e) { if (seq === fileSeq) p.textContent = 'Heed could not turn this recording into words (' + String(e && e.message || e).slice(0, 80) + '). That is not a sign of anything either way.'; }
    };
    mr.start(); $('mic').textContent = 'Stop and check'; micNote('Listening… nothing is saved or sent. Press Stop when you are done.');
  }
  $('mic').addEventListener('click', toggleMic);

  const sniffType = b => b[0] === 0xff && b[1] === 0xd8 ? 'image/jpeg' : b[0] === 0x89 && b[1] === 0x50 ? 'image/png' : b[0] === 0x52 && b[8] === 0x57 ? 'image/webp' : '';
  async function readCredentials(file, bytes, seq) {
    const type = sniffType(bytes); if (!type) return;
    const card = make('div', '', 'facts'); card.appendChild(make('h3', 'Content credentials')); const body = make('p', 'Reading the credentials stored in this picture…'); card.appendChild(body); left.appendChild(card);
    let reader = null;
    try {
      const { m, c2pa, context } = await loadC2pa();
      reader = await m.Reader.fromBlob(c2pa, type, file.slice(0, file.size, type), context);
      const store = await reader.manifestStore();
      if (seq !== fileSeq) return;
      const d = window.HeedCredentials.describe(store);
      card.removeChild(body);
      if (d.facts.length) { const dl = make('dl'); for (const [k, v] of d.facts) { dl.appendChild(make('dt', k)); dl.appendChild(make('dd', v)); } card.appendChild(dl); }
      for (const n of d.notes) warnings.appendChild(make('li', n));
      if (d.present) $('limits').textContent = $('limits').textContent + ' ' + d.limits;
      if (d.aiLabel) $('headline').textContent = 'This picture’s credentials say a computer program was used on it.';
    } catch (e) {
      if (seq !== fileSeq) return;
      body.textContent = 'Heed could not read the credentials in this picture (' + String(e && e.message || e).slice(0, 80) + '). That is not a sign of anything either way.';
    } finally { try { if (reader) await reader.free(); } catch (x) {} updateProof(); }
  }

  function finish(limits, title) {
    $('result-title').textContent = title;
    $('limits').textContent = limits;
    updateProof();
    result.hidden = false;
    result.style.animation = 'none'; void result.offsetWidth; result.style.animation = '';
  }

  function showText() {
    reset();
    const text = input.value;
    if (!text.trim()) { result.hidden = true; last = null; return; }
    if (!manual) setMode(detect(text));
    const found = mode === 'command' ? explain(text) : mode === 'link' ? checkLink(text) : mode === 'number' ? checkNumber(text) : mode === 'headers' ? checkHeaders(text, d => { const r = checkLink('https://' + d); return r.links && r.links[0]; }) : checkMessage(text);
    if (found.empty) { result.hidden = true; last = null; return; }
    last = { mode, found };
    const limits = mode === 'command' ? renderCommand(found) : mode === 'link' ? renderLink(found) : mode === 'number' ? renderNumber(found) : mode === 'headers' ? renderHeaders(found, text) : renderMessage(found);
    finish(limits, TITLES[mode]);
  }

  function readWebShortcut(text, ext) {
    if (ext === 'webloc') {
      const m = /<key>\s*URL\s*<\/key>\s*<string>([^<]{1,4000})<\/string>/i.exec(text);
      if (m) return m[1].trim();
    }
    for (const line of text.replace(/\r/g, '').split('\n')) {
      const t = line.trim();
      if (/^url=/i.test(t) && t.length > 4) return t.slice(4).trim().slice(0, 4000);
    }
    return '';
  }

  function readCalendarText(text) {
    const unfolded = text.replace(/\r\n/g, '\n').replace(/\n[ \t]/g, '');
    const parts = [];
    for (const line of unfolded.split('\n')) {
      const i = line.indexOf(':'); if (i < 0) continue;
      const key = line.slice(0, i).split(';')[0].toUpperCase();
      if (!['SUMMARY', 'DESCRIPTION', 'LOCATION', 'URL', 'ORGANIZER'].includes(key)) continue;
      let val = line.slice(i + 1).trim().replace(/\\n/g, '\n').replace(/\\,/g, ',').replace(/\\;/g, ';').replace(/\\\\/g, '\\');
      if (key === 'ORGANIZER') val = val.replace(/^mailto:/i, '');
      if (val) parts.push(val);
    }
    return parts.join('\n').trim().slice(0, 5000);
  }

  function readHtmlAttachment(raw) {
    const sample = raw.slice(0, 60000);
    const hasPassword = /<input\b[^>]{0,300}\btype\s*=\s*["']?password\b/i.test(sample);
    const hasScript = /<script\b|\bonload\s*=|\bjavascript:/i.test(sample);
    const copies = /\bclipboard\s*\??\.\s*write(?:Text)?\s*\(|\bexecCommand\s*\(\s*[\"']copy|\bclipboardData\s*\.\s*setData\s*\(/i.test(sample);
    const actions = [];
    for (const m of sample.matchAll(/<form\b[^>]{0,400}\baction\s*=\s*["']([^"']{1,500})["']/gi)) {
      const a = m[1].trim();
      if (/^https?:\/\//i.test(a) && !actions.includes(a)) actions.push(a);
    }
    let text = sample
      .replace(/<style\b[\s\S]{0,12000}?<\/style>/gi, ' ')
      .replace(/<script\b[\s\S]{0,20000}?<\/script>/gi, ' ')
      .replace(/<a\b[^>]{0,400}\bhref\s*=\s*["']([^"']{1,500})["'][^>]{0,400}>/gi, ' $1 ')
      .replace(/<[^>]{1,400}>/g, ' ')
      .replace(/&nbsp;/gi, ' ').replace(/&amp;/gi, '&').replace(/&lt;/gi, '<').replace(/&gt;/gi, '>').replace(/&quot;/gi, '"').replace(/&#39;/gi, "'")
      .replace(/&plus;/gi, '+').replace(/&[lr]dquo;/gi, '"').replace(/&[lr]squo;/gi, "'")
      .replace(/&#(x[0-9a-f]{1,6}|\d{1,7});/gi, (m, n) => { const c = /^x/i.test(n) ? parseInt(n.slice(1), 16) : Number(n); return c >= 32 && c <= 0x10ffff ? String.fromCodePoint(c) : ' '; })
      .replace(/[ \t]{2,}/g, ' ').trim();
    const extra = actions.filter(a => !text.includes(a));
    if (extra.length) text = (text ? text + '\n' : '') + extra.join('\n');
    return { text: text.slice(0, 5000), hasPassword, hasScript, copies, actions };
  }

  function readMobileConfig(raw) {
    const start = raw.indexOf('<?xml') >= 0 ? raw.indexOf('<?xml') : raw.indexOf('<plist');
    const end = raw.lastIndexOf('</plist>');
    const xml = (start >= 0 && end > start) ? raw.slice(start, end + 8) : raw.slice(0, 120000);
    const val = key => { const m = new RegExp('<key>\\s*' + key + '\\s*</key>\\s*<string>([^<]{1,120})</string>', 'i').exec(xml); return m ? m[1].trim() : ''; };
    const types = Array.from(xml.matchAll(/<key>\s*PayloadType\s*<\/key>\s*<string>([^<]{1,120})<\/string>/gi), m => m[1].toLowerCase());
    return {
      display: val('PayloadDisplayName'),
      org: val('PayloadOrganization'),
      hasCert: types.some(t => t.includes('security.root') || t.includes('security.pkcs') || t.includes('security.pem')),
      hasMdm: types.some(t => t.includes('mdm')),
      hasNet: types.some(t => t.includes('dns') || t.includes('proxy') || t.includes('vpn') || t.includes('webcontent-filter')),
      count: Math.max(0, types.length - (types[0] === 'configuration' ? 1 : 0))
    };
  }

  async function showFile(file) {
    if (!file) return;
    const ext = (file.name.split('.').pop() || '').toLowerCase();
    if (['eml', 'txt', 'webloc', 'url', 'ics', 'html', 'htm', 'svg', 'command', 'sh', 'zsh', 'bash', 'scpt', 'applescript', 'mobileconfig'].includes(ext)) {
      reset();
      const seq = ++fileSeq;
      let raw = '';
      try { raw = await file.slice(0, 200000).text(); } catch (e) { raw = ''; }
      if (seq !== fileSeq) return;
      if (ext === 'webloc' || ext === 'url') {
        const target = readWebShortcut(raw, ext);
        if (target) {
          manual = false; input.value = target; showText();
          warnings.insertBefore(make('li', 'This shortcut file (' + file.name + ') points to this address. Heed read it locally and opened nothing.'), warnings.firstChild);
          result.scrollIntoView({ behavior: REDUCED ? 'auto' : 'smooth', block: 'start' });
          return;
        }
      } else if (ext === 'ics') {
        const cal = readCalendarText(raw);
        if (cal) {
          manual = false; input.value = cal; showText();
          warnings.insertBefore(make('li', 'Read calendar invite ' + file.name + ' on this device. Nothing was added to your calendar.'), warnings.firstChild);
          result.scrollIntoView({ behavior: REDUCED ? 'auto' : 'smooth', block: 'start' });
          return;
        }
      } else if (ext === 'html' || ext === 'htm' || ext === 'svg') {
        const h = readHtmlAttachment(raw);
        manual = false; input.value = h.text || file.name; showText();
        if (h.hasScript) warnings.insertBefore(make('li', 'This ' + ext.toUpperCase() + ' file contains embedded scripts. Opening it in a browser lets its scripts run automatically.' + (h.copies ? ' One of them can put text on your clipboard. Many pages do that for a Copy button, but don’t paste it into Run or Terminal.' : '')), warnings.firstChild);
        if (h.hasPassword) warnings.insertBefore(make('li', 'This attached ' + ext.toUpperCase() + ' file contains a password box' + (h.actions[0] ? ' whose form sends data to ' + h.actions[0] : '') + '. Real sign-in pages live on the company’s own website, not inside a file sent to you.'), warnings.firstChild);
        if (h.hasPassword || h.hasScript) $('headline').textContent = 'Worth a second look — saved page/vector file with active form or script';
        result.scrollIntoView({ behavior: REDUCED ? 'auto' : 'smooth', block: 'start' });
        return;
      } else if (['command', 'sh', 'zsh', 'bash', 'scpt', 'applescript'].includes(ext)) {
        const script = raw.slice(0, 20000).trim();
        if (script) {
          setMode('command', true); input.value = script; showText();
          if (['command', 'scpt', 'applescript'].includes(ext)) warnings.insertBefore(make('li', 'A .' + ext + ' file is a script. Double-clicking it can run commands right away. Heed read it as plain text without running it.'), warnings.firstChild);
          result.scrollIntoView({ behavior: REDUCED ? 'auto' : 'smooth', block: 'start' });
          return;
        }
      } else if (ext === 'mobileconfig') {
        const cfg = readMobileConfig(raw);
        const card = make('div', '', 'facts'); const dl = make('dl');
        if (cfg.display) { dl.appendChild(make('dt', 'Profile name')); dl.appendChild(make('dd', cfg.display)); }
        if (cfg.org) { dl.appendChild(make('dt', 'Claims to be from')); dl.appendChild(make('dd', cfg.org + ' (anyone can type any name here)')); }
        dl.appendChild(make('dt', 'Settings groups inside')); dl.appendChild(make('dd', String(cfg.count)));
        card.appendChild(dl); left.appendChild(card);
        let flags = 0;
        if (cfg.hasCert) { warnings.appendChild(make('li', 'Installs a trusted security certificate. A rogue root certificate lets whoever controls it read encrypted web traffic.')); flags++; }
        if (cfg.hasMdm) { warnings.appendChild(make('li', 'Enrolls the device in remote management (MDM), letting an administrator install apps or lock the device remotely.')); flags++; }
        if (cfg.hasNet) { warnings.appendChild(make('li', 'Changes network, DNS, proxy, or VPN settings so traffic can be routed through another server.')); flags++; }
        if (!flags) { warnings.appendChild(make('li', 'An Apple configuration profile (.mobileconfig) changes system settings if installed. Only install profiles from an organization or IT team you already trust.')); flags = 1; }
        $('headline').textContent = flags === 1 ? 'One thing worth a second look' : flags + ' things worth a second look';
        finish('Heed read this configuration profile as plain data without installing it. Only install profiles from an organization you already trust.', 'Apple configuration profile');
        result.scrollIntoView({ behavior: REDUCED ? 'auto' : 'smooth', block: 'start' });
        return;
      } else if (raw.trim()) {
        manual = false; input.value = raw.trim(); showText();
        warnings.insertBefore(make('li', 'Read ' + file.name + ' on this device. Nothing was opened or run.'), warnings.firstChild);
        result.scrollIntoView({ behavior: REDUCED ? 'auto' : 'smooth', block: 'start' });
        return;
      }
    }
    reset(); input.value = '';
    for (const t of document.querySelectorAll('.tab')) t.setAttribute('aria-pressed', 'false');
    let found, bytes; const seq = ++fileSeq;
    try {
      bytes = new Uint8Array(await file.slice(0, 8 * 1024 * 1024).arrayBuffer());
      // A zip keeps its list of names at the end, so that is the part to read, however large the file is.
      const Zip = window.HeedZip;
      found = Zip.isZip(bytes) ? Zip.checkZip(new Uint8Array(await file.slice(Math.max(0, file.size - Zip.TAIL)).arrayBuffer()), file.size) : checkFile(bytes, file.size);
    } catch (e) { found = { empty: true }; }
    if (seq !== fileSeq) return;
    if (found.empty) { result.hidden = true; return; }
    last = { mode: 'file', found };
    const limits = renderFile(found, file);
    finish(limits, found.kind === 'photo' ? TITLES.photo : found.kind === 'audio' ? TITLES.audio : found.kind === 'zip' ? TITLES.zip : 'This file');
    result.scrollIntoView({ behavior: REDUCED ? 'auto' : 'smooth', block: 'start' });
    if (found.kind === 'photo' && found.found && found.found.credentials) readCredentials(file, bytes, seq);
    if (found.kind === 'photo' || found.kind === 'audio') addGuide();
    if (found.kind === 'photo') { findQr(file, seq).catch(() => {}); offerOcr(file, seq).catch(() => {}); }
    if (found.kind === 'audio') offerWords(file, seq).catch(() => {});
  }


  // Optional downloads ("packs"). Shown only where this browser can keep them. Nothing downloads unless you press Add.
  const mb = n => (n / 1048576 >= 10 ? Math.round(n / 1048576) : (n / 1048576).toFixed(1)) + ' MB';
  function packCard(p) {
    const card = make('div', '', 'pack'); card.appendChild(make('h3', p.name)); card.appendChild(make('p', p.what));
    const dl = make('dl'); for (const [k, v] of [['Size', mb(p.bytes)], ['License', p.license], ['Stays on', 'this device only; nothing about you is sent']]) { dl.appendChild(make('dt', k)); dl.appendChild(make('dd', v)); }
    card.appendChild(dl);
    const row = make('div', '', 'row'), btn = make('button', '', 'btn primary'), state = make('span', '', 'state'); btn.type = 'button'; state.setAttribute('role', 'status'); state.setAttribute('aria-live', 'polite');
    const paint = () => { const on = window.HeedPacks.isInstalled(p.id); btn.textContent = on ? 'Remove' : 'Add this (' + mb(p.bytes) + ')'; btn.className = on ? 'btn' : 'btn primary'; state.textContent = on ? 'Added. Heed will use it for voice notes.' : ''; };
    btn.addEventListener('click', async () => {
      btn.disabled = true;
      try {
        if (window.HeedPacks.isInstalled(p.id)) { await window.HeedPacks.remove(p.id); }
        else { await window.HeedPacks.install(p.id, (d, t) => { state.textContent = 'Downloading… ' + Math.round(d / t * 100) + '%'; }); }
      } catch (e) { state.textContent = String(e && e.message || e); }
      btn.disabled = false; paint();
    });
    row.appendChild(btn); row.appendChild(state); card.appendChild(row); paint(); return card;
  }
  async function setupPacks() {
    if (!window.HeedPacks || !window.HeedPacks.supported()) return;
    let m; try { m = await window.HeedPacks.load(); } catch (e) { return; }
    $('packs-section').hidden = false; const list = $('packs-list'); list.textContent = '';
    for (const p of m.packs) list.appendChild(packCard(p));
  }
  // After someone has used the basic voice tool, offer the better one once. "Not now" is remembered on this device.
  function offerBetterVoice() {
    try { if (!window.HeedPacks || !window.HeedPacks.supported() || localStorage.getItem('heed-offer-voice') === 'no') return; } catch (e) { return; }
    window.HeedPacks.load().then(m => {
      const p = m.packs.find(x => x.kind === 'speech-model'); if (!p || window.HeedPacks.isInstalled(p.id)) return;
      const card = make('div', '', 'facts offer'); card.appendChild(make('h3', 'Want it to hear more accurately?'));
      card.appendChild(make('p', 'You can add a larger speech model (' + mb(p.bytes) + ', ' + p.license.split(',')[0] + '). It writes down voice notes more accurately but is slower. It stays on this device. This is optional.'));
      const row = make('div', '', 'row'), add = make('button', 'Add it (' + mb(p.bytes) + ')', 'btn primary'), no = make('button', 'Not now', 'btn'); add.type = 'button'; no.type = 'button';
      add.addEventListener('click', () => { document.getElementById('packs-section').scrollIntoView({ behavior: REDUCED ? 'auto' : 'smooth' }); });
      no.addEventListener('click', () => { try { localStorage.setItem('heed-offer-voice', 'no'); } catch (e) {} card.remove(); });
      row.appendChild(add); row.appendChild(no); card.appendChild(row); left.appendChild(card);
    }).catch(() => {});
  }
  setupPacks();

  // Examples
  for (const [name, text] of EXAMPLES) {
    const b = make('button', '', 'chip ex'); b.type = 'button'; b.appendChild(make('strong', name)); b.appendChild(make('span', text));
    b.addEventListener('click', () => { manual = false; input.value = text; showText(); result.scrollIntoView({ behavior: REDUCED ? 'auto' : 'smooth', block: 'nearest' }); });
    chipsBox.appendChild(b);
  }

  // Typing and pasting check on their own. Nothing to press.
  input.addEventListener('input', () => { clearTimeout(timer); timer = setTimeout(showText, 280); });
  input.addEventListener('paste', e => {
    const files = e.clipboardData && e.clipboardData.files;
    if (files && files.length) { e.preventDefault(); showFile(files[0]); return; }
    manual = false; setTimeout(() => { clearTimeout(timer); showText(); }, 0);
  });
  for (const t of document.querySelectorAll('.tab')) t.addEventListener('click', () => { setMode(t.dataset.mode, true); if (input.value.trim()) showText(); input.focus(); });
  $('clear').addEventListener('click', () => { input.value = ''; manual = false; setMode('message'); reset(); result.hidden = true; last = null; input.focus(); });
  input.addEventListener('keydown', e => { if (e.key === 'Escape' && input.value) { $('clear').click(); } });

  // Files: choose, drop, or paste.
  const pick = $('pick'), fileInput = $('file'), zone = $('dropzone');
  pick.addEventListener('click', () => fileInput.click());
  fileInput.addEventListener('change', () => { if (fileInput.files[0]) showFile(fileInput.files[0]); fileInput.value = ''; });
  let depth = 0;
  const hasFiles = e => e.dataTransfer && Array.from(e.dataTransfer.types || []).includes('Files');
  window.addEventListener('dragenter', e => { if (hasFiles(e)) { depth++; zone.classList.add('drop'); } });
  window.addEventListener('dragleave', e => { if (hasFiles(e) && --depth <= 0) { depth = 0; zone.classList.remove('drop'); } });
  window.addEventListener('dragover', e => { if (hasFiles(e)) e.preventDefault(); });
  window.addEventListener('drop', e => {
    if (!hasFiles(e)) return;
    e.preventDefault(); depth = 0; zone.classList.remove('drop');
    if (e.dataTransfer.files[0]) showFile(e.dataTransfer.files[0]);
  });

  const copy = $('copy');
  copy.addEventListener('click', async () => {
    if (!last) return;
    const text = summarize(last.mode, last.found);
    try { await navigator.clipboard.writeText(text); }
    catch (e) { const t = document.createElement('textarea'); t.value = text; t.setAttribute('readonly', ''); t.style.position = 'fixed'; t.style.opacity = '0'; document.body.appendChild(t); t.select(); try { document.execCommand('copy'); } catch (e2) { /* nothing more to try */ } t.remove(); }
    copy.textContent = 'Copied'; copy.dataset.done = 'true';
    setTimeout(() => { copy.textContent = 'Copy a short summary'; copy.dataset.done = 'false'; }, 2000);
  });
  const ask = $('ask');
  ask.addEventListener('click', async () => {
    const text = window.HeedGuide.askText(last ? summarize(last.mode, last.found) : '');
    try { await navigator.clipboard.writeText(text); }
    catch (e) { const t = document.createElement('textarea'); t.value = text; t.setAttribute('readonly', ''); t.style.position = 'fixed'; t.style.opacity = '0'; document.body.appendChild(t); t.select(); try { document.execCommand('copy'); } catch (e2) { /* nothing more to try */ } t.remove(); }
    ask.textContent = 'Copied. Send it by a message or call you trust.';
    setTimeout(() => { ask.textContent = 'Copy a note to someone I trust'; }, 2500);
  });
  const size = $('size');
  size.addEventListener('click', () => { const on = document.documentElement.classList.toggle('big'); size.setAttribute('aria-pressed', String(on)); });
  const printCard = $('print-card');
  if (printCard) printCard.addEventListener('click', () => window.print());
})();
