<p align="center">
  <img src="brand/heed-icon.svg" alt="Heed logo: viewfinder corners around two pause bars" width="96">
</p>

<h1 align="center">Heed</h1>

<p align="center"><strong>Pause. Look closer.</strong></p>

<p align="center">
  Free, offline-first Mac &amp; web tool that spots scam clues in messages, links, files, commands, and live calls — in plain words, so you can decide calmly.
</p>

<p align="center">
  <a href="https://github.com/jakeantelis/heed-explain/releases/latest"><img src="https://img.shields.io/github/v/release/jakeantelis/heed-explain?style=flat-square&color=4574f5&label=Download%20Mac%20App" alt="Download Mac App"></a>
  <a href="https://github.com/jakeantelis/heed-explain/actions/workflows/test.yml"><img src="https://img.shields.io/github/actions/workflow/status/jakeantelis/heed-explain/test.yml?branch=main&style=flat-square&label=Tests" alt="Tests"></a>
  <a href="LICENSE"><img src="https://img.shields.io/badge/License-MIT-2ea043?style=flat-square" alt="MIT License"></a>
  <img src="https://img.shields.io/badge/macOS-13%20Ventura%2B-1f2937?style=flat-square" alt="macOS 13 Ventura+">
  <img src="https://img.shields.io/badge/Network-Zero%20by%20default-1f2937?style=flat-square" alt="Zero network by default">
</p>

<p align="center">
  <strong><a href="https://github.com/jakeantelis/heed-explain/releases/latest">Download Heed 0.1.5 for Mac (Signed &amp; Notarized)</a></strong>
  &nbsp;·&nbsp;
  <a href="https://stillsentry.com/heed/">Heed Overview</a>
  &nbsp;·&nbsp;
  <a href="https://stillsentry.com/training/">Free Training</a>
  &nbsp;·&nbsp;
  <a href="https://stillsentry.com/tools/">Offline Web Tools</a>
</p>

<p align="center">
  <img src="docs/screenshots/heed-demo.gif" alt="Heed for Mac animated walkthrough: welcome screen, look-alike link breakdown, Terminal command explanation, and urgent bank code-readback clues" width="840">
</p>

---

## Why Heed exists — the layer antivirus isn’t focused on

Enterprise antivirus, EDR, firewalls, and email gateways from major security vendors are genuinely great at what they were built for: **blocking known malware, bad hashes, and known malicious infrastructure on the machine.**

Modern scams walk straight around that layer by attacking **the rushed human moment instead**:

1. **AI erased the old giveaways.** AI-written phishing texts, emails, and cloned-voice calls have spotless grammar and carry **zero malware** for antivirus to scan.
2. **They happen outside the corporate perimeter.** Personal SMS, phone calls, WhatsApp, paper QR codes, and legitimate cloud pages (`sites.google.com`, `pages.dev`, `forms.gle`, temporary tunnels) rarely look malicious to a network filter.
3. **The attacker gets *you* to bypass your own defenses.** Reading back a 6-digit MFA code on a call, wiring money to a "relative in trouble", or pasting a fake *"verify you are human"* `curl ... | sh` command into Terminal yourself — no traditional antivirus stops a human from authorizing an action they were pressured into taking.
4. **Clues beat binary verdicts.** Most consumer tools try to answer *"is this a scam?"* — a red-or-green guess that hurts people whenever it is wrong. **Heed answers a calmer, more honest question: *what is worth noticing here?*** It underlines the pressure tactics in your own words, reveals who actually owns a link, explains commands and files without running them, and reminds you how to verify at the source.

Heed is **not** a replacement for antivirus or endpoint security — it covers the human decision layer right in front of them. It never says something is real, fake, safe, or a scam. It gives **clues, never verdicts**, and says so on every result.

<p align="center">
  <img src="docs/graphics/security-layers.svg" alt="Three practical security layers: AV/EDR protects the machine; Heed and free training protect the human pressure moment; StillSentry watches what is already on your Mac." width="860">
</p>

---

## How Heed works

<p align="center">
  <img src="docs/graphics/how-it-works.svg" alt="Three-step on-device pipeline: Step 1 hand Heed one item; Step 2 quiet local inspection with zero uploads; Step 3 plain-English clues, then you decide." width="860">
</p>

## Live calls &amp; static web app

<table>
  <tr>
    <td align="center" width="44%">
      <img src="docs/screenshots/mac-listening.png" alt="Heed for Mac listening live on speaker with 7-bar mic level meter and caption ticker" width="330"><br>
      <sub><strong>Listen live on Mac:</strong> on-device speech-to-text, 7-bar mic meter, and live caption ticker for calls on speaker.</sub>
    </td>
    <td align="center" width="56%">
      <img src="docs/screenshots/web-message.png" alt="Heed static web app checking a made-up scam message" width="430"><br>
      <sub><strong>Static web preview:</strong> runs the exact same zero-dependency engine right in any browser with strict CSP.</sub>
    </td>
  </tr>
</table>

---

## Part of the free StillSentry ecosystem

Everything works completely on its own — **zero accounts, zero lock-in, zero telemetry, zero nagging**:

| Tool | What layer it covers | Cost &amp; license |
| --- | --- | --- |
| **[Heed](https://github.com/jakeantelis/heed-explain)** *(this repo)* | **Before you act:** spot pressure tactics, look-alike domains, risky files, and commands on-device before clicking, replying, paying, or running. | Free · MIT open source |
| **[Free Training &amp; Offline Browser Tools](https://stillsentry.com/training/)** | **Build the habit when calm:** 31 short scam-spotting lessons, 35 interactive swipe cards, plain-English guides, and [zero-upload browser tools](https://stillsentry.com/tools/). | Free · No account |
| **[StillSentry for Mac](https://stillsentry.com/mac/)** | **Already on your Mac:** local visibility into which apps use your microphone, camera, or system audio right now, which apps have Screen Recording permission, AI/MCP exposure, and a sealed Linux VM Sandbox. | Free for personal use (Open Beta) |

---

## What Heed checks

| You give it | Heed points out |
| --- | --- |
| **A message** (text, email, chat) | Hurry-ups, secrecy, unusual ways to pay, scary alarms, requests for codes or passwords, fake "verify you're human" command-paste lures (ClickFix), someone "in trouble", too-good-to-be-true offers, and core patterns in **English, Spanish, French, and German**. Each one is underlined in your own text. |
| **A link** | The site it really belongs to, hidden redirect wrappers (`?url=`, `?q=`, Google/Facebook/Outlook SafeLinks), temporary tunnels (`trycloudflare`, `ngrok`), free-host login/form pages (`sites.google.com`, `pages.dev`, `forms.gle`), lookalike letters, shortened links (including QR shorteners), and number/IPv6 addresses — with 1-click **Copy safe text** (defanged links). |
| **A Terminal command or script** (`.command`, `.sh`, `.scpt`) | What it does in plain words, and common tricks such as piping a download straight into a shell — read as plain text without running it. |
| **A phone number** | Which country it is from, line type, and well-known patterns such as island area codes that look like US numbers. |
| **An email (`.eml` or "show original")** | Headers (where replies really go, SPF/DKIM/DMARC, RFC 2047 display-name mismatches) **plus** the Subject, decoded MIME/base64 body text, and hidden HTML `<a href>` links. |
| **A picture or screenshot** | Words and QR codes read on your device and checked like any message, plus stored details (GPS location, camera, editing software, and content credentials on the web). |
| **A PDF** *(Mac app)* | Selectable text and clickable link targets from up to 10 pages without opening it or running scripts, flags password-locked PDFs immediately, and uses on-device OCR + QR fallback for scanned invoices. |
| **A zip or Office document** (`.zip`, `.docm`, `.xlsm`, `.docx`, `.xlsx`, `.jar`, `.apk`) | The list of names inside without unpacking: macros (`vbaProject.bin`), programs or scripts, names made to look like documents, password locks, names that reach outside the folder. |
| **Shortcuts, HTML/SVG pages, calendar invites &amp; Apple profiles** (`.webloc`, `.url`, `.html`, `.svg`, `.ics`, `.mobileconfig`) | Where a shortcut really leads, password forms or embedded scripts inside saved HTML/SVG attachments, scam wording/links inside calendar invites, and root certificates / MDM / DNS-proxy payloads in `.mobileconfig` profiles — without opening or installing anything. |
| **A voice note or live call** | Words written down on your device and checked, with a live 7-bar sound-level meter in the Mac app. Nothing is recorded or sent. |

When a message shows two or more pressure signs, Heed adds a short **"Pause before you act"** card. One button copies a plain note for someone you trust. Another copies code word tips or exports a **printable 1-page Family Safety Card PDF** you can fill in by hand for your fridge or wallet.

## What Heed is not

Heed describes what you give it. **It is not a verdict and not a safety check.** It can't tell you whether something is real or fake. If it finds nothing, that does not mean the message, link or command is genuine. If it finds something, that does not prove it is a scam. It can miss things or get them wrong, and it does not claim to detect computer-made voices or pictures. If something feels off, don't reply, click or run it. Ask someone you trust, or contact the company using a number or site you already have.

English primary, with core scam phrase coverage in Spanish, French, and German. Heed reads wording, not meaning. Text read from pictures and speech can contain mistakes.

## Privacy promises

- **Runs on your device.** The checking happens in your browser or in the Mac app. The web page's security policy blocks outside connections, with one exception: if you choose to add an optional download, the page fetches it from `packs.stillsentry.com`. Nothing you checked is sent with it.
- **Reads only what you give it.** It never watches your messages, files or microphone on its own. The Mac app reads the clipboard only when you press the button, unless you switch on the copied-text nudge or Watch Downloads in Settings → Privacy & Extras (both off by default; Watch Downloads only notices newly arriving risky filenames in `~/Downloads` and reads nothing until you click).
- **Saves nothing.** No history, no account, no analytics (plus an optional 10-minute Auto-clear in Settings).
- **Anything that goes beyond that is off by default** and explained in one plain sentence before you turn it on: following a link's redirects (Mac app, IP-pinned against local-network SSRF), checking public domain registration age via RDAP (Mac app, `rdap.org`), listening to the other side of a call (Mac app, needs Screen Recording), Watch Downloads / Clipboard nudge (Mac app), and optional downloads such as a better web speech model.

## The Mac app

A small menu-bar & window app for **macOS 13 Ventura or newer** (Universal Apple Silicon + Intel, Developer ID signed & Apple notarized). It runs the exact same engine as the web page.

- **Install:** Download `Heed-0.1.5.dmg` from [Releases](https://github.com/jakeantelis/heed-explain/releases/latest) and drag **Heed** to **Applications**.
- **Check fast:** Press **Paste** (`⇧⌘V`), use the right-click **Check with Heed** Service, or press **Control-Option-H** in any app.
- **Drop files:** Drop onto the window (or Heed's Dock icon) a screenshot, PDF, `.eml`, `.rtf`, Office doc, `.webloc`/`.url`, `.html`/`.svg`, `.ics`, `.command`/`.sh`/`.scpt`, `.mobileconfig`, voice note, zip, app, DMG, or PKG. For downloads, Heed uses Apple's own tools to check code signatures, Apple notarization, and quarantine origin without ever opening, mounting, or running the file.
- **Screen &amp; live calls:** Click **Screen ▾** (or `⇧⌘S`) to read an area, window, or full screen once without saving; press **Listen** (`⌘L`) for on-device speech-to-text (`SpeechAnalyzer` on macOS 26+, `SFSpeechRecognizer` on-device on macOS 13–25) with a 7-bar mic meter and language picker (EN/ES/FR/DE).
- **Automations &amp; companions:** `heed://check` URL scheme + Apple Shortcuts ([`docs/SHORTCUTS.md`](docs/SHORTCUTS.md)), zero-network Manifest V3 browser extension (`extension/`), and a local stdio MCP server (`mcp/server.js`).

Build it yourself (needs Xcode command line tools):

```bash
cd mac
./build.sh                         # builds and runs nothing
.build/debug/HeedMac --selftest    # checks the engine inside the app
./make-app.sh                      # makes mac/dist/Heed.app (signed for this Mac only)
```

## Try the web page

The page works from any static host. It loads its scripts from `src/`, so serve the repository root:

```bash
python3 -m http.server -d .
# then open http://localhost:8000/web/
```

Message, link and command checks even work by opening `web/index.html` directly. Pictures, content credentials and speech need the page served over `http`. For speech on the web page, run `sh tools/get-voice.sh` once to fetch the on-device speech engine and model (about 60 MB, not stored in this repository).

## Run the tests

Needs Node 18 or newer. There is nothing to install.

```bash
npm test
```

The 18 test files use made-up messages, links and commands only. One checks that 106 everyday messages get no note and that 65 scam-style messages do. Heed's rules were written with those messages in mind, so this shows that nothing broke. It does not show how many real scams Heed catches. Heed will miss some, so a message with no note can still be a scam.

## How it is built

One small JavaScript engine in `src/` does all the checking, with no dependencies and no platform calls. The web page, browser extension, MCP server, and Mac app (through Apple's JavaScriptCore) all run the same files, so they always agree.

```
src/        the shared engine (messages, links, commands, numbers, email, files, credentials)
web/        the static web app
mac/        the Mac app (Swift Package)
extension/  zero-network Manifest V3 browser extension
mcp/        local stdio MCP server
test/       plain Node test suites and sample data
tools/      build scripts for site, extension, and bundled pieces
docs/       spec, status, shortcuts, screenshots, graphics
brand/      logo files
licenses/   license texts for everything borrowed
```

Start with [`docs/DEVELOPMENT.md`](docs/DEVELOPMENT.md) for the layout and the rules the code keeps, and [`docs/SPEC.md`](docs/SPEC.md) for what each check looks for.

## Contributing

Bug fixes, wrong or unclear explanations (with a test), and new commands worth explaining are welcome. Please open an issue before starting a new feature. See [`CONTRIBUTING.md`](CONTRIBUTING.md). To report a security problem, see [`SECURITY.md`](SECURITY.md).

## Credits

- Mac app auto-updates use [Sparkle](https://sparkle-project.org/) (MIT).
- Command descriptions are adapted from [tldr-pages](https://github.com/tldr-pages/tldr) (CC BY 4.0).
- Words in pictures are read with [Tesseract.js](https://github.com/naptha/tesseract.js) (Apache-2.0).
- Speech to words on the web page uses [Transformers.js](https://github.com/huggingface/transformers.js) (Apache-2.0), [ONNX Runtime Web](https://github.com/microsoft/onnxruntime) (MIT) and OpenAI's [Whisper](https://github.com/openai/whisper) tiny English model (MIT).
- QR codes are read with [jsQR](https://github.com/cozmo/jsQR) (Apache-2.0).
- Content credentials are read with Adobe's [c2pa-web](https://github.com/contentauth/c2pa-js) (MIT), loaded only when a picture has them.
- The Link check uses the Public Suffix List (MPL-2.0) and Unicode confusables data (Unicode License v3). The typeface is Inter (SIL Open Font License 1.1).

Details and license texts are in [`THIRD_PARTY_NOTICES.md`](THIRD_PARTY_NOTICES.md) and `licenses/`.

## License

Code is MIT (see [`LICENSE`](LICENSE)). The names and logos are not licensed for reuse; see [`TRADEMARK.md`](TRADEMARK.md).

Made by [StillSentry](https://stillsentry.com) (Antelis Labs LLC). Free scam-spotting training at [stillsentry.com/training](https://stillsentry.com/training/) and 50 offline browser tools at [stillsentry.com/tools](https://stillsentry.com/tools/).
