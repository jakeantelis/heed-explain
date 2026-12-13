# Heed status (2026-12-13)

**Mac app today:** chat-style window and resizable menu-bar panel with clue cards, a blue "Looks like" best-guess card that names the source to check, a pause button, a Why note, a free-training button, labeled `Paste | Area | Window | Screen | Listen` chips, Settings and About windows, Dock-icon drag (`application(_:open:)`), and a StillSentry sibling handoff in Privacy.

**Checks:** `npm test` (23 groups — 106 everyday messages 0 flagged, 65 scam messages 65 flagged) and `Heed --selftest` pass. Finding nothing never means safe.

**Still to check by hand:** signed universal DMG on a clean second Mac & Intel Mac, macOS 13–15 live `SFSpeechRecognizer` spot-check, live Screen Recording drag helper & Call audio on a signed build, VoiceOver pass, and network-silence check.

Where things stand, for anyone picking this up.

**Working:** message, link, command, number, full `.eml` email (headers + body + HTML hrefs), picture (OCR + QR + EXIF/GPS), PDF (PDFKit + scanned-invoice OCR), Office macro (`.docm`/`.xlsm`/`.pptm`), zip, `.webloc`/`.url` shortcut, `.html` attachment, `.ics` calendar invite, and voice-note checks; the "things to check" guide, pause card and code word tips; Mac app (menu bar, Dock drop, right-click Service, `Control-Option-H` hotkey, download signature checker, on-device Listen live on macOS 13+, optional call audio, redirect view, Easy reading, "Who can see or hear this Mac?" page with StillSentry link); signed optional packs list (`web/packs.json`); MCP stdio server; GitHub Actions CI workflow (`.github/workflows/test.yml`).

**Packs:** `web/packs.json` is signed with an Ed25519 key (`node tools/sign-packs.cjs`; the private key is kept outside this repo). The page rejects an unsigned or changed list. Packs are data files only, capped at 300 MB, and every file is checked by SHA-256. Pack files themselves are not in git (`web/packs/` is ignored) and need hosting on `packs.stillsentry.com` (Cloudflare R2).

**Not done yet:** hosting pack files on `packs.stillsentry.com`; Sparkle `appcast.xml` hosting & live update test; signing/notarizing the first public DMG; real screen-reader and keyboard-only testing; flipping the GitHub repo public.

**Rules:** Heed never says something is real, fake, safe or a scam. Nothing leaves the device. No GPL or non-commercial dependencies.
