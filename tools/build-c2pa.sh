#!/bin/sh
# Rebuilds web/vendor/c2pa/ from the official @contentauth/c2pa-web package (MIT, Adobe).
# Needs Node and npm. The build tool (esbuild, MIT) is not shipped. Usage: tools/build-c2pa.sh
set -e
HERE="$(cd "$(dirname "$0")/.." && pwd)"; TMP="$(mktemp -d)"; cd "$TMP"
npm init -y >/dev/null
npm i --silent esbuild @contentauth/c2pa-web@0.17.3
./node_modules/.bin/esbuild node_modules/@contentauth/c2pa-web/dist/index.js --bundle --format=esm --minify --outfile="$HERE/web/vendor/c2pa/c2pa.js"
cp node_modules/@contentauth/c2pa-web/dist/resources/c2pa_bg.wasm "$HERE/web/vendor/c2pa/c2pa_bg.wasm"
cp node_modules/@contentauth/c2pa-web/LICENSE "$HERE/licenses/c2pa-web-MIT.txt"
rm -rf "$TMP"; echo "done"
