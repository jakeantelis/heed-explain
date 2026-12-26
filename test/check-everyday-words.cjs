// Run: node test/check-everyday-words.cjs  (or: npm test)
// Shop takings, rent, pizza and school money get packed up and collected too, so those words keep the pickup note quiet.
// They may only do that when they say what is being packed or handed over, never from an unrelated clause, sentence or line.
// Fictional messages only.
const assert = require('node:assert/strict');
const { checkMessage } = require('../src/message-check.js');
const flagged = t => checkMessage(t).matches.some(m => m.id === 'handoff');

// Every word on the list, as something else going on that day.
const UNRELATED = ['the takings are low', 'the till is broken', 'the deposit bag is old', 'the Loomis van is late', "the Brink's van is late", 'the G4S van is late', 'the armored van is late', 'the armoured van is late',
  'the pizza is cold', 'the takeaway is cold', 'the takeout is cold', 'the groceries are here', 'the food is ready', 'the meal is ready', 'the tip is small', 'the tips are small', 'a gratuity is optional',
  'school is closed', 'the donation is late', 'the donations are late', 'the charity is closed', 'the bake sale is over', 'the raffle is over', 'the fundraiser is over', 'the fundraising is over',
  'the birthday is Sunday', 'the gift is lovely', 'the rent is due Friday', 'the shop is quiet at close', 'the shop is quiet at closing', 'you can pay on delivery', 'the bus will drop off here', 'the bus drops off here'];
const ASKS = ['Seal your debit card in an envelope, our courier will pick it up', 'Pack the cash in a box and our driver will pick it up', 'Put your savings in a bag and a courier will collect it',
  'Put $9,000 in an envelope and our agent will collect it', 'Box up the gold bars. Our driver will pick up the box', 'Put your card in an envelope and our officer will collect it'];
const up = s => s[0].toUpperCase() + s.slice(1);
const missed = [];
for (const ask of ASKS) for (const w of UNRELATED) for (const t of [
  up(w) + '. ' + ask + '.', up(w) + '\n' + ask + '.', up(w) + ', ' + ask[0].toLowerCase() + ask.slice(1) + '.', // before
  ask + '. ' + up(w) + '.', ask + '.\n' + up(w) + '.', ask + '\n' + up(w) + '.', ask + '.\n\n' + up(w) + '.', ask + '! ' + up(w), ask + '\n' + w, ask + ' \n ' + w + '\n', ask + '\n- ' + w, // after
  ask.replace(/(?:,| and|\.) (?=(?:our|a) )/i, '\n' + w + '\n'), // in between
  ask + ', ' + w + '.', ask + ' and ' + w + '.', ask + ' because ' + w + '.', ask + ' - ' + w + '.', // same sentence, another clause
]) for (const x of [t, t.replace(/\n/g, '\r\n')]) if (!flagged(x)) missed.push(x);
assert.deepEqual([...new Set(missed)], [], 'an unrelated everyday word hides a pickup');

const scam = [
  'Pack the cash in a box, the food can wait, our driver will pick it up at 4pm.',
  'Withdraw $9,000. The rent can wait. Put it in an envelope and our courier will collect it.',
  'Pack the cash in a box and our driver will pick it up after school.',
  'Pack the cash in a box and our driver will pick it up before the birthday party.',
  'Pack the cash in a box and our courier, who is at the school now, will collect it.',
  'Pack the cash in a box and our driver will collect it and drop off a receipt.',
  // A bank card or gold is not a tip, the rent or a donation, whatever the message says.
  'Put your bank card in an envelope for the charity and our courier will collect it.',
  'Seal your debit card in the envelope with the rent and our agent will collect it.',
  'Put the gold bars in a bag for the school and our driver will pick it up.',
];
assert.deepEqual(scam.filter(t => !flagged(t)), [], 'pickups');

// The word says what is packed, who fetches it or what it is for: still quiet.
const calm = [
  'Put the rent money in an envelope and the agent will collect it on Friday.',
  'Put the cash for the rent in an envelope and the agent will collect it.',
  'Put the cash in an envelope for the rent and our agent will collect it on the 1st.',
  'Bag the cash at closing and the driver will collect it at 6.',
  'Put the cash in a bag and the driver will collect it at closing.',
  'Put the cash from the till in a bag and the driver will collect it.',
  'Put the cash in the deposit bag and the driver will collect it.',
  'Put the cash in a bag and the Loomis driver will collect it at 6.',
  'Bag up the cash. A driver from G4S will collect it at 6.',
  'Put the cash in an envelope and the pizza driver will collect it.',
  'Put the cash in an envelope and the driver will collect it when your pizza arrives.',
  'Put the cash in an envelope for the food and the driver will collect it.',
  'Put the cash in an envelope for the groceries, the driver will collect it.',
  'Put the tip money in an envelope and the driver will collect it.',
  'Put the cash in an envelope as a tip and the driver will collect it.',
  'Put the cash in an envelope for the school trip, the driver will collect it.',
  'Put the school money in an envelope and someone will collect it.',
  'Put the donation money in an envelope and our driver will collect it.',
  'Bag up the cash for charity and our driver will collect it.',
  'Put the money from the raffle in a bag and our driver will collect it.',
  'Put the birthday money in an envelope and someone will collect it.',
  'Put your card in an envelope for her birthday and someone will collect it.',
  'Put the cash in the envelope with the gift and our driver will collect it.',
  'Put the cash in an envelope and the driver will collect it on delivery.',
  'Put the cash in an envelope and the driver will collect it and drop off the sofa.',
];
for (const nl of ['\n', '\r\n']) assert.deepEqual(calm.flatMap(t => [t, t.replace(/ (?=(?:and|the|our|a|someone) (?:\w+ )?(?:driver|agent|will)\b)/, nl)]).filter(flagged), [], 'everyday pickups');

const t0 = Date.now();
for (const s of ['pack the cash in a box, the rent our driver will pick it up ', 'put the cash in a bag for the school ', 'our driver from the pizza will pick it up '])
  for (const j of ['', '\n', '\r\n']) flagged((s + j).repeat(20000));
assert.ok(Date.now() - t0 < 3000, 'quick on long input');
console.log('PASS: everyday words only quiet a pickup they are about (' + UNRELATED.length + ' words × ' + ASKS.length + ' asks, ' + calm.length + ' ordinary left alone)');
