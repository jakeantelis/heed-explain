# Heed

**Heed is the pause before you click, tap or paste.** Paste a message, a link or a Terminal command and read, in everyday language, what to notice. Then decide for yourself.

**Heed is free and open source.** No accounts, no ads, no tracking.

> Status: early and private. Nothing here is released yet.

## What it is

- **Message:** underlines pressure signs in a text or email (hurry-up, secrecy, odd ways to pay, fake alarms and more) and explains each one.
- **Link:** shows the website a link really belongs to, and flags lookalike letters, shortened links and number addresses.
- **Command:** describes a Terminal command in plain words and points out common tricks.
- It reads text only: nothing is run, sent or saved.
- Links to short, free explanations at [stillsentry.com/learn](https://stillsentry.com/learn/).

## What it is not

Heed describes text. **It is not a verdict and not a safety check.** It can't tell you whether something is real or fake, and it gives no guarantee either way. If it finds nothing, that doesn't mean the text is genuine. If it finds something, that doesn't prove it's a scam. It can miss things or get them wrong, and it never says a message, link or command is safe. If something feels off, don't reply, click or run it. Ask someone you trust, or contact the company using a number or site you already have.

## Plans

1. A small, dependency-free JavaScript engine with tests and a web demo.
2. A free menu-bar app for Mac that uses the same engine.

## Try the tests

Needs Node 18 or newer. No packages to install.

```bash
npm test
```

The engines are plain JavaScript: `src/message-check.js`, `src/link-check.js` and `src/paste-check.js`. The tests use made-up messages, links and commands only. Open `web/index.html` in a browser to try the demo.

## Credits

Heed uses the Public Suffix List (Mozilla Public License 2.0) and Unicode confusables data (Unicode License v3) for the Link check, and the Inter typeface (SIL Open Font License 1.1). Details are in `THIRD_PARTY_NOTICES.md`.

## Licence

Code is MIT (see `LICENSE`). The names and logos are not licensed (see `TRADEMARK.md`).

Made by [StillSentry](https://stillsentry.com), an Antelis Labs product.
