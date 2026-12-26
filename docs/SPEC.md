# Heed spec

Heed is a pause and a closer look before you click, tap or paste. It reads text on your device and says, in plain words, what to notice. It never runs anything, never sends anything, and never says something is safe.

## Principles
- **Not a verdict.** Heed cannot tell you whether something is real or fake and gives no guarantee either way. Finding nothing does not mean genuine; finding something does not prove a scam. This is stated in every result and tested.
- **Describe, never approve.** No "safe" and no "scam" verdicts. Say what to notice and why. A test fails if any output contains verdict words.
- **Plain words.** Short sentences, calm tone, no fear language.
- **Text only.** Heed reads pasted text. It opens, runs and fetches nothing.
- **Nothing leaves the device.** No accounts, no tracking, no network calls. A test fails if the engine uses a network, storage or HTML-injection API.
- **Say what it can't tell.** When Heed does not recognize a pattern it says so, and that this does not mean the text is fine. The limits line is always shown.
- **Real messages sometimes do these things too.** Wording allows for that: "worth a second look", never "this is a scam".

## Modes
1. **Message:** pasted text or email. Heed underlines phrases and explains each in a short note.
2. **Link:** the real website behind a link, lookalike letters from other alphabets, shortened links (including QR shorteners), number/IPv6 addresses, an `@` before the real address, unusual ports and unprotected `http`.
3. **Command:** Terminal commands (and `.command`/`.sh`/`.scpt` scripts), described step by step without running them.
4. **Number:** phone numbers (country, line type, island/premium area codes).
5. **Email details:** raw email headers and full `.eml` files (RFC 2047 headers, SPF/DKIM/DMARC, Reply-To mismatch, plus decoded MIME/base64 body text and `<a href>` links).
6. **Files, pictures & voice:** on-device inspection of screenshots (OCR, QR, EXIF/GPS, web content credentials), PDFs (Mac), zips & Office macro docs, `.webloc`/`.url` shortcuts, `.html` pages, `.ics` invites, `.mobileconfig` Apple profiles, Mac downloads (codesign/notary/quarantine), and voice notes/live calls.

## Message check: categories
Each category has a plain label, a short original note and a Learn topic on stillsentry.com (`https://stillsentry.com/learn/#<id>`).

| Label | Plain note | Learn id |
|---|---|---|
| Hurry up | Real organizations rarely need an answer this minute. Rushing is a way to stop you from thinking it over. | `attack-phishing` |
| Keep it secret | Being asked to keep quiet stops the people who could help you check. | `attack-spear` |
| Unusual ways to pay | Few real bills or fees are paid this way, and payments made this way are hard to get back. | `attack-bec` |
| A scary alarm | Alarms are used to make you click before you check. | `attack-phishing` |
| Take over the conversation | A phone number or contact inside a message may not belong to who it claims. Use a number you already have. | `attack-fake-support` |
| Let us onto your computer | Giving someone remote access lets them control your computer. | `remote-access-sessions` |
| Asks for private details | Card numbers, bank logins, ID and dates of birth are what someone needs to use your money or your name. If you think it could be genuine, go to the company or person yourself, using a website or number you already have. | `attack-phishing` |
| Asks you to paste and run something | Pasting into Run, Terminal or a box like them runs a command on your computer, and it may not be the text you were shown. If a page or message told you to do this, close it. A real “are you human” check works inside the page and doesn’t need this. | `web-paste` |
| Asks for a code or password | A code sent to you is meant for you only. No genuine company needs you to read it back to them. | `safety-passwords` |
| Someone you know in trouble | Check with the person using a number you already have, not the one in the message. | `attack-spear` |
| Delivery or payment trouble | Go to the company’s own app or website by typing it yourself, not through this message. | `attack-phishing` |
| Too good to be true | Prizes you did not enter for and sure-thing offers are a common hook. | `attack-too-good` |
| Claims to be an authority | Anyone can claim a title. Check by calling the number you already have for that organization. | `attack-bec` |
| A charge you don’t recognize | Messages about a charge you don’t recognize sometimes ask you to call a number to cancel it. Check your own account or card statement instead of calling the number in the message. | `attack-vishing` |
| A job that sounds easy | Easy money for little work, no experience needed, or moving the chat to a messaging app can be signs of a job-offer scam. Real jobs sometimes pay well too, so check the company yourself. | `web-job-scams` |
| Investment promises | Promises that you can’t lose, or a private group that says it will grow your money, are often seen in investment scams. Real investments can lose money. | `web-investment` |
| A friendly stranger | A “wrong number” that turns into friendly chat, or someone far away who needs money for a trip, can be how scam conversations start. It is fine not to reply. | `web-romance` |
| An unpaid toll or fine | Texts about unpaid tolls, tickets or fines sometimes lead to payment pages that are not the real one. Check on the official site by typing the address yourself. | `attack-smishing` |
| A refund you didn’t ask for | Real refunds go back to how you paid. They never need you to send money, or click a link, first. | `attack-phishing` |
| A threat to share something | Threats like this are often sent to many people at once. You don’t have to answer or pay. If it worries you, talk to someone you trust. | `web-sextortion` |
| Asks you to approve a sign-in | If you did not just try to sign in, do not approve it. Approval prompts that keep arriving are a known way to wear people down. | `web-push-spam` |
| A threat to cut something off | Threats to shut off power, benefits or service are used to rush you into paying. Contact the company using a number you already have. | `attack-phishing` |
| Scan this code | A QR code hides the address it opens. Be careful with codes that ask you to verify, pay or sign in. | `web-qr` |
| An attachment you didn’t expect | Don’t open attachments you were not expecting, even if they look like a bill or a document. | `attack-malware` |
| Handing cash, gold or a card to someone | Someone coming to collect cash, gold or your bank card is a known trick. Your bank or the police would not normally ask for this. | `attack-fake-support` |
| Adding a card to a phone wallet | A message asking you to add a card to a phone wallet can be a way to move your money. Open your bank’s own app instead. | `attack-smishing` |

Links also get two extra explanations: pages for signing in another device (a code someone else sent you can sign them in), and `applescript:` links, where the script inside is shown and any `do shell script` command is explained. Nothing is run.

## Tests
- Fictional messages only (reserved example domains, documentation phone and IP ranges).
- Every category must flag a scam-shaped message. Genuine-looking messages (a booking, a school note, a family text, a real refund notice, a menu QR code) must stay quiet.
- Fuzz and very long input must not crash or slow down. Invisible and lookalike characters are flagged.

## Data used
The Link check uses the Public Suffix List and Unicode confusables data. See `THIRD_PARTY_NOTICES.md`.
