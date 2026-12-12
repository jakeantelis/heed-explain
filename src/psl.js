// Finds the website that really owns an address, using the Public Suffix List (data in src/data/psl-data.js).
// Reads text only. Nothing is fetched, sent or saved.
(function (root) {
  'use strict';
  const data = typeof module !== 'undefined' ? require('./data/psl-data.js') : root.HeedPslData;
  const exact = new Set(), wild = new Set(), except = new Set();
  for (const rule of data.split('\n')) {
    if (!rule) continue;
    if (rule[0] === '!') except.add(rule.slice(1));
    else if (rule.startsWith('*.')) wild.add(rule.slice(2));
    else exact.add(rule);
  }

  // The part of a host that anyone can register under, such as "co.uk" or "github.io".
  function publicSuffix(host) {
    const labels = host.split('.');
    for (let i = 0; i < labels.length; i++) {
      const candidate = labels.slice(i).join('.');
      if (except.has(candidate)) return labels.slice(i + 1).join('.');
      if (exact.has(candidate)) return candidate;
      if (i + 1 < labels.length && wild.has(labels.slice(i + 1).join('.'))) return candidate;
    }
    return labels[labels.length - 1];
  }

  // "shop.example.co.uk" -> "example.co.uk". IP addresses and bare suffixes come back as they are.
  function registrableDomain(input) {
    const host = String(input).toLowerCase().replace(/\.$/, '');
    if (!host || /^\d{1,3}(\.\d{1,3}){3}$/.test(host) || host.includes(':')) return host;
    const suffix = publicSuffix(host);
    if (host === suffix) return host;
    const take = suffix.split('.').length + 1;
    return host.split('.').slice(-take).join('.');
  }

  // True when the last part of a name is a real top-level domain (com, net, uk, ...).
  function isTld(label) { return exact.has(String(label).toLowerCase()); }

  const api = { publicSuffix, registrableDomain, isTld };
  if (typeof module !== 'undefined') { module.exports = api; return; }
  root.HeedPsl = api;
})(typeof window !== 'undefined' ? window : globalThis);
