#!/bin/sh
# Rebuilds web/vendor/ocr/ from the official npm packages: tesseract.js 7.0.0 (Apache-2.0), tesseract.js-core 7.0.0 (Apache-2.0)
# and @tesseract.js-data/eng 1.0.0 (MIT wrapper around the Apache-2.0 "tessdata_best" English data).
set -e
HERE="$(cd "$(dirname "$0")/.." && pwd)"; TMP="$(mktemp -d)"; cd "$TMP"
npm init -y >/dev/null; npm i --silent tesseract.js@7.0.0 tesseract.js-core@7.0.0 @tesseract.js-data/eng@1.0.0
N=node_modules; mkdir -p "$HERE/web/vendor/ocr/lang"
cp $N/tesseract.js/dist/tesseract.min.js $N/tesseract.js/dist/worker.min.js "$HERE/web/vendor/ocr/"
cp $N/tesseract.js-core/tesseract-core-simd-lstm.wasm.js "$HERE/web/vendor/ocr/"
cp $N/@tesseract.js-data/eng/4.0.0_best_int/eng.traineddata.gz "$HERE/web/vendor/ocr/lang/"
cp $N/tesseract.js/LICENSE.md "$HERE/licences/tesseract-js-Apache-2.0.txt"; cp $N/tesseract.js-core/LICENSE "$HERE/licences/tesseract-js-core-Apache-2.0.txt"
rm -rf "$TMP"; echo done
