// Verifies the Manifest V3 browser extension keeps Heed's strict privacy & zero-network guarantees.
'use strict';
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');

const extDir = path.join(__dirname, '..', 'extension');
const manifest = JSON.parse(fs.readFileSync(path.join(extDir, 'manifest.json'), 'utf8'));

assert.equal(manifest.manifest_version, 3, 'extension must be Manifest V3');
assert.deepEqual(manifest.permissions.slice().sort(), ['contextMenus', 'storage'], 'extension must only ask for contextMenus and storage');
assert.equal(manifest.host_permissions, undefined, 'extension must not request host_permissions');
assert.match(manifest.content_security_policy.extension_pages, /connect-src 'none'/, 'extension CSP must block all network connections');

for (const file of ['background.js', 'popup.js', 'popup.html']) {
  const src = fs.readFileSync(path.join(extDir, file), 'utf8');
  assert.doesNotMatch(src, /\p{Cf}/u, 'extension/' + file + ' must not contain invisible BiDi chars');
  for (const banned of ['fetch(', 'XMLHttpRequest', 'sendBeacon', 'WebSocket', 'innerHTML', 'eval(', 'new Function']) {
    assert.ok(!src.includes(banned), 'extension/' + file + ' must not use ' + banned);
  }
}

console.log('PASS: browser extension manifest is MV3, zero host_permissions, connect-src none, and clean');
