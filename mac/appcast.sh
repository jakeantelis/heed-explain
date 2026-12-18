#!/bin/sh
# Makes the update feed for a release, from the notarized DMG in dist/. It only writes files in dist/update/; uploading is a separate, deliberate step.
#   ./appcast.sh https://example.com/heed/        (the public folder where the DMG and appcast.xml will live)
# The app must be built with HEED_FEED_URL=<that folder>/appcast.xml, or it never looks for updates.
# The update key is read from the login Keychain (account "heed"). HEED_KEY_FILE=<file> uses another key, for testing.
set -e
cd "$(dirname "$0")"
URL="$1"
case "$URL" in https://*/) ;; *) echo "usage: ./appcast.sh https://host/folder/   (https, ending in /)"; exit 2;; esac
TOOL=$(find .build/artifacts -name generate_appcast -type f | head -1)
[ -n "$TOOL" ] || { echo "Build first: ./build.sh"; exit 1; }
DMG=$(ls -t dist/Heed-*.dmg 2>/dev/null | head -1)
[ -n "$DMG" ] || { echo "No DMG in dist/. Run ./release.sh first."; exit 1; }
[ -n "$HEED_KEY_FILE" ] || spctl --assess --type open --context context:primary-signature "$DMG" 2>/dev/null || { echo "$DMG is not notarized. Run ./release.sh with --sign."; exit 1; }
rm -rf dist/update; mkdir -p dist/update; cp "$DMG" dist/update/
if [ -n "$HEED_KEY_FILE" ]; then "$TOOL" --ed-key-file "$HEED_KEY_FILE" --download-url-prefix "$URL" dist/update
else "$TOOL" --account heed --download-url-prefix "$URL" dist/update; fi
FEED=$(ls dist/update/*.xml 2>/dev/null | head -1)
[ -n "$FEED" ] || { echo "No feed file was written."; exit 1; }
grep -q 'sparkle:edSignature' "$FEED" || { echo "The feed has no signature. Do not upload it."; exit 1; }
echo "Ready in mac/dist/update/: the feed ($(basename "$FEED")) goes where the app looks for it; the DMG goes to $URL"
