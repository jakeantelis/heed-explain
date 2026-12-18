const assert = require('node:assert/strict');
const { checkNumber, findNumbers, LIMITS } = require('../src/phone-check.js');
const H = require('../src/header-check.js'); const { checkLink } = require('../src/link-check.js');
const all = o => JSON.stringify(o).X;

// Numbers
const j = checkNumber('+1 876 555 0100'); assert.equal(j.numbers.length, 1); assert.equal(j.numbers[0].flagged, true); assert.match(j.numbers[0].notes.join(' '), /Jamaica/);
const us = checkNumber('+1 (415) 555-0100'); assert.equal(us.numbers[0].flagged, false); assert.match(us.numbers[0].notes.join(' '), /shared by the United States/);
const uk = checkNumber('+44 20 7946 0958'); assert.match(uk.numbers[0].notes.join(' '), /United Kingdom/); assert.equal(uk.numbers[0].flagged, false);
assert.equal(checkNumber('+44 909 879 0000').numbers[0].flagged, true);
assert.equal(checkNumber('+882 16 1234 5678').numbers[0].flagged, true);
assert.match(checkNumber('0044 20 7946 0958').numbers[0].notes.join(' '), /United Kingdom/);
assert.match(checkNumber('555 123 4567').numbers[0].notes.join(' '), /no country code/);
assert.equal(checkNumber('hello').numbers.length, 0); assert.equal(checkNumber('').empty, true);
assert.equal(findNumbers('Meet on 2026-12-11 or 11/12/2026, order 12345').length, 0);
assert.equal(findNumbers('Call +1 809 555 0100 or +1 809 555 0100 now').length, 1);
for (const junk of ['+'.repeat(500), '9'.repeat(5000), '(((((', '+0000000000000000000000']) checkNumber(junk);

// Email headers
const raw = `Return-Path: <bounce@mailer.example.net>
Received: from mail.example.net (mail.example.net [203.0.113.5]) by mx.example.org; Thu, 11 Dec 2026 10:00:00 +0000
Received: from [10.0.0.2] by mail.example.net; Thu, 11 Dec 2026 09:59:59 +0000
Authentication-Results: mx.example.org; spf=fail smtp.mailfrom=mailer.example.net; dkim=none; dmarc=fail header.from=paypal.com
From: "paypal.com support" <help@paypa1-secure.example>
Reply-To: <collect@other-domain.example>
Subject: Action needed on your account
Message-ID: <abc@mailer.example.net>

Hello`;
assert.equal(H.looksLikeHeaders(raw), true); assert.equal(H.looksLikeHeaders('Hi Sam,\nFrom: me\nlunch at 12?'), false);
const r = H.checkHeaders(raw, d => checkLink('https://' + d).links[0]);
const notes = r.notes.join(' ');
assert.match(notes, /different address \(collect@other-domain\.example\)/); assert.match(notes, /SPF[^.]*: fail/); assert.match(notes, /DMARC[^.]*: fail/);
assert.match(notes, /name shown/); assert.ok(r.flagged >= 3); assert.equal(r.facts.find(f => f[0] === 'Passed through')[1], '2 mail servers');
const good = H.checkHeaders(`Received: from a by b; x\nAuthentication-Results: mx; spf=pass; dkim=pass; dmarc=pass\nFrom: Sam <sam@example.com>\nSubject: Lunch\nMessage-ID: <1@example.com>`);
assert.equal(good.flagged, 0); assert.match(good.notes.join(' '), /sender checks passed/);
// Display-name spoofing with a suffix look-alike domain (evilpaypal.com pretending to be paypal.com) must still be caught.
const spoof = H.checkHeaders(`Received: from a by b; x\nReceived-SPF: fail (mx: domain of evilpaypal.com)\nFrom: "paypal.com" <alert@evilpaypal.com>\nSubject: Verify\nMessage-ID: <2@evilpaypal.com>`);
assert.match(spoof.notes.join(' '), /name shown/);
assert.match(spoof.notes.join(' '), /SPF[^.]*: fail/);
assert.doesNotMatch(spoof.notes.join(' '), /sender checks passed/);
const perm = H.checkHeaders(`Received: from a by b; x\nAuthentication-Results: mx; spf=permerror\nFrom: Sam <sam@example.com>\nSubject: Test\nMessage-ID: <3@example.com>`);
assert.match(perm.notes.join(' '), /SPF[^.]*: permerror/);
assert.doesNotMatch(perm.notes.join(' '), /sender checks passed/);
for (const junk of ['', 'x', 'From: \u0000\u202e', 'Received: ' + 'a'.repeat(300000)]) H.checkHeaders(junk);

// Wording: never certain, never a verdict.
const text = all([j, us, uk, r, good]) + LIMITS + H.LIMITS;
assert.ok(!/\b(definitely|guaranteed|certainly)\b/i.test(text), text);
assert.ok(!/\bis (a |an )?(scam|fake|fraud|genuine|safe)\b/i.test(all([j, r, good])), 'no verdicts');
// Line types and numbering rules (libphonenumber): each kind says its own thing; the default US case is covered first.
{ const D = require('../src/phone-check.js').describe; const words = t => D(t).notes.join(' ');
  assert.match(words('(201) 555-0123'), /no country code/);                                   // default (US-style) number, no country code
  assert.doesNotMatch(words('(201) 555-0123'), /do not match a real numbering pattern/);       // a real-looking US number is not called odd
  assert.match(words('+1 800 555 0199'), /toll-free/);
  assert.match(words('+1 (900) 555-0123'), /premium-rate/); assert.equal(D('+1 (900) 555-0123').flagged, true);
  assert.match(words('+44 9061 234567'), /premium-rate/); assert.equal(D('+44 9061 234567').flagged, true);
  assert.match(words('+44 70 1234 5678'), /personal number/);
  assert.match(words('+1 202 055 0000'), /do not match a real numbering pattern/);             // too many/too few real digits for the country
  assert.equal(D('+1 800 555 0199').flagged, false);                                          // toll-free alone is not flagged
  assert.doesNotMatch(words('+1 800 555 0199') + words('+44 9061 234567'), /\b(is a scam|fake|safe)\b/i); }
console.log('PASS: phone numbers and email details described in plain words, no verdicts, junk survived');
assert.equal(checkNumber('+1 658 555 0100').numbers[0].flagged, true); // Jamaica's second area code
