#!/bin/sh
# Builds the web page for hosting: web/ and src/ side by side, without the built-in voice model
# (one of its files is over Cloudflare Pages' 25 MB per-file limit). Voice then comes only from
# the optional speech pack. Output: dist/site/
set -e
cd "$(dirname "$0")/.."
rm -rf dist/site && mkdir -p dist/site
cp -R web dist/site/web && cp -R src dist/site/src
rm -rf dist/site/web/models dist/site/web/vendor/voice
find dist/site -name .DS_Store -delete
big=$(find dist/site -type f -size +24M)
if [ -n "$big" ]; then echo "Too big for Cloudflare Pages:"; echo "$big"; exit 1; fi
echo "Built dist/site ($(du -sh dist/site | cut -f1)), largest file: $(find dist/site -type f -exec ls -S {} + | head -1)"
