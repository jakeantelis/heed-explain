# Heed

**Heed: Pause. Look closer.** It is the moment before you click, tap or paste, plus a deeper look at what you were sent. Paste a message, a link or a Terminal command and read, in everyday language, what to notice. Then decide for yourself.

**Heed is free and open source.** No accounts, no ads, no tracking.

> Status: early and private. Nothing here is released yet.

## What it is

- **Message:** underlines pressure signs in a text or email (hurry-up, secrecy, odd ways to pay, fake alarms and more) and explains each one.
- **Link:** shows the website a link really belongs to, and flags lookalike letters, shortened links and number addresses.
- **Command:** describes a Terminal command in plain words and points out common tricks.
- **Photo:** drop a picture to see the details stored inside it, such as where and when it was taken, the camera, and any program or prompt named in the file. Handy before you share a photo. If the picture holds a QR code, Heed reads what it holds and checks it like any link or message.
- **Screenshot:** drop a screenshot of a message and Heed reads the words on your device and checks them like any message.
- **Number:** paste a phone number to see which country it is from and a few well-known patterns, such as island area codes that look like US numbers.
- **Email details:** paste an email's technical details ("show original") to see where replies go, whether the sender checks passed, and whether the name shown matches where it came from.
- **Microphone:** listen to a call or a voice for a short while, then write down the words and check them. The recording stays in memory and is never saved or sent.
- **Voice note or recording:** drop a sound file to see what is stored inside and play it, then write down the words on your device and check them. Heed does not claim to detect computer-made voices.
- **If you are unsure about a voice or a picture:** Heed says plainly that no method is foolproof, and lists things to check (the request itself, calling back on a number you already have, an in-person code word, where it came from, any record such as content credentials). When a message has two or more pressure signs it adds a short "Pause before you act" card, and a button copies a plain "family plan" you can agree ahead of time.
- It reads text only: nothing is run, sent or saved.
- Links to short, free explanations at [stillsentry.com/learn](https://stillsentry.com/learn/).

## What it is not

Heed describes what you give it. **It is not a verdict and not a safety check.** It can't tell you whether something is real or fake, and it gives no guarantee either way. If it finds nothing, that doesn't mean the text is genuine. If it finds something, that doesn't prove it's a scam. It can miss things or get them wrong, and it never says a message, link or command is safe. If something feels off, don't reply, click or run it. Ask someone you trust, or contact the company using a number or site you already have.

## How it is built

One small, dependency-free JavaScript engine in `src/` does all the checking. The web page (`web/`) and the free menu-bar app for Mac (`mac/`) both run that same engine, so they always agree. See `docs/DEVELOPMENT.md` for the layout, how to run it, and the rules the code keeps (no verdict words, nothing leaves the device, permissive licenses only).

![Heed on the web, checking a made-up scam message](docs/screenshots/web-message.png)

## Try the tests

Needs Node 18 or newer. No packages to install.

```bash
npm test
```

The engines are plain JavaScript: `src/message-check.js`, `src/link-check.js` and `src/paste-check.js`. The tests use made-up messages, links and commands only. Message, link and command checks work if you simply open `web/index.html`. Reading content credentials and writing down voice notes need the page served over http: run `python3 -m http.server` in this folder and open `http://localhost:8000/web/`. Voice to words also needs `tools/get-voice.sh` run once.

## Credits

- Command descriptions are adapted from [tldr-pages](https://github.com/tldr-pages/tldr) (CC BY 4.0).
- Words in pictures (screenshots of texts) are read with [Tesseract.js](https://github.com/naptha/tesseract.js) (Apache-2.0).
- Voice notes can be written down on the device with [Transformers.js](https://github.com/huggingface/transformers.js) (Apache-2.0), [ONNX Runtime Web](https://github.com/microsoft/onnxruntime) (MIT) and OpenAI's [Whisper](https://github.com/openai/whisper) tiny English model (MIT / Apache-2.0). Run `tools/get-voice.sh` once to install them.
- QR codes in pictures are read with [jsQR](https://github.com/cozmo/jsQR) (Apache-2.0).
- Content credentials in pictures are read with Adobe's [c2pa-web](https://github.com/contentauth/c2pa-js) (MIT), loaded only when a picture has them.

Heed uses the Public Suffix List (Mozilla Public License 2.0) and Unicode confusables data (Unicode License v3) for the Link check, and the Inter typeface (SIL Open Font License 1.1). Details are in `THIRD_PARTY_NOTICES.md`.

## Mac app (prototype)

`mac/` is a small menu-bar app that runs the exact same engine files through Apple's JavaScriptCore, so the web page and the app always behave alike. Build it with `mac/build.sh`. It reads the clipboard only when you press the button. It also reads a picture you choose, drop, or copy (such as a screenshot of a message): Apple's Vision framework finds a QR code or the words in it on your Mac, with nothing to download, and then the normal checks run. Messages, links, commands, phone numbers and email details all work. **Downloads:** drop or choose a downloaded app (`.app`), disk image (`.dmg`) or installer (`.pkg`) and Heed uses Apple's own tools (`codesign`, `spctl`, `pkgutil`) to say, in plain words, who signed it, whether Apple's notary service checked it, whether anything changed after signing, and where it was downloaded from. It never opens, mounts or runs the file.

**Right-click:** `mac/make-app.sh` builds `mac/dist/Heed.app`. Once it sits in Applications and is open, Heed adds a "Check with Heed" entry to the Services menu (right-click selected text, or a file in Finder). The result opens in a small panel next to your mouse pointer (Esc or a click elsewhere closes it). If the entry does not show up, log out and in, or run `/System/Library/CoreServices/pbs -update`. The build is signed ad hoc for your own Mac; sharing it needs proper Developer ID signing and notarising.

**Listen live (macOS 26 or newer):** press "Listen live", let macOS allow the microphone, and Heed writes down what it hears as it is said, using Apple's on-device speech engine, and updates its notes as you go. Nothing is recorded or sent. It only hears what your microphone hears (a call on speaker, for example), and it checks what is said, not whether a voice is real. Tell anyone on the call that you are listening. In our test on made-up phone-quality clips, Apple's engine caught about 88% of the scam-related words, close to Whisper base (90%) and ahead of Whisper tiny (84%); real calls will be harder.

![The Heed Mac app](docs/screenshots/mac-app.png)

Not in the Mac app yet: voice notes from files, photo details and content credentials.

Run the self-test with `mac/.build/debug/HeedMac --selftest` after building.

## License

Code is MIT (see `LICENSE`). The names and logos are not licensed (see `TRADEMARK.md`).

Made by [StillSentry](https://stillsentry.com), an Antelis Labs product.
