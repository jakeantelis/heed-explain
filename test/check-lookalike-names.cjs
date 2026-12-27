// Addresses that borrow a well-known company name must be pointed out on their own, without a message around them.
// Genuine company addresses, and ordinary sites that only happen to look similar, must stay quiet.
'use strict';
const assert = require('node:assert/strict');
const { checkLink } = require('../src/link-check.js');
const { checkMessage } = require('../src/message-check.js');
const one = u => checkLink(u).links[0];

const FAKE = {
  PayPal: ['paypa1.com', 'paypal-secure.com', 'paypalsecure.com', 'secure-paypal.net', 'paypaI.com', 'www.paypa1.com', 'paypa1.example.com', 'paypal.top', 'paypal.com-verify.top', 'pay-pal-login.com', 'paypl.com', 'paypol-login.com', 'paypol.top', 'paypal-resolution.com'],
  Microsoft: ['micros0ft.com', 'micros0ft-login.com', 'microsoft-login-help.com', 'rnicrosoft.com', 'microsoftlogin.com', 'microsfot.com', 'mircosoft.com', 'office365-login.com', 'outlook-verify.com', 'microsoftonline-login.com', 'rnicrosoftonline.com'],
  Amazon: ['arnazon.com', 'amazon-refund.shop', 'amaz0n-billing.com', 'amazon.top', 'amzon.com', 'amazonprime-billing.com', 'amazon-order.com', 'amazon-delivery.net'],
  Chase: ['chase-verify.net', 'secure-chase-login.com', 'chase-bank.com', 'chasebank-login.com'],
  USPS: ['usps-redelivery.top', 'usps-tracking-help.com', 'uspstracking.com', 'usps.delivery-fee.top', 'usps-postal.com'],
  FedEx: ['fedex-delivery.com', 'fedexdelivery.net'],
  'Bank of America': ['bank-of-america-login.com'],
  'American Express': ['amex-login.com'], Citi: ['citi-login.com'], 'U.S. Bank': ['usbank-login.com'], Medicare: ['medicare-refund.com'], Venmo: ['venmo-help.com'],
  'T-Mobile': ['t-mobile-billing.com'],
  UPS: ['ups-redelivery.com'],
  DHL: ['dhl-parcel-fee.com'],
  Apple: ['appleid-support.info', 'apple-id-verify.com', 'icloud-login.net', 'applesupport.com', 'apple.com-id.top', 'icloud-findmy.com'],
  Google: ['g00gle.com', 'google-verify.com', 'gmail-login.net'],
  Netflix: ['netfIix.com', 'netflix-billing.com', 'netflx.com', 'netflix-payment.com', 'netflix-renewal.com'],
  Coinbase: ['coinbase-wallet.app', 'co1nbase.com'],
  'Wells Fargo': ['wellsfargo-alert.com', 'we11sfargo.com', 'wells-fargo-login.com'],
  'the IRS': ['irs-refund.com', 'irs-gov.com'],
  Facebook: ['faceb00k.com', 'facebook-support.net'],
};
for (const [name, hosts] of Object.entries(FAKE)) for (const h of hosts) {
  const l = one('https://' + h + '/');
  assert.ok(l.flagged, h + ' must be noticed');
  assert.ok(l.notes.some(n => n.includes(name)), h + ' must name ' + name + ': ' + l.notes.join(' | '));
  assert.ok(!/\b(fake|scam|phishing|dangerous|legit)\b/i.test(l.notes.join(' ')), h + ' must stay a clue, not a verdict');
}

const QUIET = [
  // Genuine company addresses
  'www.paypal.com/signin', 'paypal.me/sam', 'login.live.com', 'login.microsoftonline.com', 'www.office.com', 'www.microsoft.com/en-us', 'microsoft.de',
  'accounts.google.com', 'www.google.co.uk', 'google.fr', 'support.google.com', 'mail.google.com', 'www.amazon.com/gp/css', 'www.amazon.co.uk', 'amazon.com.tr', 'pay.amazon.com',
  'signin.aws.amazon.com', 'aws.amazon.com', 'amazon.jobs', 'www.chase.com', 'secure.chase.com', 'tools.usps.com', 'www.ups.com/track', 'www.dhl.com', 'www.dhl.de', 'www.dhlparcel.nl/nl/volg-uw-zending',
  'appleid.apple.com', 'support.apple.com', 'www.icloud.com', 'www.netflix.com/login', 'www.coinbase.com', 'wellsfargo.com', 'www.irs.gov/refunds', 'www.facebook.com/login', 'm.facebook.com',
  'www.citi.com', 'www.costco.com', 'www.homedepot.com', 'www.t-mobile.com', 'www.att.com', 'cash.app', 'amazonpay.com', 'paypalobjects.com', 'googleapis.com', 'facebookmail.com',
  // Companies on someone else's service, and news or fan sites about them
  'microsoft.okta.com', 'apple.stackexchange.com', 'paypal.github.io', '9to5google.com', 'macrumors.com', 'appleinsider.com', 'androidcentral.com',
  // Ordinary names that come close
  'chasecenter.com', 'chase-smith.com', 'pineapple.com', 'apple-orchard.com', 'applebees.com', 'snapple.com', 'upstart.com', 'ups-battery.com', 'startups.com', 'pushups-help.com', 'grownups-support.org',
  'city.com', 'citizen.com', 'capacities.io', 'horizon.com', 'infinity.com', 'affinity.com', 'racebook.com', 'amazonia.org', 'amazon-rainforest.org', 'first-irs.com', 'medicareadvantage.com',
  'medicare-plans.com', 'mediware.com', 'purchase-verify.com', 'google.dev', 'costcontrol.com', 'venmore.com', 'modern.com', 'learn.com', 'barnesandnoble.com', 'stern-login.com', 'netflow.com', 'instagantt.com', 'walmartha.com',
  // Real organizations and names one letter away from a famous one
  'citybank.com', 'concast.com', 'capitaline.com', 'payal.com', 'payal-jewellers.com', 'appie.nl', 'gmall.com', 'lcloud.com', 'comcash.com', 'xfinite.com',
  'macrosoft.com', 'walmark.com', 'citizensbank.com', 'security-bank.com', 'office-support.com', 'icloudready.com', 'amazone.de', 'applied.com', 'papal.com', 'paypay.ne.jp', 'netflix.shop', 'outlook-magazine.com', 'fedexfield.com', 'chase-bankruptcy-law.com', 'paypal.zendesk.com', 'netflix.support-vendor.com', 'com-pact.org',
  'gooogle.com', 'wellsfargorewards.com', 'microsoftrewards.com', 'paypalservice.com', 'microsoft-payment.com', 'amazon-payments.com', 'venmo-payment.com', 'netflix-service.com', 'chase-payments.com', 'apple-service-center.com', 'ups-service.com', 'amazonia-delivery.com', 'paypay-service.com', 'www.dhlparcel.co.uk', 'www.dhlparcel.be', 'www.dhlparcel.es', 'citbank.com', 'paypal-support.com', 'microsoftupdate.com', 'wallmart.com', 'microsoftonline-p.com',
  'github.com/login', 'okta.com', 'checkout.stripe.com/c/pay/x', 'heed.app', 'stillsentry.com',
];
for (const h of QUIET) { const l = one('https://' + h); assert.ok(!l.flagged, h + ' must stay quiet: ' + l.notes.join(' | ')); }

// A company's own sign-in page handing you on to that same company is ordinary.
const ms = 'https://login.microsoftonline.com/common/oauth2/v2.0/authorize?client_id=x&redirect_uri=';
const own = one(ms + encodeURIComponent('https://outlook.office.com/mail'));
assert.ok(!own.flagged, 'Microsoft sign-in to its own Outlook stays quiet');
assert.ok(own.notes.some(n => n.includes('office.com')), 'and still says where it goes');
assert.ok(!one('https://accounts.google.com/ServiceLogin?continue=x&next=' + encodeURIComponent('https://www.youtube.com/')).flagged, 'Google to YouTube stays quiet');
// Anywhere else is still pointed out: a real sign-in page can be used to send people on to a stranger's site.
for (const to of ['https://evil.example/x', 'https://micros0ft-login.com/', 'https://forms.office.com/r/abc', 'https://office.com.evil.top/', 'http://outlook.office.com/', 'https://user@office.com/']) assert.ok(one(ms + encodeURIComponent(to)).flagged, 'still noticed: ' + to);
assert.ok(one('https://login.microsoftonline.com.evil.top/?redirect_uri=' + encodeURIComponent('https://outlook.office.com/')).flagged);
assert.ok(one('https://evil.top/?redirect_uri=' + encodeURIComponent('https://outlook.office.com/')).flagged);
assert.ok(one('https://www.google.com/url?q=' + encodeURIComponent('https://paypa1.com/')).notes.some(n => n.includes('PayPal')), 'seen through a redirect');

// The quiet is only for a link that leads to the company's own page and nowhere else.
// A second address, or one tucked inside the destination, is pointed out by name.
const E = encodeURIComponent, evil = 'https://evil.example/', ol = E('https://outlook.office.com/mail');
const HIDDEN = {
  'inside the destination': ms + E('https://outlook.office.com/owa/?url=' + E(evil)),
  'inside, under a name Heed does not know': ms + E('https://outlook.office.com/owa/?zzz=' + E(evil)),
  'inside, encoded many times': ms + E('https://outlook.office.com/owa/?url=' + Array.from({ length: 14 }).reduce(E, evil)),
  'second address after': ms + ol + '&next=' + E(evil),
  'second address, unknown name': ms + ol + '&zzz=' + E(evil),
  'same name twice': ms + ol + '&redirect_uri=' + E(evil),
  'second address before': 'https://login.microsoftonline.com/x?zzz=' + E(evil) + '&redirect_uri=' + ol,
  'after a # sign': ms + ol + '#next=' + E(evil),
  'without https': ms + ol + '&next=' + E('//evil.example/'),
  'bare name': ms + ol + '&next=evil.example',
  'backslashes': ms + ol + '&next=' + E('https:\\\\evil.example/'),
  'one slash': ms + ol + '&next=' + E('https:/evil.example/'),
  'broken code beside it': ms + ol + '&a=%zz&next=' + E(evil),
  'split by a tab': ms + ol + '&next=ht%09tps%3A%2F%2Fevil.example',
  'real name before an @': ms + ol + '&next=' + E('https://outlook.office.com@evil.example/'),
  'Google sign-in, through YouTube': 'https://accounts.google.com/x?continue=' + E('https://www.youtube.com/redirect?q=' + E(evil)),
  'Google sign-in, through Google': 'https://accounts.google.com/x?continue=' + E('https://www.google.com/url?q=' + E(evil)),
  'login.live.com': 'https://login.live.com/x?redirect_uri=' + E('https://outlook.live.com/owa/?url=' + E(evil)),
};
const cont = 'https://accounts.google.com/ServiceLogin?continue=';
// Harder ones. Heed may not manage to name the other address, but it must not call the link the company's own.
const TRICKY = [
  ms + 'https%3A%2F%2Foutlook.office.com%252F%40evil.example%2F', ms + 'https%3A%2F%2Foutlook.office.com%2523%40evil.example%2F',
  ...['%26', '%20', '%22'].map(x => ms + ol + '&next=https%3A%2F%2Foutlook.office.com' + x + '%40evil.example%2F'),
  ...[')', ']', "'"].map(x => ms + ol + '&x=' + x + '&next=' + E(evil)),
  ...['%2F%2Fevil%E3%80%82com%2F', '%2F%2F3232235777%2F', '%01//evil.example/', 'ftp%3A%2F%2Fevil.example%2F', 'https%3Aevil.example', '%2F%5Cevil.example', '%2F%09%2Fevil.example'].map(x => ms + ol + '&next=' + x),
  ms + ol + '&state=' + E('{"r":"//evil.example/"}'), ms + ol + '&a=' + 'b'.repeat(5000) + '&next=' + E(evil),
  // The address goes on past a character where Heed stops reading, over a line break, or past the length limit.
  ...["'", ')', ']', '"', '<'].map(x => ms + 'https://outlook.office.com' + x + '@evil.example/'),
  ...[2100, 5100].map(n => ms + "https://outlook.office.com/&x='" + 'b'.repeat(n) + '&next=' + E(evil)),
  ...['\n', '\t', '\r\n'].map(x => ms + 'https://outlook.office.com/' + x + '&next=' + E(evil)),
  ms + ol + '&next=\n' + E(evil), ms + ol + '&next=\n' + evil, ms + ol + '&ne\nxt=' + E(evil),
  ms + E('https://outlook.office.com//evil.example/'), ms + ol + '#x', ms + ol + '&%6eext=' + E(evil),
];
for (const u of TRICKY) { const l = one(u); assert.ok(l.flagged && !l.ordinary, 'must not be called the company\'s own: ' + u.slice(0, 200)); }
for (const u of [cont + E(evil), cont + E('https://www.youtube.com/redirect?q=' + E(evil))]) assert.ok(one(u).notes.some(n => n.includes('evil.example')), u);
for (const [what, u] of Object.entries(HIDDEN)) {
  const l = one(u);
  assert.ok(l.flagged, 'noticed, ' + what);
  assert.ok(l.notes.some(n => n.includes('evil.example')), 'names the other address, ' + what + ': ' + l.notes.join(' | '));
}
const OWN = [
  ...['https://www.google.co.uk/', 'https://www.google.de/', 'https://www.google.ca/', 'https://youtu.be/abc', 'https://www.waze.com/', 'https://www.youtube.com/', 'https://forms.gle/abc', 'https://ai.google.dev/', 'https://notebooklm.google/', 'https://www.google.com/maps?q=https://x.com', 'https://www.google.com/search?q=https://www.nytimes.com'].map(x => cont + E(x)),
  'https://accounts.google.com/o/oauth2/v2/auth?redirect_uri=' + E('https://developers.google.com/oauthplayground') + '&response_type=code&client_id=x&scope=' + E('https://www.googleapis.com/auth/drive.readonly'),
  'https://accounts.google.com/ServiceLogin?service=youtube&continue=' + E('https://www.youtube.com/signin?action_handle_signin=true&app=desktop&hl=en&next=' + E('/watch?v=abc')) + '&hl=en',
  'https://accounts.google.com/ServiceLogin?service=mail&continue=' + E('https://mail.google.com/mail/u/0/') + '&followup=' + E('https://mail.google.com/mail/'),
  'https://accounts.google.com/AccountChooser?Email=' + E('sam@example.com') + '&continue=' + E('https://docs.google.com/document/d/abc/edit?usp=sharing'),
  ms + ol + '&response_type=code&scope=' + E('openid profile https://graph.microsoft.com/User.Read') + '&login_hint=' + E('sam@contoso.com') + '&domain_hint=contoso.com&state=AbC%2Fd9x%3D%3D&nonce=1.2.3',
  ms + ol + '&post_logout_redirect_uri=' + E('https://www.office.com/'),
  'https://login.live.com/x?redirect_uri=' + E('https://outlook.live.com/owa/'),
];
for (const [a, b] of [['(', ')'], ['', '.'], ['"', '"'], ['Sign in here: ', '\n\nThanks, Sam'], ['', '\nhttps://www.office.com/?a=b']]) assert.ok(!one(a + ms + ol + b).flagged, 'still quiet inside a sentence: ' + a + b);
for (const u of OWN) assert.ok(!one(u).flagged, 'the company\'s own sign-in stays quiet: ' + one(u).notes.join(' | '));

// Defanged and capital-letter forms.
assert.ok(one('hxxps://paypa1[.]com/x').flagged);
assert.ok(one('HTTPS://WWW.PAYPAL.COM/').flagged === false, 'all capitals is not a disguise');
assert.ok(one('https://PayPal.com/').flagged === false);
// In a message, the company is named once, not twice.
const m = checkMessage('PayPal: sign in at https://paypal-secure.com now').links[0];
assert.equal(m.notes.filter(n => n.includes('PayPal')).length, 1, m.notes.join(' | '));
const d = checkMessage('PayPal: sign in at https://paypa1.com now').links[0].notes.join(' ');
assert.ok(/Look closely at the spelling/.test(d) && d.split('type its own address').length === 2, 'spelling kept, advice said once: ' + d);
// Long or odd input stays quick and never throws.
const t0 = Date.now();
for (const s of ['a'.repeat(5000) + '.com', 'https://' + 'paypal-'.repeat(600) + 'login.com', 'https://' + 'l1'.repeat(2000) + '.com', 'https://-.com', 'https://...', 'https://xn--.com', ms + ol + '&next=' + '%25'.repeat(1500), ms + ol + '&next=%' + '25'.repeat(2200), ms + ol + '&next=' + '.'.repeat(4500)]) checkLink(s);
assert.ok(Date.now() - t0 < 500, 'stays quick');
console.log('PASS: look-alike company addresses noticed, ' + QUIET.length + ' genuine and ordinary ones quiet');
