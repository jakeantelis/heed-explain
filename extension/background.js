// Heed browser extension service worker. Zero network calls, zero persistent history.
// Right-clicking selected text or a link stores it in RAM-only session storage and opens the local popup.
'use strict';

function setupMenus() {
  chrome.contextMenus.removeAll(() => {
    chrome.contextMenus.create({
      id: 'heed-check-selection',
      title: 'Look closer with Heed',
      contexts: ['selection']
    });
    chrome.contextMenus.create({
      id: 'heed-check-link',
      title: 'Look closer at this link with Heed',
      contexts: ['link']
    });
  });
}

chrome.runtime.onInstalled.addListener(setupMenus);
chrome.runtime.onStartup.addListener(setupMenus);

chrome.contextMenus.onClicked.addListener(async (info) => {
  const payload = info.menuItemId === 'heed-check-link'
    ? (info.linkUrl || '')
    : (info.selectionText || '');
  const trimmed = String(payload).trim().slice(0, 5000);
  if (!trimmed) return;
  try {
    await chrome.storage.session.set({ pendingText: trimmed });
  } catch (e) {
    // Fallback if session storage is unavailable on older browsers; popup wipes it immediately on read.
    await chrome.storage.local.set({ pendingText: trimmed });
  }
  // Before the popup opens: the popup clears the badge, so setting it afterwards would leave it stuck.
  try {
    await chrome.action.setBadgeText({ text: '1' });
    chrome.action.setBadgeBackgroundColor({ color: '#4574f5' });
  } catch (e) {}
  if (chrome.action && typeof chrome.action.openPopup === 'function') {
    try { await chrome.action.openPopup(); } catch (e) { /* User can click toolbar icon; badge notifies them */ }
  }
});
