#!/bin/sh
# Builds a universal (Apple silicon + Intel) Heed.app and a disk image, ready for signing.
#
#   ./release.sh                      UNSIGNED TEST BUILD (ad hoc signed). Runs on this Mac only. Not for sharing.
#   ./release.sh --sign "Developer ID Application: NAME (TEAMID)" --notary-profile PROFILE
#                                     Signs with the hardened runtime, notarizes with Apple, staples, and re-checks.
#
# Signing and notarizing use the Antelis Labs LLC Developer ID and notary profile. Only run the second form
# when the owner has said go. Nothing in this script uploads to GitHub or anywhere else except Apple's notary service in that mode.
set -e
cd "$(dirname "$0")"
SIGN=""; PROFILE=""
while [ $# -gt 0 ]; do case "$1" in --sign) SIGN="$2"; shift 2;; --notary-profile) PROFILE="$2"; shift 2;; *) echo "unknown option $1"; exit 2;; esac; done
VERSION=$(grep 'CFBundleShortVersionString' make-app.sh | sed -E 's/.*<string>([^<]*)<\/string>.*/\1/')
HEED_UNIVERSAL=1 ./make-app.sh
APP=dist/Heed.app
lipo -archs "$APP/Contents/MacOS/Heed"
if [ -n "$SIGN" ]; then
  [ -n "$PROFILE" ] || { echo "--notary-profile is required with --sign"; exit 2; }
  # Without a feed address the app can never update itself, so that has to be a choice, not an accident.
  [ -n "$HEED_FEED_URL" ] || [ "$HEED_NO_UPDATES" = 1 ] || { echo "Set HEED_FEED_URL=https://.../appcast.xml, or HEED_NO_UPDATES=1 for a build that never updates."; exit 2; }
  # Sparkle's own helpers are signed first, inside out.
  FW="$APP/Contents/Frameworks/Sparkle.framework"
  for part in "$FW"/Versions/B/XPCServices/*.xpc "$FW/Versions/B/Autoupdate" "$FW/Versions/B/Updater.app" "$FW"; do
    codesign --force --options runtime --timestamp --preserve-metadata=entitlements --sign "$SIGN" "$part"
  done
  codesign --force --options runtime --timestamp --entitlements Heed.entitlements --sign "$SIGN" "$APP"
  codesign --verify --deep --strict "$APP"
  # Notarize and staple the app itself too, so it opens on a Mac that is offline after being copied out of the DMG.
  Z=$(mktemp -d); ditto -c -k --keepParent "$APP" "$Z/Heed.zip"
  xcrun notarytool submit "$Z/Heed.zip" --keychain-profile "$PROFILE" --wait
  rm -rf "$Z"
  xcrun stapler staple "$APP"
fi
DMG="dist/Heed-$VERSION.dmg"
RW_DMG="dist/Heed-$VERSION-rw.dmg"
rm -f "$DMG" "$RW_DMG"
STAGE=$(mktemp -d)
cp -R "$APP" "$STAGE/"
ln -s /Applications "$STAGE/Applications"
mkdir -p "$STAGE/.background"
BG_TMP=$(mktemp -d)
"$APP/Contents/MacOS/Heed" --dmg-bg "$BG_TMP/bg@2x.png" "$BG_TMP/bg.png" >/dev/null 2>&1 || true
if [ -f "$BG_TMP/bg.png" ] && [ -f "$BG_TMP/bg@2x.png" ] && command -v tiffutil >/dev/null 2>&1; then
  tiffutil -cathidpicheck "$BG_TMP/bg.png" "$BG_TMP/bg@2x.png" -out "$STAGE/.background/bg.tiff" >/dev/null 2>&1 || cp "$BG_TMP/bg@2x.png" "$STAGE/.background/bg.png"
elif [ -f "$BG_TMP/bg@2x.png" ]; then
  cp "$BG_TMP/bg@2x.png" "$STAGE/.background/bg.png"
fi
rm -rf "$BG_TMP"
cp "$APP/Contents/Resources/Heed.icns" "$STAGE/.VolumeIcon.icns" 2>/dev/null || true
hdiutil create -volname "Heed" -srcfolder "$STAGE" -ov -format UDRW -fs HFS+ "$RW_DMG" >/dev/null
rm -rf "$STAGE"

# Apply clean Tarn-style Finder window size (660x440), 112px icons, and multi-res Retina TIFF background.
MNT=$(hdiutil attach -readwrite -noverify -noautoopen "$RW_DMG" | awk -F'\t' '/\/Volumes\//{print $NF; exit}')
if [ -n "$MNT" ] && [ -d "$MNT" ]; then
  if command -v SetFile >/dev/null 2>&1 && [ -f "$MNT/.VolumeIcon.icns" ]; then
    SetFile -a C "$MNT" 2>/dev/null || true
  fi
  BG_NAME="bg.tiff"
  [ -f "$MNT/.background/bg.tiff" ] || BG_NAME="bg.png"
  osascript <<APPLESCRIPT 2>/dev/null || true
tell application "Finder"
  tell disk "Heed"
    open
    set current view of container window to icon view
    set toolbar visible of container window to false
    set statusbar visible of container window to false
    set bounds of container window to {200, 140, 860, 580}
    set opts to the icon view options of container window
    set arrangement of opts to not arranged
    set icon size of opts to 112
    set text size of opts to 13
    try
      set background picture of opts to file ".background:$BG_NAME"
    end try
    set position of item "Heed.app" of container window to {170, 305}
    set position of item "Applications" of container window to {490, 305}
    close
    open
    update without registering applications
    delay 1
    close
  end tell
end tell
APPLESCRIPT
  sync
  hdiutil detach "$MNT" -quiet || hdiutil detach "$MNT" -force -quiet || true
fi
hdiutil convert "$RW_DMG" -format UDZO -imagekey zlib-level=9 -o "$DMG" >/dev/null
rm -f "$RW_DMG"
if [ -n "$SIGN" ]; then
  codesign --force --timestamp --sign "$SIGN" "$DMG"
  xcrun notarytool submit "$DMG" --keychain-profile "$PROFILE" --wait
  xcrun stapler staple "$DMG"
  spctl --assess --type open --context context:primary-signature -v "$DMG"
else
  echo "UNSIGNED TEST BUILD: ad hoc signed, runs on this Mac only. Do not share. Use --sign for a release."
fi
shasum -a 256 "$DMG" | tee "$DMG.sha256"
echo "built $DMG"
