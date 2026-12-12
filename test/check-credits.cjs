// Keeps the credits honest: every borrowed library, data file and model is named in THIRD_PARTY_NOTICES.md,
// every licence file it points to exists, and the things each licence makes us say are said.
const fs = require('node:fs'), path = require('node:path'), assert = require('node:assert/strict');
const root = path.join(__dirname, '..');
const notices = fs.readFileSync(path.join(root, 'THIRD_PARTY_NOTICES.md'), 'utf8');
const exists = p => fs.existsSync(path.join(root, p));

// 1. Every licence file the notices mention is really there.
for (const m of notices.matchAll(/`(licen[sc]es\/[^`\s]+\.[a-z]+)`/g)) assert.ok(exists(m[1]), 'missing licence file: ' + m[1]);

// 2. Every vendored library or data file group has a section, naming its licence.
const mustMention = [
  ['web/vendor/c2pa', /c2pa-web/i, /MIT/], ['web/vendor/jsQR.js', /jsQR/, /Apache-2\.0/], ['web/vendor/ocr', /Tesseract/, /Apache-2\.0/],
  ['web/fonts/inter.woff2', /Inter/, /Open Font Licen[sc]e/i], ['src/data/psl-data.js', /Public Suffix List/, /Mozilla Public License/],
  ['src/data/confusables-data.js', /confusables/i, /Unicode License/], ['src/data/tldr-data.js', /tldr-pages/, /CC BY 4\.0/],
];
for (const [file, name, licence] of mustMention) { if (!exists(file)) continue; assert.match(notices, name, file + ' is not credited'); assert.match(notices, licence, file + ' has no licence named'); }
for (const word of [/Transformers\.js/, /ONNX Runtime/, /Whisper/, /OpenAI/, /Vision/, /esbuild/]) assert.match(notices, word, 'not credited: ' + word);

// 3. What each licence requires us to say.
assert.match(notices, /CC BY 4\.0/); assert.match(notices, /creativecommons\.org\/licenses\/by\/4\.0/); assert.match(notices, /[Cc]hanges?:/); // CC BY: credit, link to licence, say what changed
assert.ok(exists('licences/whisper-MIT.txt') && /OpenAI/.test(fs.readFileSync(path.join(root, 'licences/whisper-MIT.txt'), 'utf8')), 'Whisper MIT notice with copyright holder');
for (const f of ['licences/Apache-2.0.txt', 'licences/MIT.txt', 'licences/BSD-3-Clause.txt']) assert.ok(exists(f), f);
// Apache-2.0 needs the licence text beside the code and any upstream NOTICE kept; the notices file says "Changes:" for each.
assert.match(notices, /Changes: none/);
// Brand rule: the footer credit is StillSentry first; Antelis Labs only after it, as the publisher.
{ const html = fs.readFileSync(path.join(root, 'web/index.html'), 'utf8').replace(/<!--[\s\S]*?-->/g, '');
  const made = html.search(/Made by <a[^>]*>StillSentry<\/a>/), antelis = html.search(/Antelis/i);
  assert.ok(made >= 0, 'footer says Made by StillSentry'); assert.ok(antelis < 0 || made < antelis, 'StillSentry comes before Antelis Labs'); }
console.log('PASS: every borrowed piece is credited with its licence, and the licence files exist');
