<p align="center">
  <img src="brand/heed-icon.svg" alt="Heed logo: viewfinder corners around two pause bars" width="112">
</p>

<h1 align="center">Heed</h1>

<p align="center"><strong>Pause. Look closer.</strong></p>

<p align="center">
  Paste a message, link or command, or drop a picture, PDF, email, Office doc, voice note or zip.<br>
  Heed reads it on your device and points out, in plain words, what to notice. Then you decide.
</p>

<p align="center">
  Free and open source (MIT) · No account · No ads · No tracking · Nothing is saved
</p>

<p align="center">
  <img src="docs/screenshots/web-message.png" alt="Heed on the web, checking a made-up scam message" width="560">
  &nbsp;
  <img src="docs/screenshots/mac-app.png" alt="The Heed Mac app showing the same message" width="260">
</p>

> **Download:** [Heed 0.1.0 for Mac (macOS 13+, signed & notarized)](https://github.com/jakeantelis/heed-explain/releases/latest) · Free training & 50 offline browser tools at [stillsentry.com](https://stillsentry.com).

## Why Heed exists

Scams work by rushing you. A message says your account is locked, a "relative" is in trouble, a delivery needs a fee, a call tells you to stay on the line. The pressure is the trick, and it is hard to see while it is happening.

Most tools answer "is this a scam?" That is the wrong question to hand to software, because a wrong answer in either direction can hurt someone. **Heed answers a different question: what is worth noticing here?** It underlines the pressure signs in your own words, explains each one in a sentence, and suggests what to do next, like contacting the person or company using a number you already have.

Heed never says something is real, fake, safe or a scam. It gives clues, not verdicts, and it says so on every result.

Heed is a mix of education and awareness. It is not a cloud service: nothing is uploaded, nothing is stored, and it does not watch your messages or your screen in the background. It only looks at what you hand it, when you hand it (the two optional background helpers in the Mac app — a copied-text nudge and a `~/Downloads` new-file watcher — are both off by default).

## What it checks

| You give it | Heed points out |
| --- | --- |
| **A message** (text, email, chat) | Hurry-ups, secrecy, unusual ways to pay, scary alarms, requests for codes or passwords, fake "verify you're human" command-paste lures (ClickFix), someone "in trouble", too-good-to-be-true offers, and core patterns in **English, Spanish, French, and German**. Each one is underlined in your own text. |
| **A link** | The site it really belongs to, hidden redirect wrappers (`?url=`, `?q=`, Google/Facebook/Outlook SafeLinks), temporary tunnels (`trycloudflare`, `ngrok`), free-host login/form pages (`sites.google.com`, `pages.dev`, `forms.gle`), lookalike letters, shortened links (including QR shorteners), and number/IPv6 addresses. |
| **A Terminal command or script** (`.command`, `.sh`, `.scpt`) | What it does in plain words, and common tricks such as piping a download straight into a shell — read as plain text without running it. |
| **A phone number** | Which country it is from, line type, and well-known patterns such as island area codes that look like US numbers. |
| **An email (`.eml` or "show original")** | Headers (where replies really go, SPF/DKIM/DMARC, RFC 2047 display-name mismatches) **plus** the Subject, decoded MIME/base64 body text, and hidden HTML `<a href>` links. |
| **A picture or screenshot** | Words and QR codes read on your device and checked like any message, plus stored details (GPS location, camera, editing software, and content credentials on the web). |
| **A PDF** *(Mac app)* | Selectable text and clickable link targets from up to 10 pages without opening it or running scripts, flags password-locked PDFs immediately, and uses on-device OCR + QR fallback for scanned invoices. |
| **A zip or Office document** (`.zip`, `.docm`, `.xlsm`, `.docx`, `.xlsx`, `.jar`, `.apk`) | The list of names inside without unpacking: macros (`vbaProject.bin`), programs or scripts, names made to look like documents, password locks, names that reach outside the folder. |
| **Shortcuts, HTML pages, calendar invites & Apple profiles** (`.webloc`, `.url`, `.html`, `.ics`, `.mobileconfig`) | Where a shortcut really leads, password forms or embedded scripts inside saved HTML attachments, scam wording/links inside calendar invites, and root certificates / MDM / DNS-proxy payloads in `.mobileconfig` profiles — without opening or installing anything. |
| **A voice note or live call** | Words written down on your device and checked, with a live sound-level meter in the Mac app. Nothing is recorded or sent. |

When a message shows two or more pressure signs, Heed adds a short "Pause before you act" card. One button copies a plain note for someone you trust. Another copies "code word tips" or exports a **printable 1-page Family Safety Card PDF** you can fill in by hand for your fridge or wallet.

## What Heed is not

Heed describes what you give it. **It is not a verdict and not a safety check.** It can't tell you whether something is real or fake. If it finds nothing, that does not mean the message, link or command is genuine. If it finds something, that does not prove it is a scam. It can miss things or get them wrong, and it does not claim to detect computer-made voices or pictures. If something feels off, don't reply, click or run it. Ask someone you trust, or contact the company using a number or site you already have.

English primary, with core scam phrase coverage in Spanish, French, and German. Heed reads wording, not meaning. Text read from pictures and speech can contain mistakes.

## Privacy promises

- **Runs on your device.** The checking happens in your browser or in the Mac app. The web page's security policy blocks outside connections, with one exception: if you choose to add an optional download, the page fetches it from `packs.stillsentry.com`. Nothing you checked is sent with it.
- **Reads only what you give it.** It never watches your messages, files or microphone on its own. The Mac app reads the clipboard only when you press the button, unless you switch on the copied-text nudge or Watch Downloads in Settings -> Extras (both off by default; Watch Downloads only notices newly arriving risky filenames in `~/Downloads` and reads nothing until you click).
- **Saves nothing.** No history, no account, no analytics (plus an optional 10-minute Auto-clear in Settings).
- **Anything that goes beyond that is off by default** and explained in one plain sentence before you turn it on. Today that means: following a link's redirects to show where it ends up (Mac app), checking public domain registration age via RDAP (Mac app, `rdap.org`), listening to the other side of a call (Mac app, needs Screen Recording), Watch Downloads / Clipboard nudge (Mac app), and optional downloads such as a better web speech model.

## The Mac app

A small menu-bar app for macOS 13 or newer. It runs the exact same engine as the web page.

- Check a message, link, command, or Finder-copied file: press **Paste** (`⇧⌘V`), use the right-click **Check with Heed** Service, or press **Control-Option-H** in any app.
- Drop onto the window (or Heed's Dock icon) a picture, PDF, `.eml` email, Office document, `.webloc`/`.url` shortcut, `.html` page, `.ics` calendar invite, `.command`/`.sh` script, `.mobileconfig` profile, voice note, zip, app, disk image or installer. For downloads, Heed uses Apple's own tools to say who signed the file, whether Apple's notary service checked it, and where it came from. It never opens, mounts or runs the file.
- Check a **screen area** (`⇧⌘S`), a **window** or the **whole screen** once, without keeping anything.
- **Listen** (`⌘L`) writes down what the microphone hears using Apple's on-device speech engine (`SpeechAnalyzer` on macOS 26+, `SFSpeechRecognizer` with on-device recognition on macOS 13–25), with a live 7-bar sound-level meter and an on-device **Speech language** picker (English, Spanish, French, German).
- **Pin on top**, **Auto-clear when idle**, **Watch Downloads**, optional **Domain age (RDAP)** lookup on links, a **Printable Family Safety Card PDF**, **`heed://check`** URL scheme + right-click image/link/text/file Services (see [`docs/SHORTCUTS.md`](docs/SHORTCUTS.md)), and a **Keyboard shortcuts** reference card right in Settings.
- **Browser extension (`extension/`):** zero-network Manifest V3 extension for Chrome/Brave/Edge/Arc (`sh tools/build-extension.sh`) — right-click any link or text to look closer locally.
- **Privacy** (*"Who can see or hear this Mac?"*) lists the permission screens in System Settings, and offers a 1-click jump into [StillSentry](https://stillsentry.com/) if Heed's sibling Mac guard is installed.
- **Easy reading** makes words bigger and shows only the first three things.
- **Ask a friend** copies a short note you can send to someone you trust.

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

The tests use made-up messages, links and commands only. They also scan every result for forbidden verdict wording, and one test checks that everyday messages are not flagged.

## How it is built

One small JavaScript engine in `src/` does all the checking, with no dependencies and no platform calls. The web page and the Mac app (through Apple's JavaScriptCore) run the same files, so they always agree.

```
src/      the shared engine (messages, links, commands, numbers, email, files, credentials)
web/      the web page
mac/      the Mac app (Swift Package)
test/     plain Node tests and sample data
tools/    scripts that fetch or rebuild bundled pieces
docs/     development notes, spec, status, release checklist
brand/    logo files
licenses/ license texts for everything borrowed
```

Start with [`docs/DEVELOPMENT.md`](docs/DEVELOPMENT.md) for the layout and the rules the code keeps, and [`docs/SPEC.md`](docs/SPEC.md) for what each check looks for.

## Contributing

Bug fixes, wrong or unclear explanations (with a test), and new commands worth explaining are welcome. Please open an issue before starting a new feature. See [`CONTRIBUTING.md`](CONTRIBUTING.md). To report a security problem, see [`SECURITY.md`](SECURITY.md).

## Credits

- Command descriptions are adapted from [tldr-pages](https://github.com/tldr-pages/tldr) (CC BY 4.0).
- Words in pictures are read with [Tesseract.js](https://github.com/naptha/tesseract.js) (Apache-2.0).
- Speech to words on the web page uses [Transformers.js](https://github.com/huggingface/transformers.js) (Apache-2.0), [ONNX Runtime Web](https://github.com/microsoft/onnxruntime) (MIT) and OpenAI's [Whisper](https://github.com/openai/whisper) tiny English model (MIT).
- QR codes are read with [jsQR](https://github.com/cozmo/jsQR) (Apache-2.0).
- Content credentials are read with Adobe's [c2pa-web](https://github.com/contentauth/c2pa-js) (MIT), loaded only when a picture has them.
- The Link check uses the Public Suffix List (MPL-2.0) and Unicode confusables data (Unicode License v3). The typeface is Inter (SIL Open Font License 1.1).

Details and license texts are in [`THIRD_PARTY_NOTICES.md`](THIRD_PARTY_NOTICES.md) and `licenses/`.

## License

Code is MIT (see [`LICENSE`](LICENSE)). The names and logos are not licensed for reuse; see [`TRADEMARK.md`](TRADEMARK.md).

Made by [StillSentry](https://stillsentry.com), an Antelis Labs LLC product. Short, free explanations of the tricks Heed points out are at [stillsentry.com/learn](https://stillsentry.com/learn/).
