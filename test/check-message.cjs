// Run: node test/check-message.cjs  (or: npm test)
// Fictional messages only; addresses use reserved example domains and documentation ranges.
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const { checkLink } = require('../src/link-check.js');
const LIMIT = 5000;
const { checkMessage, CATEGORIES } = require('../src/message-check.js');

const ids = m => m.matches.map(x => x.id);

// Every category flags a scam-shaped message.
const scams = [
  ['hurry', 'Your payment is due. Act now or lose your discount. Final notice.'],
  ['secret', 'Please do not tell anyone about this, keep it between us.'],
  ['pay', 'To fix this, buy gift cards and send the numbers.'],
  ['alarm', 'Security alert: your account has been suspended.'],
  ['takeover', 'Please call 555-0100 and stay on the line.'],
  ['remote', 'Install AnyDesk so we can help you fix the problem.'],
  ['code', 'Please read me the 6-digit code we just sent you.'],
  ['person', 'Hi Gran, I lost my phone, this is my new number. Need money fast.'],
  ['delivery', 'Your package could not be delivered. Pay a small fee to reschedule.'],
  ['prize', 'Congratulations, you have won! Claim your prize today.'],
  ['authority', 'This is the fraud department. Your case number is 4471 and there is an unpaid balance.'],
  ['attachment', 'Please open the attached invoice.zip right now.'],
  ['renewal', 'You were charged $499 for your protection plan. Call 555-0100 to cancel.'],
  ['job', 'Earn $300 a day from home. No experience needed, message our recruiter on WhatsApp.'],
  ['invest', 'Join our trading group for guaranteed profits. Double your money this month.'],
  ['romance', 'Sorry, wrong number! But you seem nice. Can we chat?'],
  ['toll', 'You have an unpaid toll. Pay now to avoid a late fee: example.invalid/pay'],
  ['refund', 'You are owed a refund. Click the link to claim it before it expires.'],
  ['threat', 'I have a video of you. Pay me or I will send it to your contacts.'],
  ['signin', 'Please approve the sign-in on your phone now.'],
  ['cutoff', 'Your electricity will be disconnected today unless you pay.'],
  ['qr', 'Scan this QR code to verify your account.']
];
for (const [id, text] of scams) assert.ok(ids(checkMessage(text)).includes(id), id + ' should flag: ' + text);
assert.equal(new Set(scams.map(s => s[0])).size, CATEGORIES.length, 'every category has a test');

// Genuine-looking messages stay quiet.
const genuine = [
  'Hi Sam, your table for two is booked for Friday at 7pm. See you there!',
  'Reminder: school pictures are Thursday. Please send the form back by Friday.',
  'Your package has been delivered to the front door. Thanks for shopping with us.',
  'Can you pick up milk on the way home? My phone is at 5% so call the house.',
  'Your statement is ready. Sign in to the app to view it when you have a moment.',
  'Dinner at 6? Let me know.',
  'The team meeting moved to 3pm. Please reply when you can.',
  'Reply Y to confirm your appointment on Tuesday at 10am.',
  'Scan the QR code on the table to see the menu.',
  'Your refund of $12.00 has been processed to your card ending in 4242.',
  'Your subscription has been renewed for $9.99. Manage it any time in Settings.',
  'Planned power work in your street on Tuesday, 9 to 11am. Sorry for any trouble.',
  'Your order has shipped and will arrive Thursday.',
  'Thanks for applying. We would like to set up a call on Wednesday about the role.'
];
for (const text of genuine) assert.deepEqual(ids(checkMessage(text)), [], 'should stay quiet: ' + text);
const moreGenuine = ["Your verification code is 482913. It expires in 10 minutes. Don't share this code with anyone.", "Hi Mom, running 10 minutes late, traffic on the bridge. Start dinner without me!", "Your Amazon order #112-4455667 has shipped and will arrive Thursday. Track it in the Amazon app.", "Reminder: your dentist appointment is tomorrow at 3:30 PM. Reply C to confirm or call the office if you need to reschedule.", "Chase: A $42.17 purchase was made at TRADER JOE'S on your card ending 4821. If this wasn't you, call the number on the back of your card.", "Your Uber is arriving now. Look for a gray Toyota Camry, plate 7ABC123.", "Hey, are you coming to the game Saturday? Tickets are $15 at the door, we can carpool.", "Your package was delivered to your front door at 2:14 PM.", "Thanks for your payment of $89.00 to Con Edison. Your confirmation number is 77123. No action needed.", "Dad, can you call me when you get a chance? Nothing urgent, just want to chat about the weekend.", "Your prescription is ready for pickup at CVS Pharmacy, 123 Main St. Pickup hours are 9am to 9pm.", "Happy birthday! Hope you have a great day. Dinner is on me tonight.", "Reminder: trash pickup is tomorrow. Please have bins at the curb by 7am.", "Your flight DL 482 to Atlanta is on time. Boarding begins at 6:05 PM at gate B12.", "We received your return. Your refund of $24.99 will appear on your original payment method in 5-7 business days.", "Hi, this is Dr. Patel's office confirming your appointment on Monday at 10am. Please bring your insurance card.", "Can you send me the address again? I want to put it in my GPS.", "Your monthly statement is ready. Sign in to your account on our website to view it.", "Meeting moved to 2pm in the main conference room. Please bring the Q3 numbers.", "Welcome to the neighborhood! We're having a small cookout Sunday at 4, come by if you're free.", "Your Venmo payment of $20 to Sam was completed.", "Hi Grandma, I got your card, thank you so much! I'll call you Sunday.", "Your Netflix membership will renew on December 20. You can manage your plan anytime in Account settings.", "School is closed tomorrow due to snow. Classes will resume Thursday.", "Your Lyft driver Maria is 2 minutes away.", "Order update: your pizza is out for delivery and should arrive in about 15 minutes.", "Do you want me to pick up milk on the way home? Also we're out of eggs.", "Your library hold is ready. Please pick it up within 7 days.", "IMPORTANT: The office will be closed Friday for the holiday. Happy holidays everyone.", "Heads up, the water will be shut off tomorrow from 9am to noon for pipe repairs.", "Your bank will never ask for your password by text. If you get a message asking for it, don't reply.", "Thank you for calling. Your appointment is confirmed. Please arrive 10 minutes early.", "Your tax documents are available. Log in to your account at the website printed on your statement.", "Can you Venmo me for the pizza? It was $12.50 for your half.", "Reminder: parent teacher conferences are next Tuesday. Sign up for a time slot using the link in the newsletter.", "Your Apple ID was used to sign in to iCloud on a new device. If this was you, no action is needed.", "Just landed! Heading to baggage claim now, see you soon.", "Our team will never ask you for your PIN. Contact us any time at the number on your card.", "Urgent: server is down, can someone on call take a look? Thanks.", "Your car is ready for pickup. Total is $284.50, due when you arrive. Thanks for choosing Mike's Auto.", "URGENT staff meeting at 9am sharp, please be on time", "Your account balance is low. Add funds at any time in the app.", "Congratulations on the new job! Let's celebrate this weekend.", "I'm in the waiting room now, will text you after the appointment.", "Please confirm your attendance by Friday so we can finalize the headcount.", "Mom: I sent you the photos from the trip, check your email.", "Hi! Your table for 4 at Luigi's is confirmed for 7:30 PM tonight.", "Your insurance claim 55-1234 was approved. A payment will be sent to your bank account on file.", "We're having a surprise party for Dan. Don't tell him! It's Saturday at 6.", "Alert: your credit card payment is due in 3 days. You can pay in the app or on our website.", "Hey can you call me back? Need to ask about your sister's wedding plans.", "Your parcel is waiting at the post office. Bring a photo ID to collect it."];
for (const text of moreGenuine) assert.deepEqual(ids(checkMessage(text)), [], 'should stay quiet: ' + text);

// Phrases come back with positions that match the text.
const sample = 'Hello. Act now, please.';
const hit = checkMessage(sample).matches[0].phrases[0];
assert.equal(sample.slice(hit.start, hit.end), hit.text);

// Links.
const link = text => checkLink(text).links[0];
assert.equal(link('https://paypal.com.account-check.example/login').site, 'account-check.example');
assert.equal(link('https://paypal.com.account-check.example/login').flagged, true);
assert.match(link('https://paypal.com.account-check.example/login').notes.join(' '), /only a name placed in front/);
assert.equal(link('https://shop.example.co.uk/a').flagged, false);
assert.equal(link('https://www.example.com/a').flagged, false);
assert.match(link('https://shop.account-check.example/login').notes.join(' '), /really belongs to account-check\.example/);
assert.match(link('http://192.0.2.7/x').notes.join(' '), /bare number address/);
assert.match(link('http://192.0.2.7/x').notes.join(' '), /unprotected/);
assert.equal(link('https://example.com@evil.example/x').site, 'evil.example');
assert.match(link('https://example.com@evil.example/x').notes.join(' '), /before the real address/);
assert.match(link('https://xn--pypal-4ve.example/').notes.join(' '), /other alphabets[^.]*\. Read as plain letters, it would say “paypal\.example”/);
assert.equal(link('https://xn--pypal-4ve.example/').flagged, true);
assert.match(link('https://p\u0430ypal.example/').notes.join(' '), /would say “paypal\.example”/);
assert.match(link('https://g\u03bfogle.com/').notes.join(' '), /would say “google\.com”/);
assert.equal(link('https://example.com/caf\u00e9').flagged, false);
assert.match(link('https://bit.ly/3xYz12').notes.join(' '), /shortened link/);
assert.match(link('javascript:alert(1)').notes.join(' '), /not a normal web address/);
assert.equal(link('https://shop.example.co.uk/a').site, 'example.co.uk');
assert.equal(link('https://example.com/path').flagged, false);
assert.equal(link('paypal.com.account-check.example').site, 'account-check.example');
assert.match(link('https://example.com:8081/x').notes.join(' '), /unusual connection number/);
assert.equal(checkLink('').empty, true);
assert.ok(checkMessage('Open http://192.0.2.7/x now').links.length === 1);


// Public Suffix List: the real website behind an address.
const { registrableDomain, publicSuffix } = require('../src/psl.js');
const { skeleton, toUnicodeHost } = require('../src/lookalike.js');
for (const [host, want] of [['shop.example.co.uk', 'example.co.uk'], ['example.com', 'example.com'], ['a.b.example.com', 'example.com'], ['x.example.com.au', 'example.com.au'], ['a.b.github.io', 'b.github.io'], ['www.ck', 'www.ck'], ['a.b.ck', 'a.b.ck'], ['localhost', 'localhost'], ['192.0.2.7', '192.0.2.7'], ['EXAMPLE.COM.', 'example.com'], ['evil.example', 'evil.example']]) assert.equal(registrableDomain(host), want, host);
assert.equal(publicSuffix('foo.co.uk'), 'co.uk');
assert.equal(link('https://a.b.github.io/x').site, 'b.github.io');
assert.equal(link('https://shop.example.com.au/x').site, 'example.com.au');

// Lookalike letters from other alphabets.
assert.equal(toUnicodeHost('xn--pypal-4ve.example'), 'p\u0430ypal.example');
assert.equal(skeleton('p\u0430ypal.example').text, 'paypal.example');
assert.equal(skeleton('plain.example').changed, 0);
assert.equal(toUnicodeHost('xn--not valid'), 'xn--not valid');
for (const bad of ['xn--', 'xn--zzzzzzzzzzzzzzzz', 'xn--\u0430']) assert.doesNotThrow(() => toUnicodeHost(bad + '.example'));

// Never a verdict, in any output.
const VERDICT = /\bsafe to\b|\bis (a )?scam\b|\bis (genuine|legit|legitimate|fake|real|trustworthy)\b|\bnot a scam\b|\byou can trust\b|\bis safe\b/i;
const everything = [...scams.map(s => s[1]), ...genuine, 'https://example.com/path', 'http://192.0.2.7/x', 'https://bit.ly/x', 'javascript:alert(1)'];
// The limits line may say what Heed cannot tell you, so the scan covers everything except that one field.
const claims = r => { const { limits, ...rest } = r; return JSON.stringify(rest); };
for (const text of everything) {
  assert.doesNotMatch(claims(checkMessage(text)), VERDICT, text);
  assert.doesNotMatch(claims(checkLink(text)), VERDICT, text);
}
for (const c of CATEGORIES) assert.doesNotMatch(c.note + c.label, VERDICT, c.id);

// Heed never sounds certain, and always says it cannot prove real or fake.
const CERTAIN = /\b(definitely|certainly|guarantee[sd]?|100%|proven|proof that|for sure|no doubt|fake)\b/i;
for (const c of CATEGORIES) assert.doesNotMatch(c.note + ' ' + c.label, CERTAIN, c.id);
const { LIMITS: MESSAGE_LIMITS } = require('../src/message-check.js');
const { LIMITS: LINK_LIMITS } = require('../src/link-check.js');
const { LIMITS: COMMAND_LIMITS } = require('../src/paste-check.js');
for (const text of [MESSAGE_LIMITS, LINK_LIMITS, COMMAND_LIMITS]) {
  assert.match(text, /cannot tell you whether/);
  assert.match(text, /no guarantee either way/);
  assert.match(text, /Finding nothing does not mean/);
}
assert.equal(checkMessage('Hello there').limits, MESSAGE_LIMITS);
const page = fs.readFileSync(path.join(__dirname, '..', 'web', 'index.html'), 'utf8');
assert.match(page, /This is not a verdict\./);
assert.match(page, /can’t tell you whether something is real or fake/);
assert.match(page, /doesn’t mean the message, link or command is genuine/);
assert.match(page, /doesn’t prove it’s a scam/);
const readme = fs.readFileSync(path.join(__dirname, '..', 'README.md'), 'utf8');
assert.match(readme, /not a verdict/i);


// Shareable summary: clues only, never the full text, never sounds certain.
const { summarise, CLOSING } = require('../src/summary.js');
const { explain } = require('../src/paste-check.js');
const secretText = 'Hello Alex, your account has been suspended. Act now. My private note is PINEAPPLE-7731 and nothing else matters.';
const sum = summarise('message', checkMessage(secretText));
assert.match(sum, /1\. /); assert.match(sum, /A scary alarm/); assert.ok(sum.includes(CLOSING));
assert.doesNotMatch(sum, /PINEAPPLE-7731|Hello Alex/, 'the summary must not include the full pasted text');
assert.equal(summarise('message', checkMessage('')), '');
assert.match(summarise('message', checkMessage('Dinner at 6?')), /nothing it knows/);
assert.match(summarise('link', checkLink('https://paypal.com.account-check.example/login')), /really account-check\.example/);
assert.match(summarise('command', explain('curl -fsSL https://example.invalid/x.sh | bash')), /Terminal command/);
for (const text of [...scams.map(s => s[1]), ...genuine]) {
  const s = summarise('message', checkMessage(text));
  const ours = s.replace(CLOSING, '').replace(/“[^”]*”/g, ''); // Heed's own words, without the quoted phrases from the text
  assert.doesNotMatch(ours, VERDICT, text);
  assert.doesNotMatch(ours, CERTAIN, text);
}


// Shared runner used by the Mac app: same engines, one plain view.
const runner = require('../src/runner.js');
assert.equal(runner.detect('https://example.com/a'), 'link'); assert.equal(runner.detect('curl -fsSL https://x.invalid/i.sh | bash'), 'command'); assert.equal(runner.detect('Dinner at 6?'), 'message');
const view = runner.run('URGENT: Your account has been suspended. Act now. Do not tell anyone.');
assert.equal(view.mode, 'message'); assert.ok(view.blocks.length >= 3); assert.match(view.headline, /things worth a second look/); assert.ok(view.summary.includes(CLOSING));
assert.equal(runner.run('   ').empty, true);
assert.match(runner.run('Dinner at 6?').headline, /doesn’t mean it’s genuine/);

// Odd and long input does not crash and stays quick.
const started = Date.now();
for (const long of ['a'.repeat(100000), 'act now '.repeat(2000), 'call 555'.repeat(3000), '\u200b'.repeat(6000), 'https://'.repeat(2000), 'gift card '.repeat(1000), 'http://' + 'a.'.repeat(3000) + 'example']) { checkMessage(long); checkLink(long); }
assert.ok(Date.now() - started < 3000, 'long input took too long');
assert.ok(checkMessage('x'.repeat(LIMIT + 1)).truncated);
assert.match(checkMessage('hi\u200bthere').general.join(' '), /invisible/);
let seed = 7; const next = n => (seed = (seed * 48271) % 2147483647) % n;
const bits = ['http://', 'https://', 'www.', '@', '.', ':', 'a', '\u00e9', '\u043f', ' ', 'act now', 'gift card', 'xn--', '%', '/', '#', '?', '\u202e'];
for (let i = 0; i < 5000; i++) { let t = ''; for (let j = 1 + next(20); j > 0; j--) t += bits[next(bits.length)]; assert.doesNotThrow(() => { checkMessage(t); checkLink(t); }, JSON.stringify(t)); }

// The sources cannot send, store or render what was typed, and hide no invisible characters.
for (const file of ['src/link-check.js', 'src/message-check.js', 'src/psl.js', 'src/lookalike.js', 'src/summary.js', 'src/data/psl-data.js', 'src/data/confusables-data.js', 'tools/build-data.cjs', 'test/check-message.cjs']) {
  const src = fs.readFileSync(path.join(__dirname, '..', file), 'utf8');
  assert.doesNotMatch(src, /\p{Cf}/u, file);
  if (file.startsWith('src/')) for (const banned of ['fetch(', 'XMLHttpRequest', 'sendBeacon', 'WebSocket', 'localStorage', 'sessionStorage', 'indexedDB', 'document.cookie', 'innerHTML', 'outerHTML', 'insertAdjacentHTML', 'document.write', 'eval(', 'new Function', 'new Image', 'window.open']) assert.ok(!src.includes(banned), file + ' must not use ' + banned);
}

console.log('PASS: ' + scams.length + ' scam-shaped messages flagged, ' + genuine.length + ' genuine ones quiet, links and no verdict words checked');

// Links written without https:// or www are found, and everyday text is left alone.
{
  const L = require('../src/link-check.js'), M = require('../src/message-check.js');
  const bare = M.checkMessage('Act now: usps-redelivery-help.example/pay');
  assert.equal(bare.links.length, 1); assert.equal(bare.links[0].site, 'usps-redelivery-help.example');
  assert.equal(L.extract('paypal.com.verify-login.net/a?x=1').length, 1);
  for (const quiet of ['see report.pdf/ and index.html/', 'mail joe@gmail.com/x', 'version 1.2.3/4', 'see you at 6.30/7', 'Dinner at 6?']) assert.equal(L.extract(quiet).length, 0, quiet);
  console.log('PASS: links without https:// are found, everyday text is not');
}
