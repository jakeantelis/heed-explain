#!/usr/bin/env node
// Signs web/packs.json with Heed's pack key (Ed25519). The private key lives in the macOS Keychain, never in this repo.
//   node tools/sign-packs.cjs --make-key   one time: makes the key, stores the private half in the Keychain, prints the public half
//   node tools/sign-packs.cjs              signs web/packs.json and writes web/packs.json.sig
const crypto = require('node:crypto'), fs = require('node:fs'), path = require('node:path'), { execFileSync } = require('node:child_process');
const SERVICE = 'Heed pack signing key', ACCOUNT = 'heed-packs';
const list = path.join(__dirname, '..', 'web', 'packs.json'), sig = list + '.sig';
const getKey = () => execFileSync('security', ['find-generic-password', '-a', ACCOUNT, '-s', SERVICE, '-w'], { encoding: 'utf8' }).trim();
if (process.argv.includes('--make-key')) {
  try { getKey(); console.error('A pack key already exists in the Keychain. Not replacing it.'); process.exit(1); } catch (e) {}
  const { publicKey, privateKey } = crypto.generateKeyPairSync('ed25519');
  execFileSync('security', ['add-generic-password', '-a', ACCOUNT, '-s', SERVICE, '-w', privateKey.export({ type: 'pkcs8', format: 'der' }).toString('base64')]);
  const raw = publicKey.export({ type: 'spki', format: 'der' }).subarray(-32).toString('base64');
  console.log('Public key (put in web/packs.js as PUBLIC_KEY):\n' + raw); process.exit(0);
}
const priv = crypto.createPrivateKey({ key: Buffer.from(getKey(), 'base64'), format: 'der', type: 'pkcs8' });
fs.writeFileSync(sig, crypto.sign(null, fs.readFileSync(list), priv).toString('base64') + '\n');
console.log('Signed ' + path.relative(process.cwd(), list));
