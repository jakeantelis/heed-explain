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
    'Tell someone you trust what you were asked to do.'
  ] };
  // A family plan to agree ahead of time, in person. Copied as plain text; Heed stores nothing.
  const PLAN = { title: 'Make a family plan before it happens', items: [
    'Agree a code word in person. Do not send it in a message, and pick something nobody could guess from social media. Change it after it has been used.',
    'Decide who calls whom back, and keep the real numbers for family and your bank saved in your contacts.',
    'If anyone asks for money or codes in a hurry, even in a voice you know, hang up and call back on the saved number.',
    'It is fine to say: I will call you right back. Real people will understand.'
  ] };
  function planText() { return PLAN.title + '\n\n' + PLAN.items.map((t, i) => (i + 1) + '. ' + t).join('\n') + '\n\nMade with Heed by StillSentry. Nothing about this plan was saved or sent.'; }
  const api = { TITLE, INTRO, POINTS, LINK, PAUSE, PLAN, planText };
  if (typeof module !== 'undefined' && module.exports) module.exports = api; else root.HeedGuide = api;
})(typeof window !== 'undefined' ? window : globalThis);
