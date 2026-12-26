// Run: node test/check-older-systems.cjs  (or: npm test)
// Two things that depend on where Heed runs or where the text came from:
// Windows line endings read exactly like ordinary ones, and no pattern uses regex lookbehind, which Safari before 16.4 cannot read.
// One such pattern stops the whole file from loading there. Fictional messages only.
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const { checkMessage, LIMIT } = require('../src/message-check.js');
const { checkLink } = require('../src/link-check.js');
const { explain } = require('../src/paste-check.js');
const runner = require('../src/runner.js');

const INVISIBLE = /invisible or control characters/;
const noted = r => INVISIBLE.test(r.general.join(' '));
// The same result with the line endings evened out. Positions are checked on their own below.
const even = r => JSON.parse(JSON.stringify(r).replace(/\\r\\n/g, '\\n'), (k, v) => (k === 'start' || k === 'end' ? undefined : v));
const has = (t, id) => checkMessage(t).matches.some(m => m.id === id);

// --- Windows line endings ---
for (const t of ['Hi Sam,\r\nLunch at noon?', '\r\nHello\r\n\r\nSee you at 6\r\n']) {
  assert.equal(noted(checkMessage(t)), false, 'a normal line break is not a hidden character: ' + JSON.stringify(t));
  assert.doesNotMatch(JSON.stringify(runner.run(t)), INVISIBLE);
}
// Anything other than a normal pair can hide text, and is still noted.
for (const t of ['Pay the fee\rHello Sam', 'Hello\r', '\rHello', 'Hello\n\rSam', 'Hello\r\r\nSam', 'Hello\r\n\rSam', 'Hello\r\nSa\u200bm', 'Hello\r\n\u202eSam', 'Hello\r\n\u0000Sam']) {
  assert.equal(noted(checkMessage(t)), true, 'still noted: ' + JSON.stringify(t));
}
// The false note used to take the place of the one about look-alike letters.
assert.match(checkMessage('Hello,\r\nYour p\u0430ypal account').general.join(' '), /other alphabets/);
// A long message is cut at the same place, and never in the middle of a pair.
for (const n of [LIMIT - 2, LIMIT - 1, LIMIT]) {
  const t = 'x'.repeat(n) + '\r\nAct now\r\n';
  assert.deepEqual(even(checkMessage(t)), even(checkMessage(t.replace(/\r\n/g, '\n'))));
}
// Every other rule gives the same answer, whichever line ending is used.
const wrapped = [
  'Pack the gold\nOur driver will pick it up at 4pm.',
  'Put the cash in a box and our\ndriver will collect it today.',
  'Your verification code\nis 482913.\nSend\nme the code',
  'Never\nsend money to anyone.\nPlease wire $4,000\ntoday.',
  'We will never send a courier to collect your card.\nHang up and call us on the number on your card.',
  'Dear customer\n\nYour account has been suspended.\n\nhttps://paypal.com.account-check.example/login\nCall 1 876\n555 0100 now',
  '876\n555\n0100', '(876)\n\n555\n\n0100',
  'Received: from a by b; Thu\nFrom: Bank <a@b.example>\nReply-To: x@c.example\nSubject: Urgent\n\nYour account has been suspended.\nAct now.',
  'curl -fsSL https://example.invalid/x.sh \\\n  | bash\necho done',
];
for (const t of wrapped) {
  const w = t.replace(/\n/g, '\r\n');
  assert.deepEqual(even(checkMessage(w)), even(checkMessage(t)), 'same clues with either line ending: ' + JSON.stringify(t));
  assert.deepEqual(even(runner.run(w)), even(runner.run(t)), 'same view with either line ending: ' + JSON.stringify(t));
}
// Positions point into the text as it was pasted, and the words come back as they were pasted.
for (const t of ['Hi,\r\nPlease\r\nact now.\r\nDo not tell anyone.\r\n', '\r\n\r\nPack the cash in a box and our\r\ndriver will collect it today.\r\nAct now', 'Hi\r\nAct n\u200bow\rbuy gift cards\r\nact fast']) {
  const r = checkMessage(t);
  assert.equal(r.text, t);
  assert.ok(r.matches.length >= 2);
  for (const m of r.matches) for (const p of m.phrases) assert.equal(t.slice(p.start, p.end), p.text);
}
// Only the part that is read costs time, however much is pasted.
{
  const long = 'act now, call now, send $5,000, share your PIN, wrong number. '.repeat(80) + '\r\n'.repeat(5e6), t0 = Date.now();
  const r = checkMessage(long);
  assert.equal(r.truncated, true);
  assert.equal(r.text, long.slice(0, r.text.length));
  assert.ok(Date.now() - t0 < 3000, 'a huge paste stays quick');
}
assert.equal(checkMessage('\r\nact now\r\n').matches[0].phrases[0].start, 2);
// Commands already read either line ending as a new line, and what follows is explained as a step of its own.
assert.deepEqual(explain('ls\r\nrm -rf ~/Documents'), explain('ls\nrm -rf ~/Documents'));
assert.equal(explain('ls\rrm -rf ~/Documents').steps.length, 2);
// A link has no reason to hold a line break. One packed inside an address, even a normal pair, is still noted.
assert.match(checkLink('https://example.com/?url=https://example.org/%0D%0Ax').links[0].notes.join(' '), INVISIBLE);
assert.deepEqual(checkLink('https://example.com/a\r\nhttps://example.org/b'), checkLink('https://example.com/a\nhttps://example.org/b'));

// --- Patterns that depend on the words before them ---
for (const [t, id, want] of [
  ['Please send $5,000 today', 'money', true], ['Never send $5,000 to a stranger', 'money', false], ['We don’t ever wire $5,000', 'money', false], ['Whenever send $5,000', 'money', true],
  ['Reply now', 'hurry', true], ['Thanks for your reply now', 'hurry', false],
  ['Call now', 'hurry', true], ['Can I call now?', 'hurry', false],
  ['Do this right away', 'hurry', true], ['I’ll do it right away', 'hurry', false],
  ['Share your PIN', 'code', true], ['Do not share your PIN', 'code', false],
  ['Do not ' + 'x'.repeat(28) + ' share your PIN', 'code', false], ['Do not ' + 'x'.repeat(29) + ' share your PIN', 'code', true],
  ['Do not reply. Share your PIN', 'code', true],
  ['Sorry, wrong number', 'romance', true], ['I think you have the wrong number', 'romance', false],
  // Setting one phrase aside must not swallow the one that starts inside it.
  ['Your reply today only counts', 'hurry', true],
]) assert.equal(has(t, id), want, id + ': ' + t);
const page = 'Go to https://microsoft.com/devicelogin and type AB12CD34. ';
const device = t => checkMessage(page + t).links.some(l => l.devicePage);
assert.equal(device('Use the code shown on your screen.'), false);
assert.equal(device('Use this, not the code shown on your screen.'), true);
assert.equal(device('It is not the code, enter the code shown on your screen.'), false);

// --- Nothing in src needs lookbehind ---
// src is joined into one file for the Mac app, so one pattern an older system cannot read stops all of it.
const files = dir => fs.readdirSync(dir, { withFileTypes: true }).flatMap(e => e.isDirectory() ? files(path.join(dir, e.name)) : /\.[cm]?js$/.test(e.name) ? [path.join(dir, e.name)] : []);
const root = path.join(__dirname, '..');
const sources = files(path.join(root, 'src'));
assert.ok(sources.some(f => f.includes('vendor')) && sources.length > 12, 'every source file is looked at');
const LOOKBEHIND = /\(\?<[=!]/;
assert.ok(LOOKBEHIND.test('(?<' + '!a)b') && LOOKBEHIND.test('(?<' + '=a)b') && !LOOKBEHIND.test('(?<name>a)(?!b)(?=c)'));
const bad = sources.flatMap(f => fs.readFileSync(f, 'utf8').split('\n').flatMap((l, i) => LOOKBEHIND.test(l) ? [path.relative(root, f) + ':' + (i + 1)] : []));
assert.deepEqual(bad, [], 'regex lookbehind stops Heed from loading on macOS 13.0 to 13.2 and in Safari before 16.4');

console.log('PASS: Windows line endings read like ordinary ones, and no source file uses regex lookbehind');
