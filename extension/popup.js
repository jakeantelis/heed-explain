// Heed popup UI. Runs the shared src/ engine 100% locally in the browser popup. Zero network calls.
'use strict';

(() => {
  const $ = id => document.getElementById(id);
  const input = $('input'), out = $('out'), headline = $('headline'), blocks = $('blocks'), limits = $('limits'), emptyTip = $('empty-tip');
  const copyBtn = $('copy'), askBtn = $('ask');
  let lastOutcome = null;

  function render(text) {
    const t = String(text || '').trim();
    if (!t) {
      out.hidden = true; copyBtn.hidden = true; askBtn.hidden = true; emptyTip.hidden = false; lastOutcome = null;
      return;
    }
    const res = window.HeedRun.run(t);
    if (!res || res.empty) {
      out.hidden = true; copyBtn.hidden = true; askBtn.hidden = true; emptyTip.hidden = false; lastOutcome = null;
      return;
    }
    lastOutcome = res;
    emptyTip.hidden = true;
    out.hidden = false;
    headline.textContent = res.headline || 'Nothing stood out.';
    limits.textContent = res.limits || '';
    blocks.textContent = '';
    for (const b of (res.blocks || [])) {
      const card = document.createElement('div');
      card.className = 'card' + (b.title && b.title.startsWith('Looks like:') ? ' pattern' : '');
      const h = document.createElement('h3'); h.textContent = b.title || ''; card.appendChild(h);
      const phrases = Array.isArray(b.phrases) && b.phrases.length ? b.phrases : (b.quote ? [b.quote] : []);
      if (phrases.length) { const q = document.createElement('p'); q.className = 'quote'; q.textContent = 'Your words: ' + phrases.map(s => '“' + s + '”').join(', '); card.appendChild(q); }
      const p = document.createElement('p'); p.textContent = b.body || ''; card.appendChild(p);
      blocks.appendChild(card);
    }
    copyBtn.hidden = !res.summary;
    askBtn.hidden = false;
  }

  $('check').addEventListener('click', () => render(input.value));
  input.addEventListener('input', () => render(input.value));
  $('clear').addEventListener('click', () => { input.value = ''; render(''); input.focus(); });

  copyBtn.addEventListener('click', async () => {
    if (!lastOutcome || !lastOutcome.summary) return;
    try { await navigator.clipboard.writeText(lastOutcome.summary); copyBtn.textContent = 'Copied'; setTimeout(() => { copyBtn.textContent = 'Copy summary'; }, 2000); } catch (e) {}
  });
  askBtn.addEventListener('click', async () => {
    const note = window.HeedGuide.askText(lastOutcome && lastOutcome.summary ? lastOutcome.summary : '');
    try { await navigator.clipboard.writeText(note); askBtn.textContent = 'Copied'; setTimeout(() => { askBtn.textContent = 'Ask a friend'; }, 2000); } catch (e) {}
  });

  // Read any right-clicked selection/link from session storage and immediately clear it so nothing is saved.
  async function loadPending() {
    try { chrome.action.setBadgeText({ text: '' }); } catch (e) {}
    let pending = '';
    try {
      const s = await chrome.storage.session.get('pendingText');
      if (s && s.pendingText) { pending = s.pendingText; await chrome.storage.session.remove('pendingText'); }
    } catch (e) {
      try {
        const l = await chrome.storage.local.get('pendingText');
        if (l && l.pendingText) { pending = l.pendingText; await chrome.storage.local.remove('pendingText'); }
      } catch (e2) {}
    }
    if (pending) { input.value = pending; render(pending); }
    else input.focus();
  }

  loadPending();
})();
