# Heed status (2026-12-12)

**Mac app today:** chat-style window with the message box at the bottom, clue cards, a "Looks like" best guess that names the source to check, a pause button, a Why note, a free-training button, Settings and About windows, a Mac menu bar, and a menu bar panel that pops out.

**Checks:** `npm test` (19 groups) and `Heed --selftest` pass. On 4,827 everyday texts about 0.7% get a flag; on 250 made-up scam lines about 6 in 10 are flagged. Finding nothing never means safe.

**Still to check by hand:** menu bar clicks, drag overlay, permission drag card, listen live and call audio, popovers, screen reader.

Where things stand, for anyone picking this up.

**Working:** message, link, command, number, email-details, picture and voice-note checks; the "things to check" guide, pause card and code word tips; Mac app (menu bar, right-click Service, download checker, Listen live on macOS 26+; optional call audio, redirect view, Easy reading, "Who can see or hear this Mac?" page); optional downloads ("packs") with a one-time explainer popup, a signed pack list and a better speech model as the first pack. `npm test` passes (16 groups) and the Mac `--selftest` passes.

**Packs:** `web/packs.json` is signed with an Ed25519 key (`node tools/sign-packs.cjs`; the private key is kept outside this repo). The page rejects an unsigned or changed list. Packs are data files only, capped at 300 MB, and every file is checked by SHA-256. Pack files themselves are not in git (`web/packs/` is ignored); where they will be hosted is not decided.

**Not done yet:** a Packs screen in the Mac app; real screen-reader and keyboard-only testing; an AI-voice detector pack (being measured first; it would be an optional hint only); hosting for pack files; larger tests with real messages.

**Rules:** Heed never says something is real, fake, safe or a scam. Nothing leaves the device. No GPL or non-commercial dependencies.
