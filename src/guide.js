/* Heed: the short guide shown with voice notes, recordings and pictures. Plain words only, no checking logic.
   It never says whether a voice or picture is real. It explains why that can't be judged by ear or eye, and what to do instead.
   Source for the advice: the US Federal Trade Commission's family emergency scams page. */
(function (root) {
  'use strict';
  const TITLE = 'If you are unsure about a voice or a picture';
  const POINTS = [
    'A voice can be copied from a few seconds of audio, so a familiar voice is not proof of who is speaking. Pictures can be made or changed too.',
    'Heed cannot tell you whether a voice or picture is real, and no tool can promise that. It only points out what is said and what the file says about itself.',
    'If someone asks for help, hang up and call them back on a number you already have. If you cannot reach them, try another family member or friend.',
    'Ask something only the real person would know, or agree a code word in person ahead of time.',
    'Take your time with money, codes and passwords, especially if you are told to hurry or keep it secret.',
    'For a picture, ask where it came from and whether a source you already trust shows the same thing.'
  ];
  const LINK = { text: 'Official advice from the US Federal Trade Commission', href: 'https://consumer.ftc.gov/scams/family-emergency-scams' };
  const api = { TITLE, POINTS, LINK };
  if (typeof module !== 'undefined' && module.exports) module.exports = api; else root.HeedGuide = api;
})(typeof window !== 'undefined' ? window : globalThis);
