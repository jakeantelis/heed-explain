#!/bin/sh
# Installs the on-device "voice to words" pieces into web/ (not stored in git: about 60 MB).
#   web/vendor/voice/transformers.js   speech engine (Transformers.js, Apache-2.0, bundled with esbuild)
#   web/vendor/voice/ort-wasm-*.{mjs,wasm}  ONNX Runtime Web CPU runtime (MIT)
#   web/models/whisper-tiny.en/        Whisper tiny English model, int8 (Apache-2.0 per Hugging Face card, MIT per the OpenAI repo)
# Needs Node, npm and curl. Checks every file against tools/voice-files.sha256 when that file exists.
set -e
HERE="$(cd "$(dirname "$0")/.." && pwd)"; TMP="$(mktemp -d)"; cd "$TMP"
mkdir -p "$HERE/web/vendor/voice" "$HERE/web/models/whisper-tiny.en/onnx"
npm init -y >/dev/null
npm i --silent esbuild @huggingface/transformers@4.3.2 onnxruntime-web@1.31.1
echo "import * as T from '@huggingface/transformers'; export const pipeline = T.pipeline; export const env = T.env;" > entry.js
./node_modules/.bin/esbuild entry.js --bundle --format=esm --minify --platform=browser --alias:onnxruntime-web/webgpu=onnxruntime-web --outfile="$HERE/web/vendor/voice/transformers.js"
cp node_modules/onnxruntime-web/dist/ort-wasm-simd-threaded.mjs node_modules/onnxruntime-web/dist/ort-wasm-simd-threaded.wasm "$HERE/web/vendor/voice/"
cp node_modules/@huggingface/transformers/LICENSE "$HERE/licences/transformers-js-Apache-2.0.txt" 2>/dev/null || true
M="https://huggingface.co/Xenova/whisper-tiny.en/resolve/main"
for f in config.json generation_config.json preprocessor_config.json tokenizer.json tokenizer_config.json special_tokens_map.json added_tokens.json merges.txt normalizer.json vocab.json onnx/encoder_model_quantized.onnx onnx/decoder_model_merged_quantized.onnx; do
  curl -sSL --fail -o "$HERE/web/models/whisper-tiny.en/$f" "$M/$f"
done
cd "$HERE"
if [ -f tools/voice-files.sha256 ]; then shasum -a 256 -c tools/voice-files.sha256; else shasum -a 256 web/vendor/voice/ort-wasm-simd-threaded.wasm web/models/whisper-tiny.en/onnx/*.onnx > tools/voice-files.sha256; echo "wrote tools/voice-files.sha256"; fi
rm -rf "$TMP"; echo "voice pieces installed"
