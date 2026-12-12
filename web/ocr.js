/* Heed: reads the words out of a picture, such as a screenshot of a text message, so the normal checks can read them.
   Uses Tesseract.js (Apache-2.0) with its engine and English data loaded from this page's own folder.
   Nothing is sent anywhere: the page's security policy blocks outside connections (other than Heed's optional downloads). Text read from a picture can contain mistakes. */
(function (root) {
  'use strict';
  const BASE = new URL('./vendor/ocr/', root.location.href).pathname;
  let worker = null, loading = null;

  async function available() { try { const r = await fetch(BASE + 'lang/eng.traineddata.gz', { method: 'HEAD' }); return r.ok && !!root.Tesseract; } catch (e) { return false; } }

  async function get(status) {
    if (worker) return worker;
    if (!loading) loading = (async () => {
      status('Getting the text reader ready (a few MB, once)…');
      const w = await root.Tesseract.createWorker('eng', 1, {
        workerPath: BASE + 'worker.min.js', corePath: BASE + 'tesseract-core-simd-lstm.wasm.js', langPath: BASE + 'lang', gzip: true,
        workerBlobURL: false, cacheMethod: 'none', logger: () => {}, errorHandler: () => {}
      });
      worker = w; return w;
    })().catch(e => { loading = null; throw e; });
    return loading;
  }

  // Returns the words found in the picture ('' if none). Pictures are shrunk first if they are huge.
  async function read(file, status) {
    const w = await get(status);
    status('Reading the words in the picture…');
    const out = await w.recognize(file);
    return String(out && out.data && out.data.text || '').replace(/[ \t]+\n/g, '\n').replace(/\n{3,}/g, '\n\n').trim().slice(0, 6000);
  }

  root.HeedOcr = { available, read };
})(typeof window !== 'undefined' ? window : globalThis);
