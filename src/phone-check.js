/* Heed: describes a phone number in plain words. Pure logic, no dependencies, nothing is looked up or called.
   It can say which country a country code belongs to and point out a few well-known patterns.
   It cannot tell who owns a number, and the number a call or text shows can be faked. */
(function (root) {
  'use strict';
  // libphonenumber (Google, Apache-2.0, packaged by google-libphonenumber, MIT) knows each country's number rules, offline.
  const LPN = root.libphonenumber || (typeof require === 'function' ? (() => { try { return require('./vendor/libphonenumber.js'); } catch (e) { return null; } })() : null);
  // What libphonenumber says about the kind of line, in plain words. Never a verdict about who is calling.
  function kindNotes(text, intl, out) {
    if (!LPN) return;
    let pnu, num;
    try { pnu = LPN.PhoneNumberUtil.getInstance(); num = pnu.parseAndKeepRawInput(text, 'US'); } catch (e) { return; }
    if (!pnu.isValidNumber(num)) { out.notes.push('These digits do not match a real numbering pattern' + (intl ? '' : ' for the United States') + '. That can be a typo, or a number that was made up.'); return; }
    const T = LPN.PhoneNumberType, k = pnu.getNumberType(num);
    if (k === T.PREMIUM_RATE && !out.flagged) { out.notes.push('This is a premium-rate number. Calls and texts to these can cost a lot more than normal.'); out.flagged = true; }
    else if (k === T.SHARED_COST) out.notes.push('This is a shared-cost number, so you may pay part of the price of the call.');
    else if (k === T.TOLL_FREE) out.notes.push('This is a toll-free number. Calling it is free, but anyone can get one, so it does not show who is behind it.');
    else if (k === T.VOIP) out.notes.push('This is an internet-based (VoIP) number. These can be set up in minutes from anywhere, so the number does not show where the caller really is.');
    else if (k === T.PERSONAL_NUMBER && !/personal number/.test(out.notes.join(' '))) out.notes.push('This is a “personal number” that can be forwarded to any phone anywhere.');
  }

  const LIMITS = 'Heed describes the shape of the number only. It cannot tell who owns it or whether they are who they say. The number shown on a call or text can be faked, so a number that looks right is not proof, and one that looks odd is not proof either. Check by contacting the company or person using a number you already have.';

  // Country calling codes (a prefix-free list of common ones). Unknown codes are described as international.
  const CODES = { 1: 'the United States or Canada (or a nearby island group)', 7: 'Russia or Kazakhstan', 20: 'Egypt', 27: 'South Africa', 30: 'Greece', 31: 'the Netherlands', 32: 'Belgium', 33: 'France', 34: 'Spain', 36: 'Hungary', 39: 'Italy', 40: 'Romania', 41: 'Switzerland', 43: 'Austria', 44: 'the United Kingdom, Jersey, Guernsey or the Isle of Man', 45: 'Denmark', 46: 'Sweden', 47: 'Norway', 48: 'Poland', 49: 'Germany', 51: 'Peru', 52: 'Mexico', 53: 'Cuba', 54: 'Argentina', 55: 'Brazil', 56: 'Chile', 57: 'Colombia', 58: 'Venezuela', 60: 'Malaysia', 61: 'Australia', 62: 'Indonesia', 63: 'the Philippines', 64: 'New Zealand', 65: 'Singapore', 66: 'Thailand', 81: 'Japan', 82: 'South Korea', 84: 'Vietnam', 86: 'China', 90: 'Türkiye', 91: 'India', 92: 'Pakistan', 93: 'Afghanistan', 94: 'Sri Lanka', 95: 'Myanmar', 98: 'Iran', 212: 'Morocco', 213: 'Algeria', 216: 'Tunisia', 218: 'Libya', 233: 'Ghana', 234: 'Nigeria', 254: 'Kenya', 255: 'Tanzania', 256: 'Uganda', 351: 'Portugal', 352: 'Luxembourg', 353: 'Ireland', 354: 'Iceland', 355: 'Albania', 358: 'Finland', 359: 'Bulgaria', 370: 'Lithuania', 371: 'Latvia', 372: 'Estonia', 380: 'Ukraine', 381: 'Serbia', 385: 'Croatia', 386: 'Slovenia', 420: 'Czechia', 421: 'Slovakia', 852: 'Hong Kong', 853: 'Macau', 855: 'Cambodia', 880: 'Bangladesh', 886: 'Taiwan', 960: 'the Maldives', 961: 'Lebanon', 962: 'Jordan', 964: 'Iraq', 965: 'Kuwait', 966: 'Saudi Arabia', 971: 'the United Arab Emirates', 972: 'Israel', 973: 'Bahrain', 974: 'Qatar', 977: 'Nepal' };
  // Island nations that share the "+1" code with the US and Canada. They look like US numbers but are not.
  const NANP_ISLANDS = { 242: 'the Bahamas', 246: 'Barbados', 264: 'Anguilla', 268: 'Antigua and Barbuda', 284: 'the British Virgin Islands', 345: 'the Cayman Islands', 441: 'Bermuda', 473: 'Grenada', 649: 'the Turks and Caicos Islands', 664: 'Montserrat', 721: 'Sint Maarten', 758: 'Saint Lucia', 767: 'Dominica', 784: 'Saint Vincent and the Grenadines', 809: 'the Dominican Republic', 829: 'the Dominican Republic', 849: 'the Dominican Republic', 868: 'Trinidad and Tobago', 869: 'Saint Kitts and Nevis', 658: 'Jamaica', 876: 'Jamaica' };

  function codeOf(digits) { for (const n of [1, 2, 3]) { const c = digits.slice(0, n); if (Object.prototype.hasOwnProperty.call(CODES, c)) return c; } return ''; }

  // Describe one number written as the person wrote it.
  function describe(raw) {
    const text = String(raw).trim().slice(0, 40);
    const digits = text.replace(/\D/g, '');
    const out = { text, digits: digits.length, notes: [], flagged: false };
    if (digits.length < 7 || digits.length > 15) return null;
    const intl = /^\s*(\+|00)/.test(text);
    let national = digits;
    if (/^\s*00/.test(text)) national = digits.slice(2);
    if (!intl) {
      out.notes.push('There is no country code (such as +1 or +44), so Heed cannot tell which country this number is from.');
      const nanp = digits.length === 10 ? digits : (digits.length === 11 && digits[0] === '1' ? digits.slice(1) : '');
      if (nanp) {
        const area = nanp.slice(0, 3);
        if (NANP_ISLANDS[area]) { out.notes.push('If this is a North American (+1) number, the area code ' + area + ' belongs to ' + NANP_ISLANDS[area] + '. Calls to it can cost more than a US call, depending on your plan. Calling back an unknown number like this is a known way people get charged.'); out.flagged = true; }
        else if (area === '900') { out.notes.push('If this is a North American (+1) number, numbers starting 900 are premium-rate numbers that charge per minute.'); out.flagged = true; }
      }
    }
    else {
      const code = codeOf(national);
      if (!code) out.notes.push('The number starts with an international code Heed does not know, so it cannot say which country it is from.');
      else {
        const rest = national.slice(code.length);
        if (code === '1') {
          const area = rest.slice(0, 3);
          if (NANP_ISLANDS[area]) { out.notes.push('This looks like a US or Canadian number, but the area code ' + area + ' belongs to ' + NANP_ISLANDS[area] + '. Calls to it can cost more than a US call, depending on your plan. Calling back an unknown number like this is a known way people get charged.'); out.flagged = true; }
          else if (area === '900') { out.notes.push('Numbers starting 900 are premium-rate numbers that charge per minute.'); out.flagged = true; }
          else out.notes.push('The code +1 is shared by the United States, Canada and a number of nearby islands.');
        } else {
          out.notes.push('The code +' + code + ' is ' + CODES[code] + '’s country code. Calls and texts to other countries can cost more.');
          if (code === '44' && /^9/.test(rest)) { out.notes.push('UK numbers starting 09 are premium-rate and can cost a lot per minute.'); out.flagged = true; }
          if (code === '44' && /^70/.test(rest)) out.notes.push('UK numbers starting 070 are “personal numbers” that can be forwarded anywhere, and calls can cost more.');
        }
      }
      if (/^88[23]/.test(national)) { out.notes.push('Numbers starting +882 or +883 are on shared international networks, and calls to them can be charged at high rates.'); out.flagged = true; }
    }
    kindNotes(text, intl, out);
    return out;
  }

  // Find numbers inside longer text.
  function findNumbers(text) {
    const found = []; const seen = new Set();
    const re = /(?:\+|\b00)?\(?\d[\d\s().\-]{5,18}\d/g; let m;
    const src = String(text).replace(/\r\n/g, '\n').slice(0, 20000); // a Windows line ending is one line break
    while ((m = re.exec(src)) && found.length < 20) {
      const s = m[0];
      if (/^\d{4}[-./]\d{1,2}[-./]\d{1,2}$/.test(s.trim()) || /^\d{1,2}[-./]\d{1,2}[-./]\d{2,4}$/.test(s.trim())) continue; // dates
      const d = describe(s); if (!d || seen.has(d.text)) continue; seen.add(d.text); found.push(d);
    }
    return found;
  }

  function checkNumber(text) {
    const t = String(text || '').trim();
    if (!t) return { empty: true };
    const numbers = findNumbers(t);
    return { empty: false, numbers, limits: LIMITS };
  }

  const api = { checkNumber, findNumbers, describe, LIMITS };
  if (typeof module !== 'undefined' && module.exports) module.exports = api; else root.HeedPhone = api;
})(typeof window !== 'undefined' ? window : globalThis);
