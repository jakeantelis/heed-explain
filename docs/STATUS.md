# Heed status (2026-12-13)

**Mac app today:** chat-style window (with Pin on top) and resizable menu-bar panel with clue cards, a blue "Looks like" best-guess card that names the source to check, a pause button, a Why note, a free-training button, labeled `Paste | Area | Window | Screen | Listen` chips, a live 7-bar audio level meter while listening, Settings (with Keyboard shortcuts card, Auto-clear, and opt-in Watch Downloads) and About windows, Dock-icon drag (`application(_:open:)`), and a StillSentry sibling handoff in Privacy.

**Checks:** `npm test` (23 groups — 106 everyday messages 0 flagged, 65 scam messages 65 flagged) and `Heed --selftest` pass. Finding nothing never means safe.

**Still to check by hand:** signed universal DMG on a clean second Mac & Intel Mac, macOS 13–15 live `SFSpeechRecognizer` spot-check, live Screen Recording drag helper & Call audio on a signed build, and manual VoiceOver + keyboard-only pass (`lsof -a -i` network-silence verified 0 open sockets locally).

Where things stand, for anyone picking this up.

**Working:** message (including ClickFix command-paste lures and core Spanish/French/German patterns), link, command, number, full `.eml` email (RFC 2047 headers + decoded MIME/base64 body + HTML hrefs), picture (OCR + QR + EXIF/GPS), PDF (PDFKit + locked-PDF check + scanned-invoice OCR), Office macro (`.docm`/`.xlsm`/`.pptm`), zip, `.webloc`/`.url` shortcut, `.html` attachment, `.ics` calendar invite, `.command`/`.sh`/`.scpt` script, `.mobileconfig` Apple profile, and voice-note checks; the "things to check" guide, pause card, code word tips, and printable Family Safety Card PDF (Mac & web); Mac app (menu bar, Pin on top, Dock drop, right-click text/link/image/file Services, `heed://check` URL scheme + `--check` CLI, `Control-Option-H` hotkey, download signature checker, on-device Listen live on macOS 13+ with real-time 7-bar mic level meter & speech language picker, optional call audio, optional Watch Downloads & Auto-clear, optional redirect view & RDAP domain-age lookup, Easy reading, "Who can see or hear this Mac?" page with StillSentry link); zero-network Manifest V3 browser extension (`extension/`); signed optional packs list (`web/packs.json`); MCP stdio server; GitHub Actions CI workflow (`.github/workflows/test.yml`).

**Packs:** `web/packs.json` is signed with an Ed25519 key (`node tools/sign-packs.cjs`; the private key is kept outside this repo). The page rejects an unsigned or changed list. Packs are data files only, capped at 300 MB, and every file is checked by SHA-256. Pack files themselves are not in git (`web/packs/` is ignored) and need hosting on `packs.stillsentry.com` (Cloudflare R2).

**Not done yet:** hosting pack files on `packs.stillsentry.com`; Sparkle `appcast.xml` hosting & live update test; signing/notarizing the first public DMG; real screen-reader and keyboard-only testing; flipping the GitHub repo public.

**Rules:** Heed never says something is real, fake, safe or a scam. Nothing leaves the device. No GPL or non-commercial dependencies.
