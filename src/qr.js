/* Heed: finds a QR code in a picture and returns the text it holds.
   Reading is done by jsQR (Apache-2.0), loaded from web/vendor/jsQR.js. Pure on-device work, no network.
   A QR code is only a shortcut to text or a web address. Heed shows what it holds and runs the normal checks on it. */
(function (root) {
  'use strict';
  const MAX_SIDE = 1600;
  function lib() { return root.jsQR || (typeof require === 'function' ? require('../web/vendor/jsQR.js') : null); }
  // data: RGBA bytes (Uint8ClampedArray), as from a canvas. Returns the text or null.
  function decode(data, width, height) {
    const jsQR = lib(); if (!jsQR || !(width > 0 && height > 0) || data.length < width * height * 4) return null;
    try { const r = jsQR(data, width, height, { inversionAttempts: 'attemptBoth' }); const t = r && typeof r.data === 'string' ? r.data : ''; return t.length ? t.slice(0, 4000) : null; } catch (e) { return null; }
  }
  const api = { decode, MAX_SIDE };
  if (typeof module !== 'undefined' && module.exports) module.exports = api; else root.HeedQr = api;
})(typeof window !== 'undefined' ? window : globalThis);
