// Builds src/data/psl-data.js and src/data/confusables-data.js from two downloaded files.
// Usage: node tools/build-data.cjs <public_suffix_list.dat> <confusables.txt>
// Sources: https://publicsuffix.org/list/public_suffix_list.dat
//          https://www.unicode.org/Public/security/latest/confusables.txt
// The generated files keep only ASCII so they cannot hide invisible characters.
'use strict';
const fs = require('node:fs');
const path = require('node:path');
const { domainToASCII } = require('node:url');

const [pslPath, confPath] = process.argv.slice(2);
if (!pslPath || !confPath) { console.error('usage: node tools/build-data.cjs <psl.dat> <confusables.txt>'); process.exit(1); }
const out = name => path.join(__dirname, '..', 'src', 'data', name);

// ---- Public Suffix List (Mozilla Public License 2.0)
const psl = fs.readFileSync(pslPath, 'utf8');
const version = (/\/\/ VERSION: (\S+)/.exec(psl) || [])[1] || 'unknown';
const rules = [];
for (const raw of psl.split('\n')) {
  const line = raw.trim();
  if (!line || line.startsWith('//')) continue;
  const rule = line.split(/\s+/)[0];
  const prefix = rule.startsWith('!') ? '!' : rule.startsWith('*.') ? '*.' : '';
  const ascii = domainToASCII(rule.slice(prefix.length));
  if (ascii) rules.push(prefix + ascii);
}
fs.writeFileSync(out('psl-data.js'), `/*
 * Public Suffix List data, version ${version}.
 * This Source Code Form is subject to the terms of the Mozilla Public License, v. 2.0.
 * If a copy of the MPL was not distributed with this file, you can obtain one at
 * https://mozilla.org/MPL/2.0/ (a copy is in licenses/MPL-2.0.txt).
 * Source: https://publicsuffix.org/list/public_suffix_list.dat
 * Changes: rules converted to ASCII (punycode) and joined, one per line; comments removed.
 * Regenerate with: node tools/build-data.cjs
 */
(function (root) {
  'use strict';
  var data = ${JSON.stringify(rules.join('\n'))};
  if (typeof module !== 'undefined') { module.exports = data; return; }
  root.HeedPslData = data;
})(typeof window !== 'undefined' ? window : globalThis);
`);

// ---- Unicode confusables (Unicode License v3)
const conf = fs.readFileSync(confPath, 'utf8');
const cdate = (/# Date: ([^\n]+)/.exec(conf) || [])[1] || 'unknown';
const cver = (/# Version: (\S+)/.exec(conf) || [])[1] || 'unknown';
const pairs = [];
for (const raw of conf.split('\n')) {
  if (!raw || raw.startsWith('#')) continue;
  const [src, tgt] = raw.split('#')[0].split(';').map(s => s.trim());
  if (!src || !tgt) continue;
  const srcCps = src.split(/\s+/).map(h => parseInt(h, 16));
  if (srcCps.length !== 1 || srcCps[0] < 0x80) continue;
  const target = tgt.split(/\s+/).map(h => String.fromCodePoint(parseInt(h, 16))).join('');
  if (!/^[A-Za-z0-9-]+$/.test(target)) continue;
  pairs.push(srcCps[0].toString(16) + ':' + target.toLowerCase());
}
fs.writeFileSync(out('confusables-data.js'), `/*
 * Unicode confusables data (UTS #39), version ${cver}, dated ${cdate}.
 * Copyright (c) 1991-2026 Unicode, Inc. Used under the Unicode License v3
 * (a copy is in licenses/Unicode-License-v3.txt). Source:
 * https://www.unicode.org/Public/security/latest/confusables.txt
 * Changes: only entries where one non-ASCII character looks like plain letters, digits or a hyphen
 * are kept, written as "hex code point:plain text", one per line.
 * Regenerate with: node tools/build-data.cjs
 */
(function (root) {
  'use strict';
  var data = ${JSON.stringify(pairs.join('\n'))};
  if (typeof module !== 'undefined') { module.exports = data; return; }
  root.HeedConfusablesData = data;
})(typeof window !== 'undefined' ? window : globalThis);
`);
console.log('PSL rules:', rules.length, '(version ' + version + '); confusables kept:', pairs.length);
