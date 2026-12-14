# Heed: development notes

How the project is laid out, how to run it, and the rules the code keeps. Anyone (or any tool) picking this up should read this first.

## What Heed is
A free, open-source (MIT) tool that explains, in plain words, what to notice in something you give it (a message, link, command, phone number, email details, picture, file or voice). It runs on the device. It never says something is real, fake, safe or a scam, and it never reads anything on its own.

## Layout
- `src/` the shared engine: plain JavaScript, no dependencies, no platform calls. Runs in the browser and (through JavaScriptCore) in the Mac app. Files: `paste-check.js` (commands), `message-check.js` (messages), `link-check.js` (links, finds addresses even without https://), `phone-check.js`, `header-check.js`, `file-check.js` (photo and sound details), `zip-check.js` (names inside a zip, read from its list without unpacking; the Mac app hands it the file's last 4 MB), `credentials.js` (content credentials), `qr.js`, `summary.js` (the short summary), `runner.js` (one entry point for apps), `psl.js` and `lookalike.js` plus `src/data/` (generated word and rule lists).
- `web/` the web page: `index.html`, `app.js`, `styles.css`, `voice.js` (speech to words), `ocr.js` (words in pictures), `vendor/` (bundled libraries, see below). The page's security policy (a meta tag in `index.html`) blocks every outside connection except `packs.stillsentry.com` (optional downloads, Cloudflare R2; its CORS only allows stillsentry.com, so pack downloads do not work from a local copy); keep it that way.
- `mac/` the Mac app (SwiftPM): `Engine.swift` (loads the shared engine in JavaScriptCore, thread-safe), `Model.swift` (app state, file/PDF/script/profile/speech orchestration), `Views.swift` (main window, menu-bar popover, Settings), `Components.swift` (reusable controls, clue cards, live audio level meter, `MoreBelow`), `InfoViews.swift` (About, Why, Pause, Training pill), `HeedHelp.swift` (built-in Q&A about Heed), `FamilyCardPDF.swift` (native CoreGraphics printable Family Safety Card PDF), `DomainAgeChecker.swift` (optional off-by-default RDAP domain-age lookup), `main.swift` (menu bar, Dock open, `heed://` URL scheme, right-click text/link/image/file Services, `--selftest`, `--check <text>`, `--inspect <file>`, `--snapshot`, `--icon`), `FileInspector.swift` (signing checks for apps, disk images, installers & zip/Office magic-byte checks), `PictureReader.swift` (Apple Vision OCR/QR, PDFKit, ImageIO EXIF/GPS), `LiveListener.swift` (Apple on-device speech on macOS 13+: `SpeechAnalyzer` on macOS 26+, `SFSpeechRecognizer` on-device fallback on macOS 13–25, speech locale picker, live RMS level meter, optional call audio off by default), `DownloadsWatch.swift` (opt-in `~/Downloads` new-file watcher, off by default), `RedirectTracer.swift` (optional "Where does this link go?", off by default), `DragHelper.swift` (drag-the-icon helper for System Settings privacy lists). `mac/build.sh` joins the engine files into `engine.js` and builds; `mac/make-app.sh` makes `mac/dist/Heed.app` (signed ad hoc only).
- `extension/` zero-network Manifest V3 browser extension (Chrome/Brave/Edge/Arc); built with `sh tools/build-extension.sh` into `dist/extension/`.
- `test/` plain Node tests; `test/fixtures/` sample data (public sample files and generated pictures).
- `tools/` scripts that fetch or rebuild bundled libraries: `get-voice.sh` (speech engine and model, about 60 MB, not stored in git), `build-c2pa.sh`, `build-ocr.sh`, `build-tldr.cjs`, and `mcp/server.cjs` is the AI-helper connection (see mcp/README.md; no dependencies, tested by `test/check-mcp.cjs`). `src/vendor/libphonenumber.js` is Google's phone-number rules package (see THIRD_PARTY_NOTICES.md), joined into the Mac engine by `mac/build.sh` and loaded by the web page. `build-site.sh` (makes `dist/site/` for hosting: the page plus `src/`, without the built-in voice model, so every file is under Cloudflare Pages' 25 MB limit).
- `licenses/` and `THIRD_PARTY_NOTICES.md`: credits and license texts. `docs/` extra notes.

## Run and test
```
npm test                      # all engine and credits tests (needs only Node)
sh tools/get-voice.sh         # once, to enable voice to words on the web page
python3 -m http.server -d .   # then open http://localhost:8000/web/ (credits, voice and pictures need http, not file://)
cd mac && ./build.sh && .build/debug/HeedMac --selftest
cd mac && ./make-app.sh       # builds mac/dist/Heed.app (this Mac only, ad hoc signed)
cd mac && ./release.sh        # universal app + disk image, UNSIGNED test build
# A real release needs the owner's go-ahead: ./release.sh --sign "Developer ID Application: NAME (TEAMID)" --notary-profile PROFILE
```

## Rules the code keeps (tests check most of them)
1. No verdict wording. Findings describe clues and always say that finding nothing does not mean something is genuine. `test/check-*.cjs` scan output for forbidden claims.
2. Nothing leaves the device by default. No network calls in the page (the security policy and a test enforce this). The only exceptions are opt-in and off by default: optional downloads ("packs", data files checked against a signed list and SHA-256) and the Mac app's redirect view, which contacts the websites in a link's redirect chain after you turn it on and ask.
3. Only what the user gives it. No reading of messages, files or the microphone on its own; the clipboard is read only on a button press or the keyboard shortcut. Anything that widens what Heed sees or keeps is off by default and explained in one plain sentence.
4. Permissive licenses only (MIT, Apache-2.0, BSD, Zlib, Unlicense, CC BY with credit, plus the data licenses listed in the notices). No GPL, AGPL, non-commercial or no-derivatives code or models. Check model weights too.
5. Every borrowed piece goes in `THIRD_PARTY_NOTICES.md` the same day, with its license text under `licenses/`. `test/check-credits.cjs` fails if one is missing.
6. Keep all checking logic in `src/` so the web page and the Mac app cannot drift apart. Platform code only supplies ways to read a picture, a sound or a file.
7. Wording is plain and kind, with no health or legal claims. New public text gets fact-checked.

## Known limits (state these honestly)
English primary, with core scam phrase patterns in Spanish, French, and German. Reads wording, not meaning. Text read from pictures and speech can contain mistakes. Listen live runs on-device on macOS 13 or newer (`SpeechAnalyzer` on macOS 26+, `SFSpeechRecognizer` with on-device recognition on macOS 13–25); on macOS 13–25 it requires Apple's on-device speech data for the chosen language (Dictation enabled in System Settings). Speech was tested on computer-made voices, not real calls.

## Git
Commits are made as the project owner. Run `npm test` and the Mac self-test before committing.

## Checking against real messages

The test messages in `test/` are written by hand. As an extra check, run Heed over the public SMS Spam Collection (UCI Machine Learning Repository, CC BY 4.0, Almeida and Hidalgo): 4,827 real everyday texts and 747 real spam texts. The data is not stored in this repo. Download it yourself and run every line through `src/runner.js`. At the last run (2026-12-12), 1 of 4,827 everyday texts was flagged, and 55% of that older, premium-rate-style spam was caught. That set is mostly UK spam from the 2000s, so it says little about today's scams. It is a guard against false alarms on normal chat.

A second check uses the Smishtank.com community smishing dataset (1,062 real scam texts from recent years, used with credit as its terms ask). It is kept out of this repo. Citation: Timko, D. and Rahman, M. L., "Commercial Anti-Smishing Tools and Their Comparative Effectiveness Against Modern Threats," Proceedings of the 16th ACM Conference on Security and Privacy in Wireless and Mobile Networks (WiSec), 2023. At the last run Heed gave a "worth a second look" answer to 52% of those texts. Many of the rest are a bare link with no words, which Heed cannot say much about.
