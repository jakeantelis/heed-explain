/* Heed: the short guide shown with voice notes, recordings and pictures. Plain words only, no checking logic.
   It never says whether a voice or picture is real. It explains why that can't be judged by ear or eye, and what to do instead.
   Source for the advice: the US Federal Trade Commission's consumer alert on AI voice cloning (checked in a browser 2026-12-11: it says not to trust the voice, to call the person on a number you know is theirs, and to try another family member or friend). */
(function (root) {
  'use strict';
  const TITLE = 'No method is foolproof. Here are things to check';
  const INTRO = 'Heed cannot tell you whether a voice or picture is real, and neither can any other tool or your own ear. Voices can be copied from a few seconds of audio, and pictures can be made or changed. So instead of trusting one test, try several of these. The more you do, the safer you are, and none of them is a guarantee.';
  const POINTS = [
    'Check the request, not the voice. Is it urgent, secret, or asking for money, gift cards, crypto or codes? That is the biggest clue, whoever is speaking.',
    'Call back. Hang up and call the person on a number you already have. If you cannot reach them, try another family member or friend.',
    'Ask something only the real person would know, or use a code word you agreed in person.',
    'Check where it came from. Who sent or forwarded it, and does a source you already trust show the same thing?',
    'Look for a record. Some tools label what they make. A photo may carry content credentials (Heed reads them), and some companies offer a checker for audio made with their own tool. Finding nothing proves nothing.',
    'Tools that guess can help as one more hint, but they are often wrong both ways. Never let one result make the decision.',
    'Tell someone you trust before you act, and take your time with money, codes and passwords.'
  ];
  const LINK = { text: 'Official advice from the US Federal Trade Commission on voice cloning', href: 'https://consumer.ftc.gov/consumer-alerts/2023/03/scammers-use-ai-enhance-their-family-emergency-schemes' };
  // Shown when a message has two or more pressure patterns: slows things down, never judges.
  const PAUSE = { title: 'Pause before you act', steps: [
    'Do not send money, codes or passwords yet.',
    'Hang up or stop replying. Then contact the person or company using a number you already have, not one from this message or call.',
    'Tell someone you trust what you were asked to do.',
    'Unsure? Ask someone you know. If nobody’s life is at risk, you can also call your local police non-emergency line. If someone is in danger, call emergency services now.',
    'These are general tips and opinions, not legal advice.',
    'People who care about you won’t mind that you checked. If it still feels off, slow down and HEED.'
  ] };
  // A code word plan to agree ahead of time, in person. Copied as plain text; Heed stores nothing.
  const PLAN = { title: 'Agree a code word before it happens', items: [
    'Agree a code word in person. Do not send it in a message, and pick something nobody could guess from social media. Change it after it has been used.',
    'Decide who calls whom back, and keep the real numbers for family and your bank saved in your contacts.',
    'If anyone asks for money or codes in a hurry, even in a voice you know, hang up and call back on the saved number.',
    'It is fine to say: I will call you right back. Real people will understand.'
  ] };
  function planText() { return PLAN.title + '\n\n' + PLAN.items.map((t, i) => (i + 1) + '. ' + t).join('\n') + '\n\nMade with Heed by StillSentry. Nothing here was saved or sent.'; }
  // For someone who already clicked, paid or shared something. General steps from official consumer advice; not professional advice.
  const AFTER = { title: 'Already clicked, paid or shared something?', intro: 'It happens to careful people. Acting quickly helps. These are general steps, not legal or financial advice.', groups: [
    { when: 'You gave a password or signed in on a page you were sent', steps: ['Change that password now, on the real website. Type the address yourself.', 'Change it everywhere else you used the same password.', 'Turn on two-step sign-in for important accounts.', 'Sign out of other devices if the site lets you.'] },
    { when: 'You sent money, crypto or gift cards', steps: ['Call your bank or card company right away, using the number on your card or statement. Ask if the payment can be stopped or disputed.', 'For gift cards, call the company on the card and report what happened.', 'Keep the messages, receipts and numbers. Do not send more, even if they promise to fix it.'] },
    { when: 'You shared a code or an ID number', steps: ['A one-time code works like a password. Contact the company that sent it and tell them.', 'If you gave a Social Security or other ID number, the US government site identitytheft.gov has a step-by-step recovery plan.'] },
    { when: 'You installed something, opened a file or let someone control your computer', steps: ['Disconnect from the internet and stop the remote-access program.', 'Delete what you installed and run your system updates.', 'From a different device, change important passwords. Ask someone you trust or the maker’s official support for help.'] }
  ], report: { text: 'Report it (US): reportfraud.ftc.gov', href: 'https://reportfraud.ftc.gov/' }, elsewhere: 'Outside the US, look for your country’s official government fraud-reporting site. Open it yourself, don’t follow a link someone sent you.' };
  function afterText() { return AFTER.title + '\n\n' + AFTER.intro + '\n\n' + AFTER.groups.map(g => g.when + '\n' + g.steps.map((t, i) => '  ' + (i + 1) + '. ' + t).join('\n')).join('\n\n') + '\n\n' + AFTER.report.text + '\n' + AFTER.elsewhere; }
  // A short note to send to someone you trust, so you are not deciding alone. `summary` is optional (what Heed noticed).
  const ASK = 'Hi, I got something that feels off and I want a second pair of eyes before I click, pay, reply or share anything. Could you look at it with me?';
  function askText(summary) { return ASK + (summary ? '\n\nHere is what Heed pointed out:\n' + summary : '') + '\n\nPlease call me, using a number we both already have.'; }
  const api = { ASK, askText, TITLE, INTRO, POINTS, LINK, PAUSE, PLAN, planText, AFTER, afterText };
  if (typeof module !== 'undefined' && module.exports) module.exports = api; else root.HeedGuide = api;
})(typeof window !== 'undefined' ? window : globalThis);
