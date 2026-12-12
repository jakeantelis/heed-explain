/* Heed: turns a voice note into words, on this device, so the normal message check can read them.
   Uses Whisper tiny English through Transformers.js and ONNX Runtime Web, all loaded from this page's own folder.
   Nothing is sent anywhere: remote models are switched off and the page's security policy blocks outside connections (other than Heed's optional downloads).
   It checks WHAT IS SAID, not whether the voice is real. */
(function (root) {
  'use strict';
  const BUILT_IN = 'whisper-tiny.en', MAX_SECONDS = 300;
  // An installed pack (a larger speech model) is used when there is one; otherwise the model built into the page.
  const modelName = () => (root.HeedPacks ? root.HeedPacks.speechModel(BUILT_IN) : BUILT_IN);
  let engine = null, engineModel = null;

  async function available() {
    try { if (root.HeedPacks) await root.HeedPacks.load().catch(() => {}); const r = await fetch('models/' + modelName() + '/config.json', { method: 'HEAD' }); return r.ok; } catch (e) { return false; }
  }

  async function decode16k(file) {
    const Ctx = root.AudioContext || root.webkitAudioContext; if (!Ctx) throw new Error('This browser cannot play this kind of audio.');
    const ctx = new Ctx(); let buf;
    try { buf = await ctx.decodeAudioData(await file.arrayBuffer()); } finally { try { ctx.close(); } catch (e) {} }
    const seconds = Math.min(buf.duration, MAX_SECONDS), rate = 16000, len = Math.max(1, Math.floor(seconds * rate));
    const off = new OfflineAudioContext(1, len, rate), src = off.createBufferSource(); src.buffer = buf; src.connect(off.destination); src.start(0);
    const out = await off.startRendering();
    return { samples: out.getChannelData(0), seconds, cut: buf.duration > MAX_SECONDS };
  }

  async function load(status) {
    const want = modelName();
    if (engine && engineModel === want) return engine;
    engineModel = want;
    status(want === BUILT_IN ? 'Loading the speech tool from this page (about 40 MB, once)…' : 'Loading the better speech model you installed (once)…');
    const { pipeline, env } = await import('./vendor/voice/transformers.js');
    env.allowRemoteModels = false; env.allowLocalModels = true; env.useBrowserCache = false; env.useWasmCache = false;
    env.localModelPath = new URL('./models/', root.location.href).pathname; // a plain path, so it counts as local
    const base = new URL('./vendor/voice/', root.location.href).href;
    env.backends.onnx.wasm.wasmPaths = { mjs: base + 'ort-wasm-simd-threaded.mjs', wasm: base + 'ort-wasm-simd-threaded.wasm' };
    env.backends.onnx.wasm.numThreads = 1; env.backends.onnx.wasm.proxy = false;
    engine = pipeline('automatic-speech-recognition', want, { dtype: 'q8', device: 'wasm' }).catch(e => { engine = null; throw e; });
    return engine;
  }

  // Returns { text, seconds, cut }. status(message) is called as it goes.
  async function transcribe(file, status) {
    status('Reading the recording…');
    const { samples, seconds, cut } = await decode16k(file);
    const asr = await load(status);
    status('Listening… this can take a little while and the page may pause.');
    await new Promise(r => setTimeout(r, 50));
    const out = await asr(samples, { chunk_length_s: 30, stride_length_s: 5 });
    const text = String(out && out.text || '').replace(/\s+/g, ' ').trim();
    return { text, seconds, cut };
  }

  root.HeedVoice = { available, transcribe, MAX_SECONDS };
})(typeof window !== 'undefined' ? window : globalThis);
