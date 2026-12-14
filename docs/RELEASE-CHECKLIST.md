# Release checklist (Mac app)

Nothing here ships until the owner says go. Signing, notarizing, publishing a GitHub Release and making the repo public each need a separate go-ahead.

## Before building
- [ ] `npm test` passes (all groups) and `mac/dist/Heed.app/Contents/MacOS/Heed --selftest` prints PASS.
- [ ] Wording reviewed: all Message category notes (`src/message-check.js`) and the guide text were fact-checked by the owner against official sources.
- [ ] `THIRD_PARTY_NOTICES.md` is current; `npm test` (credits) passes.
- [ ] Secrets scan: no keys, tokens, personal paths or email addresses in tracked files.
- [ ] Version bumped in `mac/make-app.sh` (`CFBundleShortVersionString`, `CFBundleVersion`).
- [ ] Trademark question for the name "Heed" settled (see `TRADEMARK.md`).

## Build
- [ ] `cd mac && ./release.sh` makes an unsigned test build (universal, ad hoc signed, this Mac only). Check `lipo -archs` shows arm64 and x86_64 and `hdiutil verify dist/Heed-<version>.dmg` is valid.
- [ ] Signed build: `./release.sh --sign "Developer ID Application: NAME (TEAMID)" --notary-profile PROFILE` (owner's go-ahead only). Then `spctl -a -vv dist/Heed.app` says "accepted, source=Notarized Developer ID" and `xcrun stapler validate dist/Heed-<version>.dmg` passes.

## Test on a clean Mac (not the build machine)
- [ ] Open the DMG, drag to Applications, first launch passes Gatekeeper with no warning.
- [ ] Menu-bar icon appears; right-click "Check with Heed" works on selected text and on a downloaded file.
- [ ] Listen live: microphone and speech prompts appear, deny both and check the messages are clear, then allow and check it works on macOS 26+ (`SpeechAnalyzer`) and spot-check macOS 13–25 (`SFSpeechRecognizer` on-device fallback).
- [ ] VoiceOver and keyboard-only pass through the window.
- [ ] Nothing leaves the Mac: watch network traffic during use (Little Snitch or `nettop`); expect none unless an opt-in feature (redirect view, packs) is on.

## Publish (separate go-ahead)
- [ ] Release notes in plain words; checksum (`shasum -a 256`) in the notes.
- [ ] Repo made public only after docs and notes are cleaned and the secrets scan is repeated.
- [ ] Website and README links point at public official pages only.
