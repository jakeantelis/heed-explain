#!/bin/sh
# Builds dist/extension: unpacked Manifest V3 browser extension bundling the shared src/ engine.
# Zero network calls, zero host_permissions, zero external dependencies.
set -e
cd "$(dirname "$0")/.."
OUT=dist/extension
rm -rf "$OUT"
mkdir -p "$OUT/engine" "$OUT/icons"

cp extension/manifest.json extension/background.js extension/popup.html extension/popup.css extension/popup.js "$OUT/"

for f in \
  src/data/psl-data.js src/psl.js \
  src/data/confusables-data.js src/lookalike.js \
  src/link-check.js src/message-check.js src/summary.js \
  src/data/tldr-data.js src/paste-check.js \
  src/vendor/libphonenumber.js src/phone-check.js \
  src/guide.js src/header-check.js src/runner.js
do
  cp "$f" "$OUT/engine/"
done

# Generate crisp extension PNG icons from the debug Mac helper or web apple-touch-icon.
if [ -x mac/.build/debug/HeedMac ] && [ -d mac/dist/Heed.app/Contents/Frameworks ] && command -v sips >/dev/null 2>&1; then
  TMPICON="$(mktemp -d)"
  DYLD_FRAMEWORK_PATH=mac/dist/Heed.app/Contents/Frameworks mac/.build/debug/HeedMac --appicon "$TMPICON" >/dev/null
  cp "$TMPICON/icon_16x16.png" "$OUT/icons/icon-16.png"
  cp "$TMPICON/icon_128x128.png" "$OUT/icons/icon-128.png"
  sips -z 48 48 "$TMPICON/icon_128x128.png" --out "$OUT/icons/icon-48.png" >/dev/null
  rm -rf "$TMPICON"
elif [ -f web/apple-touch-icon.png ] && command -v sips >/dev/null 2>&1; then
  sips -z 16 16 web/apple-touch-icon.png --out "$OUT/icons/icon-16.png" >/dev/null
  sips -z 48 48 web/apple-touch-icon.png --out "$OUT/icons/icon-48.png" >/dev/null
  sips -z 128 128 web/apple-touch-icon.png --out "$OUT/icons/icon-128.png" >/dev/null
else
  cp web/apple-touch-icon.png "$OUT/icons/icon-16.png"
  cp web/apple-touch-icon.png "$OUT/icons/icon-48.png"
  cp web/apple-touch-icon.png "$OUT/icons/icon-128.png"
fi

echo "Built $OUT ($(du -sh "$OUT" | cut -f1))"
