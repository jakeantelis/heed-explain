#!/bin/sh
# Builds dist/Heed.app: the menu-bar app plus its right-click "Check with Heed" Services entries.
# Signed ad hoc so it runs on this Mac. A release build for other people needs the proper Developer ID signing and notarising step.
set -e
cd "$(dirname "$0")"
# HEED_UNIVERSAL=1 builds one app that runs on both Apple silicon and Intel Macs (used by release.sh).
if [ -n "$HEED_UNIVERSAL" ]; then ./build.sh -c release --arch arm64 --arch x86_64; BIN=.build/out/Products/Release/HeedMac
else ./build.sh -c release; BIN=.build/release/HeedMac; fi
APP=dist/Heed.app
rm -rf "$APP"; mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN" "$APP/Contents/MacOS/Heed"
cp Sources/HeedMac/Resources/engine.js "$APP/Contents/Resources/engine.js"
# Bundle MIT license and third-party notices inside the app so binary DMG distributions carry all required attributions.
cp ../LICENSE "$APP/Contents/Resources/LICENSE.txt"
cp ../THIRD_PARTY_NOTICES.md "$APP/Contents/Resources/THIRD_PARTY_NOTICES.md"
mkdir -p "$APP/Contents/Resources/licenses"
cp -R ../licenses/. "$APP/Contents/Resources/licenses/"
# Sparkle, for signed updates. The framework travels inside the app.
mkdir -p "$APP/Contents/Frameworks"
ditto "$(dirname "$BIN")/Sparkle.framework" "$APP/Contents/Frameworks/Sparkle.framework"
install_name_tool -add_rpath @executable_path/../Frameworks "$APP/Contents/MacOS/Heed" 2>/dev/null || true
cat > "$APP/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>CFBundleName</key><string>Heed</string>
  <key>CFBundleDisplayName</key><string>Heed</string>
  <key>CFBundleIdentifier</key><string>com.stillsentry.heed</string>
  <key>CFBundleExecutable</key><string>Heed</string>
  <key>CFBundleIconFile</key><string>Heed</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>0.1.0</string>
  <key>CFBundleVersion</key><string>1</string>
  <key>LSMinimumSystemVersion</key><string>13.0</string>
  <key>LSUIElement</key><true/>
  <key>SUPublicEDKey</key><string>szDUH2USu0BkxOhz3+o5nUQbfyQ7hY0zqYQja39cHJ4=</string>
  <key>SUEnableAutomaticChecks</key><false/>
  <key>NSHumanReadableCopyright</key><string>Made by StillSentry. © 2026 Antelis Labs LLC. MIT license.</string>
  <key>NSMicrophoneUsageDescription</key><string>Heed listens only when you press Listen live. It writes down what is said on this Mac so it can point out things to notice. Nothing is recorded or sent anywhere.</string>
  <key>NSSpeechRecognitionUsageDescription</key><string>Heed uses Apple's on-device speech recognition to write down what you ask it to listen to. Nothing leaves this Mac.</string>
  <key>CFBundleURLTypes</key>
  <array>
    <dict>
      <key>CFBundleURLName</key><string>com.stillsentry.heed.url</string>
      <key>CFBundleURLSchemes</key><array><string>heed</string></array>
    </dict>
  </array>
  <key>NSServices</key>
  <array>
    <dict>
      <key>NSMenuItem</key><dict><key>default</key><string>Check with Heed</string></dict>
      <key>NSMessage</key><string>checkTextWithHeed</string>
      <key>NSPortName</key><string>Heed</string>
      <key>NSSendTypes</key><array><string>NSStringPboardType</string><string>NSURLPboardType</string></array>
    </dict>
    <dict>
      <key>NSMenuItem</key><dict><key>default</key><string>Check image with Heed</string></dict>
      <key>NSMessage</key><string>checkImageWithHeed</string>
      <key>NSPortName</key><string>Heed</string>
      <key>NSSendTypes</key><array><string>NSTIFFPboardType</string><string>public.png</string><string>public.jpeg</string></array>
    </dict>
    <dict>
      <key>NSMenuItem</key><dict><key>default</key><string>Check with Heed</string></dict>
      <key>NSMessage</key><string>checkFileWithHeed</string>
      <key>NSPortName</key><string>Heed</string>
      <key>NSSendFileTypes</key><array><string>public.item</string></array>
    </dict>
  </array>
</dict></plist>
PLIST
# Build a local Debug helper binary for build-time asset generation (--appicon / --dmg-bg stay out of shipped Release binaries).
./build.sh >/dev/null
ICONSET="$(mktemp -d)/Heed.iconset"
DYLD_FRAMEWORK_PATH="$APP/Contents/Frameworks" .build/debug/HeedMac --appicon "$ICONSET" >/dev/null && iconutil -c icns "$ICONSET" -o "$APP/Contents/Resources/Heed.icns"
# The update feed is set only for a real release (HEED_FEED_URL=https://...). Without it Heed never looks for updates.
[ -z "$HEED_FEED_URL" ] || plutil -insert SUFeedURL -string "$HEED_FEED_URL" "$APP/Contents/Info.plist"
# The updater compares this build number, so it must rise with every release: it is the number of commits.
plutil -replace CFBundleVersion -string "$(git rev-list --count HEAD 2>/dev/null || echo 1)" "$APP/Contents/Info.plist"
plutil -lint "$APP/Contents/Info.plist" >/dev/null
# HEED_SIGN_IDENTITY (an Apple Development identity) keeps macOS permissions between local rebuilds. Unset = ad hoc.
codesign --force --deep --sign "${HEED_SIGN_IDENTITY:--}" "$APP/Contents/Frameworks/Sparkle.framework" >/dev/null 2>&1
codesign --force --sign "${HEED_SIGN_IDENTITY:--}" "$APP" >/dev/null 2>&1
echo "built $APP"
