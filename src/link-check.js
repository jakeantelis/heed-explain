// Heed link check: says in plain words where a link really goes.
// It only reads the text. Nothing is opened, sent or saved, and it never calls a link all right.
(function (root) {
  'use strict';

  const LIMIT = 5000;
  const Psl = typeof module !== 'undefined' ? require('./psl.js') : root.HeedPsl;
  const Lookalike = typeof module !== 'undefined' ? require('./lookalike.js') : root.HeedLookalike;
  const SHORTENERS = new Set(['bit.ly', 't.co', 'tinyurl.com', 'goo.gl', 'ow.ly', 'is.gd', 'buff.ly', 'cutt.ly', 'tiny.cc', 'shorturl.at', 'rb.gy', 't.ly', 'lnkd.in', 'rebrand.ly', 'qrco.de', 'me-qr.com', 'short.gy', 's.id', 'bl.ink', 'bit.do', 'v.gd', 'clck.ru', 'dub.sh', 'l.ead.me']);
  const FREE_HOSTS = new Set(['sites.google.com', 'forms.gle', 'pages.dev', 'vercel.app', 'netlify.app', 'web.app', 'firebaseapp.com', 'weebly.com', 'wixsite.com', 'blogspot.com', 'notion.site', 'canva.site', 'carrd.co', 'linktr.ee']);
  const TUNNEL_HOSTS = new Set(['trycloudflare.com', 'ngrok.io', 'ngrok-free.app', 'duckdns.org', 'loca.lt']);
  const REDIRECT_PARAMS = ['url', 'u', 'q', 'redirect', 'redirect_url', 'redirect_uri', 'target', 'dest', 'destination', 'next', 'to', 'r', 'link', 'goto', 'out'];
  const RISKY_PATH_RE = /(?:login|log-?in|sign-?in|verify|verification|account|billing|payment|pay|wallet|secure|update|confirm|password|passcode|support|helpdesk|invoice|refund|claim|suspend|unlock|apple|paypal|amazon|chase|bank|usps|fedex|ups|dhl|irs|netflix|microsoft|icloud|venmo|zelle|coinbase)/i;
  const LIMITS = 'This describes the text of the link. It cannot tell you whether a link is real or fake, and it gives no guarantee either way. Heed never opens the link, so it cannot see where it really leads. Finding nothing does not mean it is all right, and finding something does not prove it is a trap. If a message told you to click it, you can go to the company’s own website by typing the address yourself.';

  const SHORTENER_RE = [...SHORTENERS].map(d => d.replace(/\./g, '\\.')).join('|');
  const URL_PATTERN = new RegExp('\\b(?:https?:\\/\\/(?:\\[[0-9a-fA-F:]+\\]|[^\\s"\'<>\\)\\]]+)|www\\.[^\\s"\'<>\\)\\]]+)[^\\s"\'<>\\)\\]]*|\\b(?:' + SHORTENER_RE + ')\\/[^\\s"\'<>\\)\\]]+|\\b(?:javascript|data|file|vbscript):[^\\s"\'<>]+', 'gi');
  const DEFANGED_PATTERN = /\bhxxps?:\/\/[^\s"'<>]+/gi;
  const BARE_PATTERN = /[a-z0-9](?:[a-z0-9-]*[a-z0-9])?(?:\.[a-z0-9](?:[a-z0-9-]*[a-z0-9])?)*\.[a-z]{2,24}\/[^\s"'<>)\]]*/gi;
  const isNumericHost = h => /^(?:\d{1,3}(?:\.\d{1,3}){3}|\d+|0x[0-9a-f]+|\[[0-9a-f:]+\])$/i.test(h);
  const RESERVED = new Set(['example', 'test', 'invalid', 'localhost']);
  const trimEnd = s => s.replace(/[.,;:!?]+$/, '');
  const refang = s => (/^hxxps?:\/\//i.test(s) || /\[\.\]|\(\.\)/.test(s))
    ? s.replace(/^hxxps:\/\//i, 'https://').replace(/^hxxp:\/\//i, 'http://').replace(/\[\.\]|\(\.\)/g, '.')
    : s;
  const clip = (s, n) => (s.length > n ? s.slice(0, n - 1) + '…' : s);

  // Well-known companies and the websites each one really uses. The message check uses this list too.
  const COMPANY_SITES = {
    'USPS': ['usps.com', 'usps.gov'],
    'Amazon': ['amazon.com', 'amzn.com', 'amzn.to', 'amazon.co.uk', 'amazon.ca', 'amazon.de', 'amazon.in', 'amazon.fr', 'amazon.es', 'amazon.it', 'amazon.nl', 'amazon.com.au', 'amazon.co.jp', 'amazon.com.mx', 'amazon.com.br', 'a.co', 'amazon.se', 'amazon.sg', 'amazon.pl', 'amazon-payments.com'],
    'Netflix': ['netflix.com', 'netflix.shop', 'netfix.com'],
    'PayPal': ['paypal.com', 'paypal.me', 'paypal-support.com'],
    'Venmo': ['venmo.com', 'paypal.com', 'venmo-payment.com'],
    'Apple': ['apple.com', 'icloud.com', 'apple.co', 'itunes.com', 'me.com'],
    'Microsoft': ['microsoft.com', 'live.com', 'outlook.com', 'office.com', 'microsoftonline.com', 'hotmail.com', 'microsoft365.com', 'xbox.com', 'skype.com', 'microsoft-payment.com', 'microsoft-payments.com', 'microsoft-renewal.com', 'microsoftupdate.com'],
    'Google': ['google.com', 'gmail.com', 'g.co', 'goo.gl'],
    'Wells Fargo': ['wellsfargo.com'],
    'Chase': ['chase.com', 'jpmorganchase.com'],
    'Bank of America': ['bankofamerica.com', 'bofa.com'],
    'Capital One': ['capitalone.com'],
    'U.S. Bank': ['usbank.com'],
    'Navy Federal': ['navyfederal.org'],
    'American Express': ['americanexpress.com', 'amex.com'],
    'Citi': ['citi.com', 'citibank.com', 'citicards.com'],
    'FedEx': ['fedex.com'],
    'UPS': ['ups.com'],
    'DHL': ['dhl.com', 'dhlparcel.nl', 'dhlecommerce.nl', 'dhlparcel.com', 'dhlparcel.co.uk', 'dhlparcel.es', 'dhlparcel.be', 'dhlecommerce.be'],
    'the IRS': ['irs.gov'],
    'Social Security': ['ssa.gov'],
    'Medicare': ['medicare.gov', 'cms.gov', 'mymedicare.gov'],
    'Comcast': ['comcast.com', 'xfinity.com', 'comcast.net'],
    'AT&T': ['att.com', 'att.net'],
    'Verizon': ['verizon.com', 'verizonwireless.com'],
    'T-Mobile': ['t-mobile.com'],
    'Walmart': ['walmart.com', 'wallmart.com'],
    'Costco': ['costco.com'],
    'Home Depot': ['homedepot.com'],
    'Coinbase': ['coinbase.com'],
    'Instagram': ['instagram.com', 'instagr.am'],
    'Facebook': ['facebook.com', 'fb.com', 'meta.com', 'fb.me', 'facebookmail.com'],
    'Snapchat': ['snapchat.com', 'snap.com'],
    'Cash App': ['cash.app', 'square.com', 'squareup.com'],
  };
  // The word each company goes by in an address. Names with a list after them are short or ordinary
  // words ("chase", "apple", "ups"), so they only count next to one of the words in that list.
  const LURES = ['login', 'logon', 'signin', 'verify', 'verification', 'account', 'accounts', 'billing', 'secure', 'security', 'support', 'help', 'helpdesk', 'refund', 'refunds', 'claim', 'unlock', 'suspended', 'alert', 'alerts', 'confirm', 'update', 'password', 'recovery', 'wallet', 'invoice'];
  // Words that only count beside a name nobody uses by accident, and only with a hyphen between them ("netflix-payment").
  // Left out on purpose: "rewards", "service" and "customer", because companies really use those ("wellsfargorewards.com").
  const DEALINGS = ['payment', 'payments', 'renew', 'renewal', 'order', 'orders', 'delivery', 'resolution', 'findmy'];
  const PARCEL = ['delivery', 'redelivery', 'tracking', 'track', 'parcel', 'package', 'shipment', 'customs', 'login', 'verify'];
  const NAMES = [
    ['PayPal', 'paypal'], ['Microsoft', 'microsoft'], ['Amazon', 'amazon'], ['Google', 'google'], ['Google', 'gmail'], ['Netflix', 'netflix'], ['Venmo', 'venmo'], ['Coinbase', 'coinbase'],
    ['Wells Fargo', 'wellsfargo'], ['Bank of America', 'bankofamerica'], ['Capital One', 'capitalone'], ['Navy Federal', 'navyfederal'], ['American Express', 'americanexpress'], ['Citi', 'citibank'],
    ['Apple', 'appleid'], ['Apple', 'icloud'], ['Facebook', 'facebook'], ['Instagram', 'instagram'], ['Snapchat', 'snapchat'], ['Walmart', 'walmart'], ['Costco', 'costco'], ['Home Depot', 'homedepot'],
    ['Comcast', 'xfinity'], ['Comcast', 'comcast'], ['Verizon', 'verizon'], ['T-Mobile', 'tmobile'], ['Cash App', 'cashapp'], ['Chase', 'chasebank'], ['Chase', 'chaseonline'],
    ['Microsoft', 'microsoft365'], ['Microsoft', 'microsoftonline'], ['Microsoft', 'office365'], ['Amazon', 'amazonprime'],
    ['Apple', 'apple', LURES], ['Microsoft', 'outlook', LURES], ['Chase', 'chase', [...LURES, 'bank']], ['FedEx', 'fedex', [...LURES, ...PARCEL]], ['American Express', 'amex', LURES], ['Citi', 'citi', LURES], ['U.S. Bank', 'usbank', LURES], ['Medicare', 'medicare', ['refund', 'login', 'verify', 'claim']],
    ['the IRS', 'irs', ['refund', 'refunds', 'verify', 'login', 'claim', 'payment', 'gov']],
    ['USPS', 'usps', [...PARCEL, 'postal']], ['UPS', 'ups', PARCEL], ['DHL', 'dhl', PARCEL],
  ];
  // Close enough to a company name by accident: real words, places and other companies.
  const OTHER_WORDS = new Set(['applied', 'papal', 'payal', 'citbank']);
  // Cheap endings that anyone can register. A company name on its own with one of these is worth pointing out; other endings may well be the company's own.
  const CHEAP_ENDINGS = new Set(['top', 'xyz', 'shop', 'online', 'site', 'icu', 'click', 'live', 'vip', 'support', 'help', 'club', 'buzz', 'cfd', 'sbs']);
  // Characters that pass for each other at a glance: 0 and o, 1 and l and i, 3 and e, 5 and s, rn and m, vv and w.
  const squint = s => s.replace(/rn/g, 'm').replace(/vv/g, 'w').replace(/0/g, 'o').replace(/[1i]/g, 'l').replace(/3/g, 'e').replace(/5/g, 's');

  // One letter missing, doubled or swapped with its neighbor. With "changed", one different letter counts too.
  // A different first letter is usually just another word.
  function oneSlip(a, b, changed) {
    if (a === b || a[0] !== b[0] || Math.abs(a.length - b.length) > 1) return false;
    let i = 0;
    while (i < a.length && a[i] === b[i]) i++;
    if (a.length > b.length) return a[i] === a[i - 1] && a.slice(i + 1) === b.slice(i);
    if (a.length < b.length) return a.slice(i) === b.slice(i + 1);
    return (changed && a.slice(i + 1) === b.slice(i + 1)) || (a[i] === b[i + 1] && a[i + 1] === b[i] && a.slice(i + 2) === b.slice(i + 2));
  }

  // Does this address borrow a company's name without being one of that company's websites?
  function borrowedName(host, site) {
    if (!site || /[^\x00-\x7f]/.test(host) || host.length > 253) return null;
    const mine = site.split('.')[0], ending = site.split('.').pop();
    const front = host === site ? [] : host.slice(0, host.length - site.length - 1).split('.');
    const parts = mine.split('-').filter(Boolean);
    // "wells-fargo" and "bank-of-america" are read as one word, so the hyphens don't hide the name.
    const runs = (word, list) => list.some((_, i) => { let joined = ''; for (let j = i; j < list.length && joined.length < word.length; j++) { joined += list[j]; if (joined === word) return true; } return false; });
    const known = name => COMPANY_SITES[name].some(d => site === d || host === d || host.endsWith('.' + d));
    const found = (name, disguised, say) => ({ name, disguised, say, note: say + ' It is not a website Heed knows ' + name + ' uses. To reach ' + name + ', type its own address yourself.' });
    for (const [name, word, nextTo] of NAMES) {
      if (known(name)) continue;
      const near = nextTo || LURES;
      // Many real names are one ordinary letter away from a famous one, so that alone is not enough: it also needs a word like "login" or a cheap ending.
      const lured = CHEAP_ENDINGS.has(ending) || parts.some(w => near.includes(w));
      // Letters swapped for look-alikes, anywhere in the address.
      if (word.length >= 5) {
        const want = squint(word);
        for (const part of [...parts, mine, ...front]) {
          if (part.includes(word) || part.length > 40) continue;
          const seen = squint(part), digits = /[0135]/.test(part);
          const clear = digits || /rn|vv/.test(part) || lured || word.length >= 7 || (word.length === 6 && part[0] === word[0]);
          if ((seen === want && clear) || (digits && seen.startsWith(want) && LURES.some(w => squint(w) === seen.slice(want.length)))) {
            return found(name, true, 'Look closely at the spelling: “' + part + '” can be misread as “' + word + '”, but the characters are different.');
          }
        }
      }
      const slip = part => !OTHER_WORDS.has(part) && oneSlip(part, word, lured);
      if ((word.length >= 7 || word === 'amazon' || word === 'paypal') && !nextTo && parts.some(slip)) return found(name, true, 'Look closely at the spelling: it is one small slip away from “' + word + '”.');
      const said = nextTo || [...LURES, ...DEALINGS];
      const beside = runs(word, parts) && parts.some(w => said.includes(w));
      const glued = word !== 'ups' && parts.some(w => near.some(n => w === word + n || w === n + word));
      const alone = !nextTo && mine === word && CHEAP_ENDINGS.has(ending);
      // "paypal.com-verify.top": the name sits in front, and the real website is made to look like the rest of it.
      const infront = front.some(l => runs(word, l.split('-'))) && (/^(?:com|net|org|gov)-/.test(mine) || (CHEAP_ENDINGS.has(ending) && parts.some(w => near.includes(w))));
      if (beside || glued || alone || infront) return found(name, false, 'This address uses the name “' + word + '”, but anyone can register a name like that.');
    }
    return null;
  }

  // A company's own sign-in page that hands you on to that same company. Kept to exact addresses: pages where strangers can publish are left out.
  const OWN_SIGN_IN = { 'login.microsoftonline.com': ['outlook.office.com', 'www.office.com', 'outlook.office365.com', 'outlook.live.com', 'teams.microsoft.com', 'portal.azure.com', 'www.microsoft365.com', 'myaccount.microsoft.com'], 'login.live.com': ['outlook.live.com', 'www.office.com', 'account.microsoft.com', 'www.xbox.com'], 'accounts.google.com': ['www.youtube.com'] };

  // Places Google's own sign-in page normally hands you on to.
  const googlePlace = site => /^google\.(?:com|[a-z]{2}|com?\.[a-z]{2})$/.test(site) || /\.google$/.test(site) || ['youtube.com', 'youtu.be', 'blogger.com', 'android.com', 'waze.com', 'withgoogle.com', 'fitbit.com', 'nest.com', 'google.dev', 'forms.gle', 'goo.gl', 'g.co', 'looker.com', 'kaggle.com'].includes(site);

  // True only when every part of a sign-in link was read and is plain: nothing but the company's own addresses, paths and simple values.
  // Anything unusual (an address Heed does not know, an @ sign, codes inside codes, a second slash) makes it false, and the link keeps its note.
  function plainSignIn(text, host) {
    const start = 'https://' + host;
    if (text.slice(0, start.length).toLowerCase() !== start) return false;
    const place = (rest, depth) => {
      const m = /^((?:\/[\w.~-]+)*\/?)(?:\?([^#]*))?$/.exec(rest);
      if (!m || depth > 4) return false;
      return (m[2] || '').split('&').every(pair => {
        if (!pair) return true;
        const eq = pair.indexOf('='), key = (eq < 0 ? pair : pair.slice(0, eq)).toLowerCase();
        if (!/^[\w.-]+$/.test(key)) return false;
        try { return value(key, eq < 0 ? '' : decodeURIComponent(pair.slice(eq + 1).replace(/\+/g, ' ')), depth); } catch (e) { return false; }
      });
    };
    const value = (key, v, depth) => {
      const web = /^https:\/\/([a-z0-9.-]+)((?:[\/?].*)?)$/i.exec(v);
      if (key === 'scope' || key === 'resource') return v.split(' ').every(w => /^[\w.\/-]*$/.test(w) && !w.includes('//') || /^https:\/\/(?:graph\.microsoft|outlook\.office)\.com(?:\/[\w.-]+)*\/?$/.test(w));
      if (web) return OWN_SIGN_IN[host].includes(web[1].toLowerCase()) && place(web[2], depth + 1);
      if (/^\/(?!\/)/.test(v) && /[?]/.test(v)) return place(v, depth + 1);
      if (['login_hint', 'email', 'username'].includes(key) && /^[\w.+-]+@[\w.-]+$/.test(v)) return true;
      if (REDIRECT_PARAMS.includes(key) && !/^(?:\/[\w.~-]+)*\/?$/.test(v)) return false;
      return /^[\w .~+=,;|()!*$\/-]*$/.test(v) && !v.includes('//');
    };
    return place(text.slice(start.length), 0);
  }

  // The first web address inside a sign-in link that is not one of the company's own, or ''. A link can carry a second destination,
  // or hide one inside the first, so this reads everything after the website name, under any name and however many times it was encoded.
  // It only finds the name to show. Whether the link may stay quiet is decided by plainSignIn, which is stricter.
  function strangerInside(text, host) {
    let rest = text.replace(/^https?:[\\/]*/i, '').replace(/^[^\\/?#]*/, '').replace(/([?&])(?:scope|resource)=[^&#]*/gi, '$1');
    // Letter by letter, so one broken code cannot stop the rest from being read. Each round makes it shorter, so this always ends.
    for (let before = ''; before !== rest;) {
      before = rest;
      rest = rest.replace(/%([0-7][0-9a-f])/gi, (m, h) => String.fromCharCode(parseInt(h, 16)));
    }
    rest = rest.replace(/[\t\r\n]/g, '');
    const own = [host].concat(OWN_SIGN_IN[host]);
    const found = [];
    for (const m of rest.matchAll(/https?:[\\/]*([^\s\\/?#&"'<>]+)/gi)) found.push(m[1]);
    for (const m of rest.matchAll(/[=\s][\\/]{2,}([^\s\\/?#&"'<>]+)/g)) if (m[1].includes('.')) found.push(m[1]);
    for (const m of rest.matchAll(/[?&#]([a-z_]+)=([^\s\\/?#&"'<>:]+\.[^\s\\/?#&"'<>:]+)/gi)) if (REDIRECT_PARAMS.includes(m[1].toLowerCase())) found.push(m[2]);
    for (const f of found) {
      const name = f.slice(f.lastIndexOf('@') + 1).replace(/:\d*$/, '').toLowerCase();
      if (name && !own.includes(name) && Psl.registrableDomain(name) !== Psl.registrableDomain(host)) return name;
    }
    return '';
  }

  const realSite = host => Psl.registrableDomain(host);

  // Uses the browser's own URL reader when there is one. Elsewhere (for example inside the Mac app) a small reader gives the same fields.
  function parseUrl(full) {
    if (typeof URL === 'function') return new URL(full);
    // Browsers treat a backslash like a slash, so this must too: otherwise "site\@bank" would read as the bank.
    const clean = full.replace(/\\/g, '/');
    const m = /^https?:\/\/([^/?#]*)([^?#]*)(?:\?([^#]*))?/i.exec(clean);
    if (!m) throw new Error('not a web address');
    let auth = m[1], username = '', password = '';
    const at = auth.lastIndexOf('@');
    if (at >= 0) { const cred = auth.slice(0, at).split(':'); username = cred[0]; password = cred.slice(1).join(':'); auth = auth.slice(at + 1); }
    let hostname = '', port = '';
    if (auth.startsWith('[')) {
      const end = auth.indexOf(']');
      if (end < 0) throw new Error('not a web address');
      hostname = auth.slice(0, end + 1).toLowerCase();
      const rest = auth.slice(end + 1);
      if (rest && !/^:\d*$/.test(rest)) throw new Error('not a web address');
      port = rest ? rest.slice(1) : '';
    } else {
      const pm = /^(.*?)(?::(\d*))?$/.exec(auth);
      hostname = pm[1].toLowerCase(); port = pm[2] || '';
    }
    if (!hostname || /[\u0000-\u0020\u007f<>\\^|{}]/.test(hostname) || /%(?:0[0-9a-f]|1[0-9a-f]|7f)/i.test(hostname)) throw new Error('not a web address');
    return { hostname, username, password, port, pathname: m[2] || '/', search: m[3] ? '?' + m[3] : '' };
  }

  function safeDecode(s) {
    let out = String(s || '');
    for (let i = 0; i < 2; i++) {
      try { const d = decodeURIComponent(out.replace(/\+/g, '%20')); if (d === out) break; out = d; } catch (e) { break; }
    }
    return out;
  }

  // Finds a hidden destination URL tucked inside a redirect wrapper query parameter (?url=, ?q=, ?u=, ?next=, Outlook SafeLinks, Google/Facebook redirects).
  function findWrappedTarget(search, keys) {
    if (!search || search.length < 4) return '';
    const qs = search.startsWith('?') ? search.slice(1) : search;
    for (const pair of qs.split('&').slice(0, 20)) {
      const eq = pair.indexOf('=');
      if (eq < 1) continue;
      const key = pair.slice(0, eq).toLowerCase();
      if (!(keys || REDIRECT_PARAMS).includes(key)) continue;
      const val = safeDecode(pair.slice(eq + 1)).trim();
      if (/^https?:\/\/[^\s"'<>]+/i.test(val)) return trimEnd(val);
    }
    return '';
  }

  function matchHostSet(host, set) {
    for (const d of set) if (host === d || host.endsWith('.' + d)) return d;
    return '';
  }

  // Real pages whose job is signing in some other device. A code sent by someone else and typed there signs that person in.
  const DEVICE_PAGES = /^(?:aka\.ms\/devicelogin|(?:www\.)?microsoft\.com\/(?:[a-z]{2}-[a-z]{2}\/)?(?:devicelogin|link)|login\.microsoftonline\.com\/(?:[^/]+\/)?oauth2\/deviceauth|login\.microsoft\.com\/device|(?:www\.)?google\.com\/device|(?:www\.)?github\.com\/login\/device)\/?(?:[?#]|$)/i;

  // A link that opens Script Editor with a script already typed in. Explain the script, and never run it.
  function scriptEditorNotes(text) {
    const notes = ['This link opens Script Editor on a Mac with a script already filled in. If you press Run, the script can do things on your Mac. A web page or message that asks you to run one is worth stopping on.'];
    const given = /[?&]script=([^&]*)/i.exec(text);
    if (!given) return notes;
    let script;
    try { script = decodeURIComponent(given[1].replace(/\+/g, ' ')); } catch (e) { return notes.concat('Heed could not read the script inside it.'); }
    // Written by someone else: strip control, direction and invisible characters, keep it inside one quotation,
    // make addresses unclickable, and say when it is cut.
    const shown = script.replace(/[\p{Cc}\p{Cf}\u115f\u1160\u2028\u2029\u3164\uffa0]+/gu, ' ').replace(/\s+/g, ' ').replace(/[“”"]/g, "'").replace(/\bhttp(s?):\/\//gi, 'hxxp$1://').trim();
    notes.push('The script inside, written by whoever made the link (don’t trust what it says about itself)' + (shown.length > 200 ? ', only the start is shown' : '') + ': “' + clip(shown, 200) + '”');
    // Explain every command in the whole script, not only the part that is shown.
    const Paste = root.PasteCheck || (typeof require === 'function' ? require('./paste-check.js') : null);
    const seen = new Set();
    let unreadable = false;
    for (const m of script.matchAll(/\bdo (?:shell )?script\b\s*\(?\s*(?:"((?:\\.|[^"\\])*)")?/gi)) {
      if (m[1] === undefined) { unreadable = true; continue; }
      if (Paste) for (const w of Paste.explain(m[1].replace(/\\(.)/g, '$1')).warnings) seen.add(w);
    }
    notes.push(...[...seen].slice(0, 6));
    if (unreadable) notes.push('It also runs a command that is put together inside the script, which Heed can’t read.');
    return notes;
  }

  function checkOne(raw, depth, cut) {
    const d = depth || 0;
    const text = refang(trimEnd(raw));
    const item = { text: clip(text, 160), raw: text, host: '', site: '', path: '', notes: [], flagged: false };
    const lower = text.toLowerCase();
    const scheme = /^([a-z][a-z0-9+.-]*):/i.exec(text);
    if (scheme && /^applescript$/i.test(scheme[1])) {
      item.notes.push(...scriptEditorNotes(text));
      item.flagged = true;
      return item;
    }
    if (scheme && !/^https?$/i.test(scheme[1])) {
      item.notes.push('This is not a normal web address. The start (“' + scheme[1].toLowerCase() + ':”) tells the browser to do something else, so it is not simply a page to visit.');
      item.flagged = true;
      return item;
    }
    let url;
    try { url = parseUrl(/^https?:\/\//i.test(text) ? text : 'https://' + text); } catch (e) { item.notes.push('Heed could not read this as a web address.'); item.flagged = true; return item; }
    const host = url.hostname.toLowerCase();
    const pathname = (url.pathname || '/') + (url.search || '');
    item.host = host;
    item.site = realSite(host);
    item.path = pathname;
    const authority = text.replace(/^[a-z]+:\/\//i, '').split(/[/?#]/)[0];
    const numeric = isNumericHost(host);
    if (numeric) item.notes.push('It uses a bare number address instead of a named website. Real companies almost always use their name.');
    if (url.username || url.password || authority.includes('@')) item.notes.push('There is a name and an @ sign before the real address. Everything before the @ is ignored. The link actually goes to ' + host + '.');
    const shown = Lookalike.toUnicodeHost(host);
    if (/[^\x00-\x7f]/.test(shown)) {
      const plain = Lookalike.skeleton(shown);
      if (plain.changed && !/[^\x00-\x7f]/.test(plain.text)) { item.notes.push('Some letters in this address come from other alphabets and look like ordinary ones. Read as plain letters, it would say “' + plain.text + '”. A real company would use its own name.'); item.imitates = plain.text; }
      else item.notes.push('The address uses special characters from other alphabets. Some can look like ordinary letters, so it can look like a name you know when it is not.');
    }
    if (/^http:\/\//i.test(text)) item.notes.push('It uses an unprotected web address (http), which others on the way can alter.');
    if (SHORTENERS.has(host)) item.notes.push('This is a shortened link. It hides where it goes, and Heed cannot tell where.');
    if (url.port && !['80', '443'].includes(url.port)) item.notes.push('It uses an unusual connection number (' + url.port + '), which ordinary websites rarely do.');
    const front = item.site !== host && !numeric ? host.slice(0, host.length - item.site.length - 1).split('.') : [];
    const borrows = numeric ? null : borrowedName(host, item.site);
    if (borrows) { item.notes.push(borrows.note); item.borrows = borrows; }
    if (front.some(l => ['com', 'net', 'org', 'gov', 'edu', 'co', 'io'].includes(l)) || front.length >= 3) { item.notes.push('The start of this address looks like a well-known website, but it is only a name placed in front. The real website is ' + item.site + '.'); item.lookalike = true; }
    // Temporary tunnel links (trycloudflare, ngrok, duckdns): rarely used by official banks/services.
    const tunnel = matchHostSet(host, TUNNEL_HOSTS);
    if (tunnel) item.notes.push('This uses a temporary tunnel or dynamic address (' + tunnel + ') that anyone can spin up in seconds. Real companies do not send bills or sign-in pages from temporary tunnels.');
    // Free web-hosting / form builders when paired with login/account/brand terms in the URL.
    const freeHost = matchHostSet(host, FREE_HOSTS) || (host === 'docs.google.com' && /^\/forms\b/i.test(url.pathname || '') ? 'docs.google.com/forms' : '');
    if (freeHost && RISKY_PATH_RE.test(host + ' ' + pathname)) {
      item.notes.push('This page sits on a free website or form service (' + freeHost + ') that anyone can publish on. Real banks, carriers, and agencies do not ask for sign-ins or payments on free forms or pages.');
    }
    // Unwrap hidden redirect targets inside ?url=, ?q=, ?u=, ?next= (e.g., google.com/url?q=..., Outlook SafeLinks, open redirects).
    if (d < 1) {
      const carries = name => 'This link also carries another web address, ' + clip(name, 80) + ', which is not one Heed knows for that sign-in page. It could send you there afterward.';
      // Google's sign-in page keeps the next address under "continue". Google and YouTube can each pass you on once more from there.
      const after = host === 'accounts.google.com' ? findWrappedTarget(url.search || '', ['continue']) : '';
      if (after) {
        const next = checkOne(after, 0);
        if (next.site && !googlePlace(next.site)) item.notes.push(carries(next.host));
        else if (next.wrappedSite && /^\/(?:url|redirect)\b/i.test(next.path) && !googlePlace(next.wrappedSite)) item.notes.push(carries(next.wrappedHost));
      }
      const wrapped = findWrappedTarget(url.search || '');
      if (wrapped) {
        const inner = checkOne(wrapped, d + 1);
        const toOwn = (OWN_SIGN_IN[host] || []).includes(inner.host);
        const stranger = toOwn ? strangerInside(text, host) : '';
        if (stranger && !item.notes.includes(carries(stranger))) item.notes.push(carries(stranger));
        if (inner.site && inner.site !== item.site) {
          item.wrappedSite = inner.site;
          item.wrappedHost = inner.host;
          const ownPage = toOwn && !inner.flagged && !item.notes.length && !cut && plainSignIn(text, host);
          if (ownPage) item.ordinary = 'This is a sign-in page on ' + item.site + ' that then sends you on to ' + inner.site + ', which belongs to the same company.';
          item.notes.unshift(item.ordinary || 'This link passes through ' + item.site + ', then sends you onward to ' + inner.site + '. Look at the final destination, not the first website name.');
          for (const n of inner.notes) {
            if (!item.ordinary && !n.startsWith('Heed did not spot') && !item.notes.includes(n)) item.notes.push('About the destination (' + inner.site + '): ' + n);
          }
        }
      }
    }
    if (item.site !== host && !item.lookalike && !SHORTENERS.has(host) && !numeric && !tunnel && !freeHost) item.notes.push('The website really belongs to ' + item.site + '. Everything in front of that is just a name its owner picked, and it can say anything, even the name of a company you know.');
    if (DEVICE_PAGES.test(host + pathname)) {
      item.notes.push('This address is a sign-in page for another device. If someone else sent you a code to type here, typing it can sign them in to your account. Only use a code shown on your own device in front of you.');
      item.devicePage = true;
    }
    if (host === 'wa.me' || host === 't.me' || (host === 'api.whatsapp.com' && /^\/send\b/i.test(url.pathname || ''))) {
      item.notes.push('This link opens a direct chat in WhatsApp or Telegram. Scammers often try to move conversations onto private messaging apps away from the original site.');
    }
    if (/[\u0000-\u0008\u000b-\u001f\u007f-\u009f\u00ad\u200b-\u200f\u202a-\u202e\u2060-\u2064\u2066-\u2069\ufeff]/.test(raw)) item.notes.push('It contains invisible or control characters, which can make it read differently from how it looks.');
    item.flagged = item.notes.length > 0 && item.notes.some(n => n !== item.ordinary && !n.startsWith('The website really belongs') && !n.startsWith('This link opens a direct chat'));
    if (!item.notes.length) item.notes.push('Heed did not spot a pattern it knows. That does not mean the link is all right to open.');
    return item;
  }

  function extract(text) {
    const found = [];
    for (const m of text.matchAll(URL_PATTERN)) found.push({ text: trimEnd(m[0]), start: m.index, end: m.index + trimEnd(m[0]).length });
    for (const m of text.matchAll(DEFANGED_PATTERN)) {
      const t = trimEnd(m[0].replace(/[)\]]+$/, s => (m[0].endsWith('[.]') ? s : '')));
      if (found.some(f => m.index < f.end && m.index + t.length > f.start)) continue;
      found.push({ text: t, start: m.index, end: m.index + t.length });
    }
    // Addresses written without https:// or www, such as "usps-help.example.com/pay". Needs a real ending (com, net, ...) and a slash, so file names and sentences are left alone.
    const taken = found.map(f => [f.start, f.end]);
    for (const m of text.matchAll(BARE_PATTERN)) {
      const t = trimEnd(m[0]), host = t.split(/[/?#]/)[0].toLowerCase();
      if (taken.some(([s, e]) => m.index < e && m.index + t.length > s)) continue;
      if (m.index > 0 && /[@\w.-]/.test(text[m.index - 1])) continue;
      if (!(Psl.isTld(host.split('.').pop()) || RESERVED.has(host.split('.').pop()))) continue;
      found.push({ text: t, start: m.index, end: m.index + t.length });
    }
    for (const m of text.matchAll(/\bapplescript:[^\s"'<>]+/gi)) {
      const t = trimEnd(m[0].split(/[,;|](?=(?:https?|hxxps?):\/\/|www\.|[\w-]+(?:\.[\w-]+)+\/)/i)[0]), end = m.index + t.length;
      // Inside a web address it is only part of that address, not a link of its own.
      const web = found.find(f => f.start < m.index && f.end > m.index && /^(?:h(?:tt|xx)ps?:|[\w-]+(?:\.[\w-]+)+)/i.test(f.text));
      if (web) {
        if (!/^applescript:\/\//i.test(t) || !/[,;|]/.test(text[m.index - 1])) continue;
        // Two links stuck together with a comma: keep both, each on its own.
        web.text = trimEnd(text.slice(web.start, m.index - 1)); web.end = web.start + web.text.length;
      }
      for (let i = found.length - 1; i >= 0; i--) if (found[i].start < end && found[i].end > m.index) found.splice(i, 1);
      found.push({ text: t, start: m.index, end });
    }
    found.sort((a, b) => a.start - b.start);
    return found;
  }

  function checkLink(input) {
    const result = { empty: false, truncated: false, links: [], limits: LIMITS };
    let text = String(input == null ? '' : input).trim();
    if (!text) { result.empty = true; return result; }
    if (text.length > LIMIT) { text = text.slice(0, LIMIT); result.truncated = true; }
    // "cut" means the address may go on past the point where Heed stopped reading it. Only closing punctuation and then a space or the end is a clean stop.
    const goesOn = rest => !/^[)\]"'>.,;:!?]*(?:\s|$)/.test(rest) || /^[)\]"'>.,;:!?]*\s+(?:[&%?#@=\/\\]|(?!https?:\/\/)[^\s=%]*[=%])/i.test(rest);
    let found = extract(text).map(f => ({ text: f.text, cut: result.truncated || /[=&]$/.test(f.text) || goesOn(text.slice(f.end)) }));
    if (!found.length && !/\s/.test(text) && (text.includes('.') || /\[\.\]|\(\.\)/.test(text))) found = [{ text, cut: result.truncated }];
    const seen = new Set();
    for (const f of found) { const id = f.text + (f.cut ? ' cut' : ''); if (seen.has(id) || result.links.length >= 10) continue; seen.add(id); result.links.push(checkOne(f.text, 0, f.cut)); }
    return result;
  }

  const isShortener = host => SHORTENERS.has(String(host || '').toLowerCase());
  const api = { checkLink, extract, isShortener, COMPANY_SITES, LIMIT, LIMITS };
  if (typeof module !== 'undefined') { module.exports = api; return; }
  root.HeedLink = api;
})(typeof window !== 'undefined' ? window : globalThis);
