// Heed message check: points out pressure signs in a pasted text or email, in plain words.
// It only reads the text. Nothing is sent or saved, and it never says a message is genuine or a scam.
(function (root) {
  'use strict';
  // Well-known names that messages pretend to come from, and the websites each one really uses. If a message sounds like it is from one
  // of them but its link goes somewhere else, Heed says so. The list is short on purpose: only names that are hard to mix up with ordinary words.
  const BRANDS = [
    ['USPS', /\busps\b|postal service/i, ['usps.com', 'usps.gov']], ['Amazon', /\bamazon\b|\bamzn\b/i, ['amazon.com', 'amzn.com', 'amzn.to', 'amazon.co.uk', 'amazon.ca', 'amazon.de', 'amazon.in', 'amazon.fr', 'amazon.es', 'amazon.it', 'amazon.nl', 'amazon.com.au', 'amazon.co.jp', 'amazon.com.mx', 'amazon.com.br', 'a.co', 'amazon.se', 'amazon.sg', 'amazon.pl']],
    ['Netflix', /\bnetflix\b/i, ['netflix.com']], ['PayPal', /\bpaypal\b/i, ['paypal.com', 'paypal.me']], ['Venmo', /\bvenmo\b/i, ['venmo.com', 'paypal.com']],
    ['Apple', /\bapple (id|support|pay|account|icloud)\b|\bicloud\b/i, ['apple.com', 'icloud.com', 'apple.co', 'itunes.com', 'me.com']], ['Microsoft', /\bmicrosoft\b|\boutlook\b/i, ['microsoft.com', 'live.com', 'outlook.com', 'office.com', 'microsoftonline.com', 'hotmail.com', 'microsoft365.com', 'xbox.com', 'skype.com']],
    ['Google', /\bgoogle\b|\bgmail\b/i, ['google.com', 'gmail.com', 'g.co', 'goo.gl']], ['Wells Fargo', /\bwells ?fargo\b|\bwf fraud\b/i, ['wellsfargo.com']],
    ['Chase', /\bchase (bank|card|alert|fraud|online)\b|\bchase:/i, ['chase.com', 'jpmorganchase.com']], ['Bank of America', /\bbank of america\b|\bbofa\b/i, ['bankofamerica.com', 'bofa.com']],
    ['Capital One', /\bcapital ?one\b/i, ['capitalone.com']], ['U.S. Bank', /\bu\.?s\.? bank\b/i, ['usbank.com']], ['Navy Federal', /\bnavy ?federal\b/i, ['navyfederal.org']],
    ['American Express', /\bamerican express\b|\bamex\b/i, ['americanexpress.com', 'amex.com']], ['Citi', /\bcitibank\b|\bciti (bank|card|alert)\b/i, ['citi.com', 'citibank.com', 'citicards.com']],
    ['FedEx', /\bfedex\b/i, ['fedex.com']], ['UPS', /\bups (package|parcel|delivery)\b|\bunited parcel\b/i, ['ups.com']], ['DHL', /\bdhl\b/i, ['dhl.com']],
    ['the IRS', /\birs\b|\binternal revenue\b/i, ['irs.gov']], ['Social Security', /\bsocial security\b|\bssa\b/i, ['ssa.gov']], ['Medicare', /\bmedicare\b/i, ['medicare.gov', 'cms.gov', 'mymedicare.gov']],
    ['Comcast', /\bcomcast\b|\bxfinity\b/i, ['comcast.com', 'xfinity.com', 'comcast.net']], ['AT&T', /\bat&t\b/i, ['att.com', 'att.net']], ['Verizon', /\bverizon\b/i, ['verizon.com', 'verizonwireless.com']], ['T-Mobile', /\bt-?mobile\b/i, ['t-mobile.com']],
    ['Walmart', /\bwalmart\b/i, ['walmart.com']], ['Costco', /\bcostco\b/i, ['costco.com']], ['Home Depot', /\bhome ?depot\b/i, ['homedepot.com']], ['Coinbase', /\bcoinbase\b/i, ['coinbase.com']],
    ['Instagram', /\binstagram\b/i, ['instagram.com', 'instagr.am']], ['Facebook', /\bfacebook\b/i, ['facebook.com', 'fb.com', 'meta.com', 'fb.me', 'facebookmail.com']], ['Snapchat', /\bsnapchat\b/i, ['snapchat.com', 'snap.com']], ['Cash App', /\bcash ?app\b/i, ['cash.app', 'square.com', 'squareup.com']],
  ];
  const nameOnly = t => t.replace(/(?:https?:\/\/|www\.)\S+|\b[a-z0-9.-]+\.(?:com|net|org|co|io|info|xyz|top|app|link|site|me|gov|us)\b\S*/gi, ' ');

  const LIMIT = 5000;
  const LIMITS = 'This describes the text. It cannot tell you whether a message is real or fake, and it gives no guarantee either way. Finding nothing does not mean it is genuine, and finding something does not prove it is a scam. Real messages sometimes do these things too. If you are unsure, don’t reply or click. Contact the company or person using a number or website you already trust.';
  const linkApi = typeof module !== 'undefined' ? require('./link-check.js') : root.HeedLink;

  // Each category: a plain label, a short note, a Learn topic id, and short phrase patterns.
  const CATEGORIES = [
    // A request for money from someone writing to you: a large sum, or "I need money". Small everyday amounts are left alone.
    { id: 'money', label: 'Asks you for money', learn: 'attack-spear',
      note: 'Before you send anything, call the person or company on a number you already have. Money sent in a hurry is hard to get back.',
      re: /\b(i (really |urgently |just )?need( you to (send|wire|transfer|zelle|venmo|lend|loan)( me)?)?( (some|the|a (bit|little) of))? (money|cash|funds)\b|i (really |urgently |just )?need ([$£€]\s?\d[\d,]{2,}|[$£€]?\s?\d+\s?k\b|\d{3,} (dollars|pounds|euros|bucks))|(can|could|will|would) (you|u) (please |pls )?(send|wire|transfer|lend|loan)( me| us)? (some )?(money|cash|funds)|(send|wire) (me |us )?(some |my )?money (today|now|asap|right away|urgently|immediately))/gi,
      unless: [[/\b(?:never|not|don'?t|don’t|won'?t) (?:ever )?$/i, /\b(send|wire|transfer|zelle|venmo|lend|loan)( (me|us|him|her|them))?( (over|the|some))? (([$£€]\s?(\d{1,3}(,\d{3})+|\d{3,}|\d+\s?k\b))|\d+\s?k\b|(\d{1,3}(,\d{3})+|\d{3,}) (dollars|pounds|euros|bucks))/gi]] },
    { id: 'newbank', label: 'Money going somewhere new', learn: 'attack-bec',
      note: 'A “safe account” or new bank details sent in a message are a well-known trick. Check by phone, using a number you already have.',
      re: /\b((move|transfer|send) (your |the )?(money|funds|savings|balance) (in)?to (a |the |this )?(new |safe|secure|protected|holding|temporary)\w*( bank)? ?account|(our|my) (bank|account|payment|wiring) (details|information|info|number) (have|has) (now )?(changed|been (changed|updated))|(use|pay into|send (it|payment) to) (our|my|the|this) new (bank )?account)\b/gi },
    { id: 'sendback', label: 'Asks you to send money back', learn: 'attack-bec',
      note: 'If someone you don’t know says they paid you by accident, don’t send it back yourself. Contact your bank or the payment app, using the app or the number on your card.',
      re: /\b((i|we) (accidentally|mistakenly) (sent|paid|transferred)( you)?|(sent|zelled|venmoed|paid|transferred) (it|you|the money)\b[^.!?\n]{0,45}\bby (mistake|accident)|(sent|transferred) (some )?money( to you)? by (mistake|accident)|(sent|zelled|venmoed) you [$£€]\s?\d[\d,.]*[^.!?\n]{0,30}\b(by (mistake|accident)|accidentally)|(send|refund|wire|zelle|return) ((me|us) (back )?|back )(the )?(difference|extra|overpayment|rest of the money)|(check|cheque|payment) for more than (the|my|our) (price|amount|asking))\b/gi },
    { id: 'deposit', label: 'Pay before you see it', learn: 'attack-too-good',
      note: 'Money up front for something you haven’t seen (a rental, a pet, tickets, a car) is worth stopping on. See it, or pay in a way that protects you.',
      re: /\b((deposit|payment|down ?payment|holding fee) (to (hold|reserve|secure)|(is )?(required|needed) (before|prior to))[^.]{0,30}\b(view|viewing|see|seeing|visit|it|the (apartment|house|room|unit|puppy|car|tickets?))|(send|pay) (a |the )?(deposit|holding fee) (before|to (hold|reserve|secure))|(before|without) (a |the )?(viewing|seeing it)[^.]{0,30}(deposit|pay|send))\b/gi },
    { id: 'handoff', label: 'Handing cash, gold or a card to someone', learn: 'attack-fake-support',
      note: 'Someone coming to collect cash, gold or your bank card is a known trick. Your bank or the police would not normally ask for this. Hand nothing over, and call your bank at the number on your card.',
      re: /\b((withdraw|take out)\b[^\n]{0,30}\b(cash|money|savings)\b[^\n]{0,80}\b((hand|give)\b[^.\n]{0,40}\bto\s+(our|a|an|the|my)\s+(courier|agent|officer)|courier will|(courier|agent|officer)\b[^.\n]{0,20}\b(will |is going to |to )(come|collect|pick))\b|(withdraw|take out)\b[^\n]{0,30}\b(cash|money|savings)\b[^\n]{0,80}\b(courier|agent|officer)\b[^.\n]{0,20}\b(will |is going to |to )(come|collect|pick)|gold (bars?|coins?|bullion)\b[^.\n]{0,80}\b(courier|agent|officer)\b\s+(will |is going to |to |can )?(come|collect|pick)|(hand|give) (over )?(your |the )?(cash|money|gold|bank ?card|debit card|credit card)( over)? to ((our|a) (courier|agent|officer)\b|(the|my) (courier|agent|officer)\b[^.\n]{0,20}\b(today|tonight|who will (come|collect|pick)))|(hand|give) your (bank ?card|debit card|credit card|card) to the (courier|officer)\b|(courier|agent|officer)\b[^.\n]{0,30}\b(collect|pick ?up) your (bank ?card|debit card|credit card|card|gold|cash)|(courier|agent|officer)\s+(will|is going to)\s+(come|pick ?up|collect)(?!\s+(?:the\s+|your\s+)?(?:cash|money|payment)\s+on\s+delivery)[^.]{0,40}\b(cash|money|gold|bank card|your card))\b/gi },
    { id: 'wallet', label: 'Adding a card to a phone wallet', learn: 'attack-smishing',
      note: 'A message asking you to add a card to a phone wallet can be a way to move your money, or to use someone else’s card in your name. Open your bank’s own app instead.',
      re: /\b(add (this|our) (new |secure |temporary |virtual )?(debit |credit )?card (to|in(to)?) (your )?(apple|google|samsung) ?(wallet|pay)|add (your|the|my) card to (your )?(apple|google|samsung) ?(wallet|pay) to (verify|confirm|secure|protect|restore|unlock) (your|the) (account|identity|money|funds)|to (verify|confirm|secure|restore|unlock) (your|the) (account|identity)\b[^.\n]{0,20}\badd (your|the|a) card to (your )?(apple|google|samsung) ?(wallet|pay))\b/gi },
    { id: 'favor', label: 'A quiet favor', learn: 'attack-bec',
      note: '“Are you free? I need a favor, keep it between us” is how someone posing as a boss or friend often starts. Check with them in person or on a known number.',
      re: /\b((are you|r u) (available|free|at your desk)\?[^\n]{0,80}\b(favor|favour|task|gift ?cards?|discreet|confidential)|i need (a |you to do (me )?a )?(quick )?(favor|favour)[^\n]{0,80}\b(gift ?cards?|discreet|confidential|can'?t (talk|take calls)|in a meeting)|(i'?m|i am) in a meeting[^\n]{0,60}\b(gift ?cards?|favor|favour|text me))\b/gi },
    { id: 'fee', label: 'Pay first to get something', learn: 'attack-too-good',
      note: 'A fee you must pay before you receive a prize, refund, job, loan or grant is worth stopping on. Check with the organization yourself.',
      re: /\b((pay|send|cover)( (a|the))?( small| \$\d[\d,.]*)?( \w+)? (processing|handling|release|application|activation|unlock|upgrade|clearance|verification) (fee|payment|deposit)|(pay|send)[^.?!\n]{0,25}\bfee\b[^.?!\n]{0,20}\bto (receive|claim|get|release|unlock|start)|(deposit|pay|send) \$\s?\d[\d,]*[^.?!\n]{0,20}\bto (unlock|continue|withdraw)|(cover|pay) (the )?release fee|(application|processing) (fee )?(and|then) your grant|our fee is \$\s?\d)\b/gi },
    { id: 'opener', label: 'A hello out of nowhere', learn: 'web-romance',
      note: 'If you don’t know this number, you don’t have to reply. A friendly “long time no talk” can be how a scam starts. If it might be someone you know, ask a mutual friend or use a number you saved.',
      re: /\b(long time no (speak|talk|chat|hear)|(do|don'?t) (you|u) remember me|guess who this is|is this (still )?your number|we met (at|last)[^.?!\n]{0,30}remember)\b/gi },
    { id: 'disguise', label: 'Words spelled in a disguised way', learn: 'attack-smishing',
      note: 'Swapping letters for numbers or spacing a word out can be a way to slip past filters. Ordinary typos are not a sign by themselves.',
      re: /\b(amaz0n|am4zon|paypa1|p4ypal|payp4l|netf1ix|app1e|g00gle|micros0ft|faceb00k|we11s ?farg0|acc0unt|ver1fy|verif1cation|passw0rd|1ogin|l0gin|cl1ck|v e r i f y|a c c o u n t|u r g e n t)\b/gi },
    { id: 'hurry', label: 'Hurry up', learn: 'attack-phishing',
      note: 'Real organizations rarely need an answer this minute. Rushing is a way to stop you from thinking it over.',
      re: /\b(act (now|fast|immediately)|(respond|pay) (now|immediately|today)|immediate (action|attention)|within (the next )?\d+ (hours?|minutes?)|final (notice|warning)|last (warning|chance)|today only|expires? (today|tonight|soon))\b/gi,
      unless: [
        [/\b(?:your|ur|my|a|the) $/i, /\breply (now|immediately|today)\b/gi],
        [/\b(?:can i|can u|can you|shall|u can|you can|i can|will i|should i|may i|will|shall i) $/i, /\bcall (now|immediately)\b/gi],
        [/\b(?:do it|do that|i'll|i’ll|i will|ill|there|back|you|me|us) $/i, /\bright away\b/gi]
      ] },
    { id: 'secret', label: 'Keep it secret', learn: 'attack-spear',
      note: 'Being asked to keep quiet stops the people who could help you check.',
      re: /\b(don'?t tell (anyone|anybody|your (family|bank|wife|husband|kids))|do not (tell|share this with) (anyone|anybody)|keep (this|it) (a )?(secret|between us|confidential)|don'?t (call|talk to|contact) (your )?(bank|family))\b/gi },
    { id: 'pay', label: 'Unusual ways to pay', learn: 'web-giftcard',
      note: 'Few real bills or fees are paid this way, and payments made this way are hard to get back.',
      re: /\b(gift ?cards?|itunes cards?|google play cards?|steam cards?|prepaid cards?|wire (transfer|money|the money)(?!\s*(received|completed|posted|from your))|western union|moneygram|bitcoin|crypto(currency)?)\b/gi },
    { id: 'alarm', label: 'A scary alarm', learn: 'attack-phishing',
      note: 'Alarms are used to make you click before you check.',
      re: /\b((account|card)\b[^.]{0,25}\b(temporarily )?locked|(placed|put) a hold on your (account|card)|validation required|billing (problem|information|issue)s?\b[^.]{0,40}(account|netflix|amazon|membership)|(has been|been) placed on hold due to|(did not|didn'?t|failed to) process as scheduled|someone (signed|sign) in to your account|(unusual|irregular|suspicious|unauthori[sz]ed) activit(y|ies)\b[^.]{0,40}\b(account|card|log.?in|sign.?in|detected)|(account|card)\b[^.]{0,30}\b(unusual|irregular|suspicious|unauthori[sz]ed) activit|fraud alerts?\b|new log.?in detected|(access|account|card)\b[^.]{0,30}\b(is|has been|was) (disabled|restricted|locked)|restore (your )?access|(could|can) ?not (successfully )?process your payment|your (account|card|access|apple id|icloud|bank account|mac|computer|device|phone) (has been|is|was|will be) (locked|suspended|limited|disabled|closed|compromised|hacked|infected|blocked)|unusual (sign.?in|login)|suspicious (activity|login|sign.?in)|security alert|virus (was )?(found|detected)|your (computer|device|pc|mac|phone) (has|may have) (a |been )?(virus|infected|hacked|compromised)|call (microsoft|apple|windows) (support|security)|do not (turn off|shut down|restart) your (computer|device)|(mailbox|inbox|email storage)[^.]{0,30}(is )?(full|exceeded)[\s\S]{0,60}(click|verify|avoid losing|log ?in)|(unless|or|otherwise)[^.]{0,40}\byour (account|access) (will be|may be|could be|is going to be) (restricted|limited|suspended|closed|disabled|locked|deleted|frozen))\b/gi },
    { id: 'takeover', label: 'Take over the conversation', learn: 'attack-fake-support',
      note: 'A phone number or contact inside a message may not belong to who it claims. Use a number you already have.',
      re: /\b(call (us |this number |our (support|team|helpline) )?(now |immediately |today |at |on )?[:+(]?\d[\d\s().-]{6,}|stay on the line|(do not|don'?t) hang up)/gi },
    { id: 'remote', label: 'Let us onto your computer', learn: 'remote-access-sessions',
      note: 'Giving someone remote access lets them control your computer.',
      re: /\b(anydesk|teamviewer|quick ?assist|screen ?connect|connectwise|remote (support|access|desktop|session)|share (your )?screen|let (us|me) (access|connect to|control) your (computer|mac|pc|device)|install (this|the) (app|software|program|tool)[^.]{0,40}(help|fix|support))/gi },
    { id: 'paste', label: 'Asks you to paste and run something', learn: 'web-paste',
      note: 'Pasting into Run, Terminal or a box like them runs a command on your computer, and it may not be the text you were shown. If a page or message told you to do this, close it. A real “are you human” check works inside the page and doesn’t need this.',
      re: /\b(press (win(dows)?|cmd|command)\s?\+\s?(r|space)[^.!?\n]{0,80}(paste|enter|return|run|terminal)|open (terminal|powershell|command prompt)[^.!?\n]{0,80}(paste|run|enter|return)|verify you( are|'re|’re) human[^.!?\n]{0,80}(press|paste|terminal|win\s?\+\s?r|command|powershell)|(curl|wget)\s+[^\n|]{3,160}\|\s*(ba|z)?sh\b)/gi },
    { id: 'code', label: 'Asks for a code or password', learn: 'safety-passwords',
      note: 'A code sent to you is meant for you only. Be careful about reading it back to anyone who contacted you first.',
      re: /\b((verification|security|one.?time|login) code[^.]{0,60}(read|tell|give|share|send|forward|reply)|(confirm|verify|provide|submit|enter) your (account) (number|details|information|info)|(confirm|verify|provide|submit|send|enter) your (medicare|social security|ssn|bank|banking|card|debit card|credit card) (number|details|information|info)\b(?!\s+(ending|that ends)))\b/gi,
      unless: [[/\b(?:never|not|dont|don't|don’t|do not)\b[^.]{0,30}$/i, /\b(read|tell|give|share|send|forward|reply with) (me |us )?(back )?(the |your )?(\d.?digit )?(verification |security |one.?time |login )?(code|pin|passcode|password)\b/gi]] },
    { id: 'details', label: 'Asks for private details', learn: 'attack-phishing',
      note: 'Card numbers, bank logins, ID and dates of birth are what someone needs to use your money or your name. If you think it could be genuine, go to the company or person yourself, using a website or number you already have.',
      re: /\b(?:bank log-?in (?:and|or) password)\b/gi },
    { id: 'person', label: 'Someone you know in trouble', learn: 'attack-spear',
      note: 'Check with the person using a number you already have, not the one in the message.',
      re: /\b(lost my phone|dropped my phone|(my phone (broke|is broken|died|stopped working)|broke my phone)[^.?!\n]{0,40}\b(new number|this number|text me|message me)|this is my new number|my new number|(grandma|grandpa|gran|grandson|granddaughter|mom|mum|dad|your (relative|son|daughter|brother|sister|nephew|niece|cousin|friend))\b[^.]{0,80}\b(jail|arrested|accident|hospital|bail|stranded)|((i'm|i’m|i am|im|we're|we’re|he's|she's|they're) in (a bit of )?trouble|need money (now|fast|today)|need help (now|fast))\b)/gi },
    { id: 'delivery', label: 'Delivery or payment trouble', learn: 'attack-phishing',
      note: 'Go to the company’s own app or website by typing it yourself, not through this message.',
      re: /\b(set delivery preferences|(delivery )?address (need|needs|needed) to be (corrected|updated)|address[^.]{0,30}(not detailed|incorrect|incomplete)[^.]{0,40}(updated|corrected|fix)|(package|parcel)\b[^.]{0,100}\b(cannot be delivered|can'?t be delivered|incomplete address|incorrect (house|address)|wrong forwarding address|temporarily suspended|outstanding (tax|balance|fee)|pending (the )?(tax|fee|payment))|(confirm|fill in|update) (the |your )?(correct )?address[^.]{0,40}(deliver|package|parcel)|(package|parcel|delivery|shipment)\b[^.]{0,80}\b(could not|couldn'?t|unable to|failed|on hold|undeliverable|held)|(re-?delivery|customs|shipping) fee|update your (delivery )?address|small (re-?delivery |shipping )?fee)\b/gi },
    { id: 'prize', label: 'Too good to be true', learn: 'attack-too-good',
      note: 'Prizes you did not enter for and sure-thing offers are a common hook.',
      re: /\b(give ?away ever|give ?away[^.]{0,40}\b(claim|enter|win|click|tap|link)|free (bottle|sample|gift)|\bfreebies\b|(finish|complete) (the |a |this )?survey[^.]{0,50}(reward|earn|gift|prize)|earn up to \$|you('ve| have)? (won\b(?![’']t)|been selected)|claim your (prize|reward|gift)|congratulations[^.]{0,30}(winner|won|selected))/gi },
    { id: 'authority', label: 'Claims to be an authority', learn: 'attack-bec',
      note: 'Anyone can claim a title. Check by calling the number you already have for that organization.',
      re: /\b(this is (the |your )?(fraud|security) (department|team)|(irs|tax (office|agency)|social security|police|sheriff|fbi|customs|medicare)\b[^.]{0,60}\b(warrant|arrest|owe|unpaid|suspended|case number)|(missed|skipped) jury duty[^.]{0,80}(warrant|fine|pay|arrest|court|sheriff)|warrant (has been |was |is )?(issued|out)|to avoid (being )?arrest(ed)?|(social security|ssn)( number)?\b[^.]{0,40}\b(linked|connected|tied|used) (to|in)\b[^.]{0,30}\b(illegal|crime|criminal|fraud|suspicious)|(bank'?s?|bank) (fraud|security) (team|department)|(ceo|boss|manager)\b[^.]{0,40}\b(gift cards?|urgent task|are you available))\b/gi },
    { id: 'renewal', label: 'A charge you don’t recognize', learn: 'attack-vishing',
      note: 'Messages about a charge you don’t recognize sometimes ask you to call a number to cancel it. Check your own account or card statement instead of calling the number in the message.',
      re: /\b((charged|billed|debited|auto-?renew(al|ed)?)\s+(of\s+)?\$?\d+[^.]{0,80}(call|phone|contact us)|call\b[^.]{0,40}to (cancel|dispute|refund)|to (cancel|dispute) (this |the )?(charge|payment|order|subscription|invoice|transaction)[^.]{0,40}call|(did not|didn'?t) authori[sz]e this (charge|payment|transaction|order|purchase)[^.]{0,60}(call|phone|contact))\b/gi },
    { id: 'job', label: 'A job that sounds easy', learn: 'web-job-scams',
      note: 'Easy money for little work, no experience needed, or moving the chat to a messaging app can be signs of a job-offer scam. Real jobs sometimes pay well too, so check the company yourself.',
      re: /\b((work(ing)? from home|online interview|extra income)[^.]{0,80}(\$\s?\d+|hourly|per hr|per hour)|\$\s?\d+ (hourly|per hour|an hour)[^.]{0,30}(home|job|work)|(earn|make) \$?\d[\d,]*\+?\s*(a|per|\/) ?(day|hour|week)|no experience (needed|required|necessary)|(simple|easy) (online )?tasks?|(contact|message|text|reach) (me|us|our (hr|recruiter|manager)) (on|via) (whatsapp|telegram|signal))/gi },
    { id: 'invest', label: 'Investment promises', learn: 'web-investment',
      note: 'Promises that you can’t lose, or a private group that says it will grow your money, are often seen in investment scams. Real investments can lose money.',
      re: /\b((guaranteed|risk.?free|sure.?thing|can'?t lose)\s+(returns?|profits?|investments?|income)|(double|triple) your (money|investment|crypto|savings)|(insider|secret) (tip|trading|strategy)|(trading|investment) (platform|group|signals?)[^.]{0,60}(join|invite|profit|returns)|withdrawal fee)/gi },
    { id: 'romance', label: 'A friendly stranger', learn: 'web-romance',
      note: 'A “wrong number” that turns into friendly chat, or someone far away who needs money for a trip, can be how scam conversations start. It is fine not to reply.',
      re: /\b((fl[i!]ng|fool around|hook ?up|meet ?up)\b[^.]{0,60}(request|solicitation|see now|respond|tap|link)|you got a (local |new )?(text|message|request)[^.]{0,30}from[^.]{0,40}(tap|respond|access|inbox)|i('m| am) (currently )?(deployed|overseas|stationed|on an oil rig)|(send|wire) (me )?(money|funds)[^.]{0,40}(ticket|visit|customs|flight))/gi,
      unless: [[/\b(?:you|u|ur|your) (?:have|got|dialed|dialled|called) (?:the )?$/i, /\bwrong number/gi]] },
    { id: 'premium', label: 'Replying could cost you money', learn: 'attack-smishing',
      note: 'Texting a short number or calling a long “claim” number can run up charges and sign you up for things. Look up the real company before you reply, and ignore it if you can’t find one.',
      re: /\b((text|txt|reply|send)\s+(the word\s+)?[A-Z0-9]{2,12}\s+to\s+\d{4,6}|\d{2,3}p\s?(\/|per\s)\s?(msg|min|text)|£\s?\d+(\.\d+)?\s?(\/|per\s)\s?(msg|min|text|week)|premium[- ]rate|std\s?(txt|msg|text)\s?rate|msg\s?(&|and)\s?data rates may apply[^.]{0,60}\b(win|claim|prize)\b|(call|ring|dial)\s+(on\s+)?0[89]\d{8,10}\b|(claim|collect)\s+(your|ur)\s+[^.]{0,40}\b(call|text|txt|reply)\b)/gi },
    { id: 'toll', label: 'An unpaid toll or fine', learn: 'attack-smishing',
      note: 'Texts about unpaid tolls, tickets or fines sometimes lead to payment pages that are not the real one. Check on the official site by typing the address yourself.',
      re: /\b((unpaid|outstanding|overdue) (toll|tolls|fine|fines|ticket|parking|violation)s?|(toll|parking|ez.?pass)[^.]{0,30}(balance|fee|violation)[^.]{0,60}(pay|link|late fee)|late fees? (will|may) (apply|be added))/gi },
    { id: 'refund', label: 'A refund you didn’t ask for', learn: 'attack-phishing',
      note: 'Real refunds usually go back to how you paid. Be careful if you are asked to send money, or to click a link, first. Check on the company’s own site or app.',
      re: /\b(tax refund[^.]{0,80}\b(incomplete|confirm|personal information|cannot process)|you('re| are) (owed|due|eligible for|entitled to) (a )?refund|refund (is|has been) (waiting|pending|ready|approved)[^.]{0,40}(claim|click|link|verify)|(tax )?refund (is )?available[^.]{0,80}(bank|details|submit|claim|click)|you (are|’re|'re) owed (a |an )?\$[\d,.]+[^.]{0,50}(refund|tax|claim|submit|bank details|click|link)|overpa(id|yment)[^.]{0,60}(send|return|refund|difference)|send (back )?the (difference|extra|balance))/gi },
    { id: 'threat', label: 'A threat to share something', learn: 'web-sextortion',
      note: 'Threats like this are often sent to many people at once. You don’t have to answer or pay. If it worries you, talk to someone you trust.',
      re: /\b((i|we) (have|recorded|filmed|captured) (a )?(video|videos|photos?|footage|recording)[^.]{0,60}\b(you|your)\b|(pay|send)[^.]{0,40}(or|otherwise|else) (i|we)('ll| will) (send|share|post|release|expose|leak)|(hacked|accessed|got into) your (webcam|camera|device|computer|phone)|i know your password)/gi },
    { id: 'signin', label: 'Asks you to approve a sign-in', learn: 'web-push-spam',
      note: 'If you did not just try to sign in, do not approve it. Approval prompts that keep arriving are a known way to wear people down.',
      re: /\b((approve|accept|confirm) (the |this |your )?(sign.?in|login|log.?in)[^.]{0,40}(phone|device|app)|tap (yes|approve|accept)[^.]{0,30}(phone|app)|was this you\??)/gi },
    { id: 'cutoff', label: 'A threat to cut something off', learn: 'attack-phishing',
      note: 'Threats to shut off power, benefits or service are used to rush you into paying. Contact the company using a number you already have.',
      re: /\b((power|electricity|gas|water|internet|service)\b[^.]{0,20}(will be|is going to be|is about to be) (shut off|disconnected|cut off|terminated|suspended)(?=[^.]*\b(pay|payment|today|immediately|now|unless|overdue|past due|balance|bill|avoid|within|hours?|minutes?)\b)|(disconnection|shut.?off) notice|(benefits?|social security|medicare|unemployment)[^.]{0,40}(suspended|cancel+ed|terminated|on hold)|(government|federal) (grant|stimulus|relief))/gi },
    { id: 'qr', label: 'Scan this code', learn: 'web-qr',
      note: 'A QR code hides the address it opens. Be careful with codes that ask you to verify, pay or sign in.',
      re: /\b(scan (this|the) (qr )?code[^.]{0,40}(verify|confirm|pay|payment|log.?in|sign.?in|account|refund|claim))/gi },
    { id: 'activate', label: 'Asks you to reply to activate a link', learn: 'attack-smishing',
      note: 'Phones disable links from unknown senders until you reply. Asking you to reply “Y” or “1” and reopen the message is a common way to turn a link clickable.',
      re: /\b(reply\s+["“']?(?:y|yes|1)["”']?\s*(?:,|then|and|to)[^.!?\n]{0,80}\b(reopen|activate|enable|click|open)\b[^.!?\n]{0,30}\b(link|url|message|text)|exit (the )?(text )?message[^.!?\n]{0,40}reopen[^.!?\n]{0,40}(link|activate))\b/gi },
    { id: 'attachment', label: 'An attachment you didn’t expect', learn: 'attack-malware',
      note: 'Don’t open attachments you were not expecting, even if they look like a bill or a document.',
      re: /\b((open|see|view|download) (the )?attach(ed|ment)s?|\w+\.(zip|exe|dmg|pkg|scr|js|iso|jar))\b/gi }
  ];

  // Which well-known trick this most resembles, so people can learn how it works. A best guess from the signs found, never a verdict.
  const TRICKS = [
    { when: h => h('handoff'), name: 'the cash or gold pickup trick', source: 'Your bank, using the number on your card, and someone you trust.', how: 'Someone posing as your bank, the police or a company says your money is at risk and sends a person to collect it. Once it is handed over it is very hard to get back.' },
    { when: (h, link, device) => device, name: 'the sign-in code trick', source: 'The company’s own app or website, opened yourself.', how: 'You are sent a code and a sign-in page. Typing their code there signs their device in to your account.' },
    { when: h => h('threat'), name: 'a threat to scare you into paying', source: 'Don’t reply to it. Ask someone you trust, or your official fraud-reporting site.', how: 'Someone claims to have something on you and wants money to keep quiet. The same words are often sent to many people.' },
    { when: h => h('person') && (h('money') || h('pay') || h('secret')), name: 'the family emergency trick', source: 'Call that person, or someone close to them, on a number you already saved.', how: 'Someone says they are family or a friend in trouble, needs money fast, and may ask you not to tell anyone. Voices and names can be copied. Hang up and call them on the number you already have, or ask for your code word.' },
    { when: h => h('sendback'), name: 'the “send it back” trick', source: 'Your bank or the payment app, opened yourself.', how: 'Money or a check arrives “by mistake” and they ask you to return some. The first payment can be reversed, and the money you sent is gone. Don’t send it back or reply. Contact your bank or the payment app and let them handle it.' },
    { when: h => h('favor'), name: 'the “boss or friend needs a favor” trick', source: 'Ask them in person, or on a number you already have.', how: 'A short, friendly “are you free?” from a new number or address turns into buying gift cards or sending money quietly. Ask them another way first.' },
    { when: h => h('deposit'), name: 'the deposit for something that isn’t there', source: 'The property owner, seller or ticket office, found on your own.', how: 'A listing with a good price asks for money to “hold” it before you can see it. Look up the address or seller, and see it first.' },
    { when: h => h('newbank'), name: 'the “move your money” trick', source: 'Your bank, using the number on your card.', how: 'Someone posing as your bank, a company or a boss asks you to send money to a new or “safe” account. Real banks don’t ask you to move money to keep it safe. Call the number on your card.' },
    { when: h => h('code'), name: 'someone trying to get into your account', source: 'The company’s own app, or its address typed by you.', how: 'They try to sign in as you, then ask for the code that lands on your phone. Keep the code to yourself and sign in only from the app or a site you typed.' },
    { when: h => h('remote'), name: 'the “let us fix your computer” trick', source: 'The company that makes your device, through its official site.', how: 'A warning or caller offers to fix a problem by getting onto your computer, then reaches your files or bank. Close it and contact the company yourself.' },
    { when: h => h('paste'), name: 'the “paste this to continue” trick', source: 'The site or app itself, with its address typed by you.', how: 'A page shows a check, an error or an update, and gives you steps that end with pasting something and pressing Enter. The pasting is what runs their command.' },
    { when: h => h('toll'), name: 'the unpaid toll or fine trick', source: 'The toll or court website, typed by you.', how: 'A small bill with a deadline leads to a page that collects your card details. Check on the official site you typed yourself.' },
    { when: h => h('delivery'), name: 'the missed package trick', source: 'The store’s or carrier’s own app.', how: 'A “delivery problem” asks for a small fee or your address on a look-alike page. Track the package in the store or carrier’s own app.' },
    { when: h => h('pay') && (h('hurry') || h('secret') || h('money') || h('authority')), name: 'the gift card or hard-to-reverse payment trick', source: 'The person or company asking, on a number you already have.', how: 'Someone posing as a boss, agency or company wants gift cards, a wire or crypto, quickly. Check with them another way before buying anything.' },
    { when: h => h('prize'), name: 'the prize you didn’t enter for', source: 'The company’s official website, found on your own.', how: 'The “prize” needs a fee, a form or your card first. A real win doesn’t ask you to pay to collect it.' },
    { when: h => h('job'), name: 'the easy job offer', source: 'The company’s own careers page.', how: 'Good pay for little work, then a fee, a check to deposit, or tasks that ask for your money. Look the company up yourself.' },
    { when: h => h('invest'), name: 'the sure-thing investment', source: 'Your bank or a licensed adviser you chose yourself.', how: 'A tip or group promises gains, shows early “profits”, then makes it hard to take money out. Real investments can lose money.' },
    { when: h => h('romance'), name: 'the friendly stranger', source: 'Someone you trust, before any money comes up.', how: 'A wrong number or new online friend builds trust for days or weeks before money or investing comes up.' },
    { when: h => h('renewal') || (h('refund') && h('takeover')), name: 'the surprise charge trick', source: 'Your card or bank statement, then the number on your card.', how: 'A charge you don’t recognize, with a number to call to “cancel” it. The call is where they ask for access or card details. Check your own statement.' },
    { when: (h, link) => link && (h('alarm') || h('cutoff') || h('signin') || h('refund')), name: 'the look-alike sign-in page', source: 'The real app, or the address typed by you.', how: 'An alarming message sends you to a page that looks real and collects what you type. Go to the site or app yourself.' },
    { when: h => h('fee'), name: 'the pay-first trick', source: 'The organization named, found on your own.', how: 'A prize, refund, grant, loan or job appears, but first there is a fee. Each payment tends to lead to another.' },
    { when: h => h('opener'), name: 'the friendly hello from a stranger', source: 'A number you already saved, or a friend you both know.', how: 'A warm hello from a number you don’t know, sometimes using your name, hopes you will answer and chat. Money or investing comes up later.' },
    { when: h => h('money'), name: 'a sudden request for money', source: 'Call them on a number you already have.', how: 'It may be real, but a copied or taken-over account can ask the same way. Call the person on a number you already have before sending anything.' },
  ];
  function guess(result) {
    const has = id => result.matches.some(m => m.id === id);
    const t = TRICKS.find(x => x.when(has, result.links.length > 0, result.links.some(l => l.devicePage)));
    return t ? { name: t.name, how: t.how, source: t.source, learn: (result.matches[0] || {}).learn } : null;
  }

  // More wordings for the categories above, kept apart so each stays readable.
  const EXTRA = {
    hurry: /\b((offer|deal|price|discount)[^.?!\n]{0,15}(expires?|ends?) in (the next )?\d+ (minutes?|hours?)|(only )?hold (this|your)[^.?!\n]{0,30}\bfor (the next )?(\d+|an?|one) (minutes?|hours?)|confirm now or|before the hackers|(within|in the next) \d+ minutes|you have \d+ hours)\b/gi,
    cutoff: /\b((will be|is being) (cut|shut ?off|disconnected|cancell?ed|suspended)[^.?!\n]{0,40}\bunless\b|(pay|settle)[^.?!\n]{0,45}\bor (we|you|your|it)( will|'ll)? (file|be (cut|cancell?ed|arrested|charged|suspended))|(pay|paid)[^.?!\n]{0,30}\bto (keep|avoid) (your )?(heat|power|service|jail|arrest))\b/gi,
    authority: /\b(this is (agent|officer|sergeant|detective|deputy|inspector) [A-Z]\w+|this is (social security|medicare|the (irs|police|sheriff|gas company|electric company|federal trade commission))|badge (number |#)?\d{3,}|(there is |we have )?(a )?(bench )?warrant (in your name|for your arrest)|you (missed|skipped) jury duty|officers will (be|come)|(your (social security )?number (was|is|has been) (suspended|tied to)))\b/gi,
    secret: /\b((do not|don'?t) (tell|mention)( this| anything)?( to)? (anyone( else)?|your (family|friends))\b|handled (quietly|discreetly)|fix it quietly|if (the|your) bank asks[^.?!\n]{0,20}\bsay|stay on the (phone|line) with me)/gi,
    renewal: /\b((renews?|renewing|renewed)[^.?!\n]{0,30}\$\s?\d{2,}|\$\s?\d{2,}[^.\n]{0,30}\bcharged to your card|(call|phone)[^.?!\n]{0,30}\bif you did not (order|make|authori[sz]e)|reply (no|yes) if you did not|press 1 (now )?to)\b/gi,
    newbank: /\b((we|i) (have )?(changed|switched) banks|change my direct deposit|(cannot|can'?t) accept payment to (our|the) (usual|old) account|disregard the (wir(e|ing) )?instructions|(send|pay|move)[^.?!\n]{0,30}\b(the )?(account|details) i give you|give it to (our|the|my) (agent|courier)|(driver|someone) (will|is going to) (come|pick ?up|collect)(?!\s+(?:the\s+|your\s+)?(?:cash|money|payment)\s+on\s+delivery)[^.]{0,40}\b(cash|money|gold|bank card|your card)|move (the |your )?(money|savings|everything)[^.?!\n]{0,30}\b(before|account))\b/gi,
    sendback: /\b(send (me |us )?back \$\s?\d|(send|wire) the (extra|rest|difference)( back)?|wire the extra back|sent you \$\s?[\d,]+ instead of|over-?(paid|refunded) (you|your)|deposit (it|this check|the check) and (wire|send|buy|order))\b/gi,
    pay: /\b((payment app|zelle|cash) only|pay (by|with|through) (a )?payment app|post the bond|send (the courier|him|her) (his|her|the) fee|buy the cards)\b/gi,
    remote: /\b(install (this|the) [^.?!\n]{0,20}app so (i|we) can|type the [^.?!\n]{0,25}code i give you|stay connected so (we|i) can|open the support app)\b/gi,
    code: /\b(read (it|me|us) back|read (me|us) your [^.?!\n]{0,20}(number|code)|tell me the [^.?!\n]{0,15}(numbers|digits|code)|(confirm|send|enter|give)( me| us)? your (full password|recovery phrase|seed phrase|(12|24)[ -]?word(s| phrase)?|fsa id|account pin|checking account number|email password)|(recovery|seed) phrase|just your (12|24) words|(connect|validate|synchroni[sz]e|verify) your (crypto )?wallet)\b/gi,
    signin: /\b(tap approve|approving this request|approve (it|the request|the prompt)|(sign|log) ?in (with your (work |email )?account )?to (open|view|download|keep|review|sign)|enter your (email )?password to (view|open|review|sign)|review and (e-?)?sign[^.?!\n]{0,40}(password|log.?in|sign.?in))\b/gi,
    alarm: /\b(your (system|computer|device) is (infected|compromised)|being uploaded|is being ported out|sim change was requested|unusual (card use|sign.?in) (was )?detected|(click|tap) ["“]?allow["”]? to (prove|verify|continue|watch|unblock))\b/gi,
    threat: /\b(pay,? or (the|your) (photos?|videos?)|i will start sending|the photos go to|i know what you (sent|did)[^.?!\n]{0,40}(contacts|family))\b/gi,
    job: /\b(equipment (check|payment)|beginner tasks|rate (these|our) [^.?!\n]{0,20}(listings|products) and earn)\b/gi,
    invest: /\b(made \d+ percent|same trade|trading program|join (her|his|my) fund|claim (your|the) (crypto |token )?airdrop)\b/gi,
  };

  // Core multilingual scam phrase patterns (Spanish, French, German). High-precision multi-word phrases only to avoid false alarms.
  const MULTILINGUAL = {
    handoff: /(?:(?:retire|saque)[^\n]{0,20}(?:efectivo|dinero)[^\n]{0,80}(?:entr[eé]gu(?:elo|e (?:el )?(?:efectivo|dinero))|d[eé]selo)[^\n]{0,60}(?:mensajero|agente)|retirez[^\n]{0,20}(?:espèces|argent|liquide)[^\n]{0,80}(?:remettez|donnez)(?:-les|-le| les (?:espèces|billets)| l['’]argent)[^\n]{0,60}(?:coursier|agent)|(?:heben sie|hebe)[^\n]{0,30}(?:bargeld|geld)[^\n]{0,20}\bab\b[^\n]{0,80}(?:übergeben|übergib|geben sie|gib)[^\n]{0,60}(?:kurier|beamten)|mensajero[^.\n]{0,40}recoger[^.\n]{0,20}(?:su|tu) tarjeta|coursier[^.\n]{0,40}(?:récupérer|chercher) votre carte|kurier holt (?:ihre|deine) (?:bank|ec-?)?karte)/gi,
    alarm: /(?:su cuenta ha sido (?:suspendida|bloqueada|restringida)|actividad sospechosa en su cuenta|acceso (?:bloqueado|suspendido)|votre compte a (?:été|ete) (?:suspendu|bloqué|bloque|restreint)|activit(?:é|e) suspecte sur votre compte|ihr konto wurde (?:gesperrt|eingeschränkt|eingeschraenkt)|ungew(?:ö|o)hnliche aktivit(?:ä|a)t auf ihrem konto|konto vor(?:ü|u)bergehend gesperrt)/gi,
    hurry: /(?:act(?:ú|u)e (?:ahora|de inmediato)|(?:ú|u)ltimo aviso|en las pr(?:ó|o)ximas \d+ horas|vence hoy|agissez (?:maintenant|imm(?:é|e)diatement)|dernier avertissement|dans les \d+ heures|expire aujourd['’]hui|handeln sie (?:sofort|jetzt)|letzte (?:warnung|mahnung)|innerhalb von \d+ stunden)/gi,
    secret: /(?:no (?:se )?lo digas a nadie|no le digas a nadie|mant(?:é|e)n esto en secreto|ne le dis (?:à|a) personne|n['’]en parle (?:à|a) personne|garde (?:ça|ca|ceci) secret|sag es niemandem|erz(?:ä|a)hl es niemandem|halte es geheim)/gi,
    pay: /(?:tarjetas? de regalo|tarjeta prepago|transferencia bancaria urgente|criptomonedas?|cartes? cadeaux?|tickets? (?:pcs|transcash|neosurf)|virement bancaire urgent|geschenkkarten?|gutscheinkarten?|paysafecard)/gi,
    code: /(?:(?:env(?:í|i)[ae]|compart[ae]|dime|confirm[ae]) (?:el |tu |su )?c(?:ó|o)digo de (?:verificaci(?:ó|o)n|seguridad)|(?:envoie|donne|partage|confirme) (?:le |ton |votre )?code de (?:v(?:é|e)rification|s(?:é|e)curit(?:é|e))|(?:senden sie|sende|nenne|gib|best(?:ä|a)tige) (?:den |deinen |ihren )?(?:best(?:ä|a)tigungs|sicherheits)code)/gi,
    person: /(?:perd(?:í|i) mi tel(?:é|e)fono|se rompi(?:ó|o) mi tel(?:é|e)fono|este es mi nuevo n(?:ú|u)mero|mam(?:á|a),? soy yo|pap(?:á|a),? soy yo|j['’]ai (?:perdu|cass(?:é|e)) mon t(?:é|e)l(?:é|e)phone|(?:voici|c['’]est) mon nouveau num(?:é|e)ro|maman,? c['’]est moi|papa,? c['’]est moi|mein handy ist kaputt|ich habe mein handy verloren|das ist meine neue nummer|hallo (?:mama|papa),? das ist meine neue nummer)/gi,
    delivery: /(?:su paquete (?:est(?:á|a) retenido|no pudo ser entregado)|tarifa de entrega|votre colis (?:est bloqu(?:é|e)|n['’]a pas pu (?:ê|e)tre livr(?:é|e))|frais de livraison|ihr paket (?:wurde zur(?:ü|u)ckgehalten|konnte nicht zugestellt werden)|zollgeb(?:ü|u)hr)/gi,
    toll: /(?:peaje impago|multa pendiente|amende impay(?:é|e)e|p(?:é|e)age impay(?:é|e)|unbezahlte maut)/gi,
    money: /(?:(?:env(?:í|i)ame|m(?:á|a)ndame|transfiere) dinero|necesito dinero urgente|necesito \d{2,}\s?(?:euros|d(?:ó|o)lares|\$|€)|(?:envoie-moi|transf(?:è|e)re) de l['’]argent|j['’]ai besoin d['’]argent|peux-tu m['’]envoyer \d{2,}\s?(?:euros|€)|(?:schick|überweis|ueberweis) mir (?:bitte )?geld|ich brauche dringend geld|kannst du mir \d{2,}\s?(?:euro|€))/gi,
  };

  function buildNormalized(src) {
    const hasInvis = /[\u00ad\u200b\u200c\u200e\u200f\u2060-\u2064\ufeff]/.test(src) || /[a-z0-9]\u200d[a-z0-9]/i.test(src);
    const hasStylized = /[\uff01-\uff5e]|\ud835[\udc00-\udfff]/.test(src);
    if (!hasInvis && !hasStylized) return null;
    let clean = '';
    const starts = [], ends = [];
    let stylizedCount = 0;
    for (let i = 0; i < src.length; ) {
      const cp = src.codePointAt(i);
      const step = cp > 0xffff ? 2 : 1;
      const ch = src.slice(i, i + step);
      if (/^[\u00ad\u200b\u200c\u200e\u200f\u2060-\u2064\ufeff]$/.test(ch)) { i += step; continue; }
      if (ch === '\u200d' && i > 0 && i + 1 < src.length && /[a-z0-9]/i.test(src[i - 1]) && /[a-z0-9]/i.test(src[i + 1])) { i += step; continue; }
      const isSty = (cp >= 0xff01 && cp <= 0xff5e) || (cp >= 0x1d400 && cp <= 0x1d7ff);
      if (isSty) stylizedCount++;
      const norm = isSty ? ch.normalize('NFKC') : ch;
      for (let k = 0; k < norm.length; k++) { starts.push(i); ends.push(i + step); }
      clean += norm;
      i += step;
    }
    return { text: clean, starts, ends, stylizedCount };
  }

  // "We will never ask you to hand cash to a courier" is a warning, not the ask. Scam messages also talk about fraud,
  // so a warning only counts when it directly governs the ask: no comma or "just / so / but / then" in between.
  const WARNS = /(?:\b(?:(?:never|not|won['’]?t)(?:,? ever)?|don['’]?t|no (?:genuine |real |legitimate |reputable )?(?:bank|company|police)(?: force)? (?:will|would)(?: ever)?)\s+send\s+(?:a|an|any)\s+(?:police\s+)?(?=courier|agent|officer)|\bnunca\s+(?:le\s+|te\s+)?(?:enviaremos|enviamos|enviará|mandaremos|mandamos|mandará)\s+(?:un|a un)\s+(?=mensajero|agente)|\bkein\s+(?=kurier)|\b(?:never|not|won['’]?t|don['’]?t)(?:,? ever)?\s+(?:(?:ask|tell|require|need|want|expect)(?:s|ed)?\s+(?:(?:you|customers|anyone|people|members)\s+)?to\s+)?(?=(?:withdraw|take out|hand|give|add|send|come|collect)\b)|\b(?:criminals|scammers|fraudsters|thieves)\b(?:\s+\w+){0,2}?\s+(?:ask|tell|get|persuade|want)s?\s+(?:you|people|victims)\s+to\s+|\bafter being told to\s+|\bnunca\s+(?:(?:le|te)\s+)?(?:(?:pediremos|pedirá|pide|pedimos)\s+(?:que\s+)?)?(?=retire|saque|entregue)|\b(?=heben sie (?:kein|nie))|\bne\s+(?=(?:retirez|remettez)\s+(?:jamais|pas))|\bn['’](?:envoyons|envoie)\s+(?:jamais|pas)\s+(?:de\s+|un\s+)?)/gi;
  const PHYSICAL = /courier|agent|officer|wallet|(?:apple|google|samsung) pay|coursier|mensajero|agente|coursier|kurier/i;
  // "We never send a courier to collect your card" is a warning only when nothing else follows it:
  // "…never send a courier alone, our agent will collect it" is the trick itself.
  const SENDS = /\bsend\s+(?:a|an|any)\s+(?:police\s+)?$|\b(?:envi|mand)\S+\s+(?:un|a un)\s+$|\bkein\s+$/i;
  const MORE = /\b(?:he|she|they)\b|^\w+\s+(?:away|back|home)\b|[;:–—]| - |(?:,|\b(?:and|y|und)\b)(?!\s+(?:or\s+|and\s+)?(?:your\s+|su\s+|tu\s+|ihre\s+)?(?:pin|cash|cards?|money|gold|tarjeta|dinero|efectivo|karte|bankkarte|bargeld)\b)|\b(?:but|so|unless|except|until|before|without|instead|only|pero|salvo|excepto|hasta|sin|aber|sondern|außer|bis|vor|nur|ohne)\b|\b(?:courier|agent|officer|mensajero|agente|kurier)\b.*\b(?:courier|agent|officer|mensajero|agente|kurier)\b/i;
  // "If you don't give it to our courier…" is a threat and "you do not need to come, our officer will…" is an instruction.
  const NOT_A_WARNING = /\b(?:if|unless|when|once|until|because|since|as|in case|should|why|wenn|falls|si)\s+(?:(?:you|u|we|i|it|he|she|they|the|your|this|that|money|cash|card)\s+){0,3}(?:(?:do|does|did|will|would|can|could|have|are|really|still|just|simply|then|now|today|choose to|decide to)\s+){0,3}$/i;
  const THREAT = /\b(?:arrest\w*|warrant|jail|prison|prosecut\w*|frozen|freeze|suspend\w*|blocked|locked|fined|charged|(?:be|is|are) lost)\b/i;
  const ASKS = /\b(?:ask|tell|told|require|need|want|expect|get|persuade|nunca)/i;
  // "If your son does not send a courier will collect your card" is missing a comma: the courier is coming.
  const COMING = /^\w+\s+(?:will|is|has|can|must|comes|collects)\b/i;
  // Anywhere else in the message, a person on the way or something to hand over means the warning is only cover for the ask.
  const PERSON = "(?:courier|agent|officer|detective|inspector|investigator|driver|colleague|engineer|messenger|representative|specialist|manager|man|men|woman|lady|guy|boy|partner|team|person|people|someone|somebody|one of us|he|she|they)";
  const HANDOVER = new RegExp("\\b" + PERSON + "\\b[^.!?\\n]{0,40}\\b(?:come|comes|coming|collects?|collecting|pick|picks|arrive|arrives|arriving|visit|visits|visiting|take|takes|taking|fetch|meet|see you|way|outside|there)\\b|\\b(?:give|hand|pass|leave|put|place|post|prepare|pack|withdraw|take out|bring(?![^.!?\\n]{0,30}\\bbranch\\b))\\b[^.!?\\n]{0,40}\\b(?:cards?|cash|money|gold|pin|savings|envelope|it|them|" + PERSON + ")\\b|\\b(?:wait|ready) for\\b", 'i');
  // Messages made only of plain bank or police advice. Every sentence has to be one of these, word for word:
  // anything unfamiliar ("DC Jones will collect it at 5pm") and the note stays. Missing the trick is worse than an extra note.
  // Small steps, each swapping one known phrase for a single mark, so the last pattern stays short and quick.
  const STEPS = [
    [/\b(?:us on |your bank on )?the number on (?:the back of )?your (?:bank )?card\b/gi, '\uE001'], // a number you already have
    [/\b(?:(?:your|any|a) )?(?:full |bank |debit |credit )?(?:cards?|cash|money|savings|gold|pin(?: number)?|passwords?|passcodes?|(?:card|bank|security) details|(?:security |one-time )?codes?)\b/gi, '\uE002'], // something of yours
    [/\uE002(?:(?:,? or |,? and |, )\uE002){1,4}/g, '\uE002'],
    [/\bsend (?:a|an|any) (?:police )?(?:courier|agent|officer)(?: to your (?:home|house|door|address))? to (?:collect|pick up|take) \uE002(?: from (?:you|your (?:home|house|door|address)))?/gi, '\uE003'], // what they would never do
    [/\bask (?:you )?(?:for|to (?:share|give|tell|hand over|withdraw|move|transfer)(?: us)?) \uE002/gi, '\uE003'],
    [/\uE003(?:(?:,? or |, )\uE003){1,2}/g, '\uE003'],
    [/\b(?:hang up|end the call|put the phone down|ignore it|delete it|do not reply|don['’]?t reply|report it(?: to (?:us|the police|your bank))?|(?:call|contact|ring|phone|tell) (?:(?:the police|your bank|999|911|112|159)\b|\uE001)|wait (?:for )?(?:five|ten|\d{1,2}) minutes)(?![a-z])(?: (?:immediately|now|right away|straight away)\b)?/gi, '\uE004'], // what to do
    [/\uE004(?:(?:,? and |,? then |,? and then |, )\uE004){1,3}/g, '\uE004'],
    // whole statements
    [/\b(?:we|your bank|(?:(?:a|the) )?(?:(?:real|genuine) )?(?:banks?|police(?: officers?)?)) (?:(?:(?:will|would|do|does) )?(?:never|not)(?: ever)?|won['’]?t(?: ever)?|don['’]?t|doesn['’]?t) \uE003/gi, '\uE005'],
    [/\bno (?:(?:genuine|real|legitimate|reputable) )?(?:bank|police force) (?:will|would)(?: ever)? \uE003/gi, '\uE005'],
    [/\b(?:criminals|scammers|fraudsters|thieves)(?: (?:may|might|can|could|will|often|sometimes|also|even)){0,2}(?: (?:pose as|pretend to be) (?:the police|police(?: officers)?|your bank|bank staff) and)? \uE003/gi, '\uE005'],
    [/\b(?:never|do not|don['’]?t) (?:share|give|hand|send|tell)(?: over)? (?:\uE002|it|them) (?:to|with) (?:anyone|a courier|a caller|a stranger)\b(?:, (?:not )?even (?:a police officer|the police|your bank)\b)?/gi, '\uE005'],
    [/\b(?:never|do not|don['’]?t) (?:let|allow) (?:a|an|any|anyone posing as an?) (?:courier|agent|officer) (?:to )?(?:collect|pick up|take) \uE002/gi, '\uE005'],
    [/^(?:if (?:in doubt|(?:you are|you['’]re) (?:worried|unsure|in doubt)|you (?:get|receive) (?:a|any) (?:call|text|message|email)(?: like this)?|(?:anyone|someone|a caller) (?:calls(?: you)?|says otherwise|comes to your (?:door|home)|asks (?:you )?(?:for|to (?:share|give|tell|hand over|withdraw|move|transfer)(?: them)?) \uE002)), )?(?:please )?\uE004$/i, '\uE005'],
  ];
  const ALL_PLAIN = /^(?:(?:remember|reminder|warning|important|please note|fraud (?:alert|warning))[:,]? )?\uE005(?:(?:,|;| -| –| —)(?: so| and)?(?: please| just)? [\uE004\uE005]){0,2}$|^(?:stay safe|be careful|thank you|thanks|remember|fraud (?:alert|warning)|dear customer)$/i;
  const isPlain = t => t.length <= 240 && !/[\uE000-\uE00F]/.test(t) && ALL_PLAIN.test(STEPS.reduce((x, [re, to]) => x.replace(re, to), t));
  let known = { src: null };
  function sentences(src) {
    if (known.src === src) return known;
    const parts = [];
    for (const m of src.matchAll(/[^.!?\n]+/g)) {
      const t = m[0].replace(/\s+/g, ' ').trim().replace(/^[,;:–—-]+ ?| ?[,;:–—-]+$/g, '');
      if (!t) continue;
      const plain = src[m.index + m[0].length] !== '?' && isPlain(t);
      // What not to do, or what criminals do, is advice. Only that clause: "never tell anyone, hand it to him" still counts,
      // and so does "he will not ask for your PIN when he collects the card".
      const asks = !plain && t.split(/[,;:–—]| - |\b(?:but|so|then|just|instead|and)\b/i).some(c => HANDOVER.test(c) &&
        !(/\b(?:never|not|won['’]?t|don['’]?t|criminals|scammers|fraudsters|thieves)\b/i.test(c) && !/\b(?:when|once|until|before|after|as)\b/i.test(c)));
      parts.push({ start: m.index, end: m.index + m[0].length, plain, asks });
    }
    return known = { src, parts, allPlain: parts.every(p => p.plain) };
  }
  const askedElsewhere = (src, start, from) => sentences(src).parts.some(p => p.asks && !(p.start < from && p.end > start));
  // "…give it to a courier, our officer will come to collect it": a second person, really on the way, in the same breath.
  const SECOND = /\b(?:courier|agent|officer|driver|colleague|he|she)\s+(?:will|is (?:going to|coming|on))\b/i;
  function wholeWarning(src, start, from) {
    const stop = src.slice(from).search(/[.!?\n]/), end = stop < 0 ? src.length : from + stop;
    return src[end] !== '?' && !/^\s*why\b/i.test(src.slice(start, from)) && !COMING.test(src.slice(from, end)) && !MORE.test(src.slice(from, end));
  }
  function isWarning(src, m) {
    if (!PHYSICAL.test(m[0])) return false;
    const start = Math.max(...['.', '!', '?', '\n'].map(c => src.lastIndexOf(c, m.index - 1))) + 1;
    if (sentences(src).allPlain) return true;
    for (const w of src.slice(start, m.index + m[0].length).matchAll(WARNS)) {
      if (askedElsewhere(src, start, start + w.index + w[0].length)) return false;
      const governed = start + w.index + w[0].length;
      if (NOT_A_WARNING.test(src.slice(start, start + w.index)) || /\b(?:need|want|expect)(?:s|ed)?\s+to\s/i.test(w[0])) continue;
      // A real warning says "a courier". "Do not give it to our (or the) courier…" comes from the people who have one,
      // unless it is plainly "we will never ask you to give it to our courier" and then stops.
      if (!SENDS.test(w[0]) && /\bto\s+(?:our|my|the)\s+(?:courier|agent|officer)\b/i.test(m[0])) {
        const rest = src.slice(m.index + m[0].length).split(/[.!?\n]/)[0];
        if (!ASKS.test(w[0]) || MORE.test(rest) || !/^\s*(?:$|(?:or(?! else| lose| you| your)|and|to|at|in|over|by|for (?:safe ?keeping|safety|collection|any reason))\b)/i.test(rest)) continue;
      }
      const after = src.slice(governed).split(/[.!?\n]/)[0];
      const first = /\b(?:courier|agent|officer)\b/i.exec(after), later = first ? after.slice(first.index + first[0].length, first.index + 300) : '';
      if (SECOND.test(later)) continue;
      if (THREAT.test(after) && !/\b(?:if|when|who|claim\w*|say\w*)\b/i.test(after)) continue;
      if (SENDS.test(w[0]) && !wholeWarning(src, start, governed)) continue;
      // Nothing may run on after the warning without punctuation: "…to collect your card put it in an envelope".
      if (SENDS.test(w[0]) && !/^\s*(?:$|[,;:–—-]|(?:or|and|y|und|from|at|in)\b)/i.test(src.slice(m.index + m[0].length).split(/[.!?\n]/)[0])) continue;
      // Inside the match it only counts as "an officer will never come…", not as a later "do not…" about something else.
      if (governed > m.index + 2) { if (/^(?:courier|agent|officer)\s+(?:will\s+)?$/i.test(src.slice(m.index, start + w.index))) return true; continue; }
      if (governed >= m.index - 2) return true;
      // Further back, it only carries over along "and / or": "never ask you to take out money and give it to our agent".
      // and never onto someone new: "do not come to the bank and our officer will collect it".
      if (!ASKS.test(w[0]) || /^(?:courier|agent|officer|driver|someone)\b/i.test(m[0])) continue;
      const between = src.slice(governed, m.index);
      if (between.length <= 60 && /\b(?:and|or|y|und|et)\b/i.test(between) && !/[,;:\n–—]| - |\b(?:just|so|but|then|instead|as|because|since)\b/i.test(between)) return true;
    }
    return false;
  }

  // "Pack the cash in a box and our driver will pick it up at 4pm": valuables packed up for someone who comes to fetch them.
  // This only ever adds a match. Both halves are needed, and what gets fetched has to be the package, not a sofa or you.
  const VALUE = "(?:\\b(?:(?:cash|money|savings|banknotes)\\b(?! (?:box|bag|register|drawer|tin|only|payment|back|tree|plant|clip|belt|order)s?\\b)|gold (?:bars?|coins?|bullion)\\b|gold\\b(?= (?:our|the|an?|give|hand|pass|in|into|inside|up|and|then|so|or|packed|packaged|boxed|wrapped|bagged|sealed|securely|carefully|well)\\b| [-–—]|[–—,.;\\n]|$)|(?:bank|debit|credit) cards?\\b|your cards?\\b)|[$£€] ?\\d[\\d,]{2,}(?:\\.\\d\\d)?(?= (?:cash|bail|bond|fine|from|of|you|we|in|into|inside|up|and|then|so|securely)\\b|[.,;]? ?$|[.,;] ))";
  const INTO = "\\b(?:in|into|inside) (?:(?:a|an|the|your|some|two|plain|small|sealed|brown|padded|cardboard|plastic|shoe) ?){0,4}(?:box|boxes|shoebox|bag|bags|envelope|parcel|package|container|suitcase|foil|newspaper)\\b";
  // "Bag up your clothes for cash" and "seal the box to get your money back" pack something else.
  const NEAR = "(?:(?!\\b(?:for|to|get)\\b)[^.!?\\n]){0,25}?";
  const PACK = new RegExp("\\b(?:pack(?:age)?|wrap|box|bag|seal|tape|bundle)\\b(?: up)?" + NEAR + VALUE
    + "|\\b(?:put|place|hide)\\b" + NEAR + VALUE + "[^.!?\\n]{0,30}?" + INTO
    + "|\\b" + VALUE + "[^.!?\\n]{0,20}?\\b(?:packed|packaged|boxed|wrapped|bagged|sealed)\\b"
    + "|\\b(?:withdraw|take out)\\b[^.!?\\n]{0,40}?(?:[$£€] ?\\d|\\b" + VALUE + ")[^\\n]{0,40}?\\b(?:pack|wrap|box|bag|seal|put|place) (?:it|them)\\b", 'gi');
  const FETCHER = "(?:someone|somebody|(?:our|a|an|the|my) (?:\\w+ )?(?:driver|courier|agent|officer|colleague|messenger|representative|rider|detective|inspector|investigator))\\b";
  const PARCEL = "(?:it|them|(?:the|your|this) (?:\\w+ )?(?:cash|money|gold|cards?)|(?:the|this) (?:\\w+ )?(?:box|bag|package|parcel|envelope)|everything)\\b";
  const FETCH = new RegExp("\\b" + FETCHER + "[^.!?\\n]{0,45}?\\b(?:collects?|pick(?:s|ing)? up|get|take|fetch)(?: " + PARCEL + "|(?= ?(?:$|[.,;!]|at \\d|today|tonight|tomorrow)))"
    + "|\\b" + FETCHER + "[^.!?\\n]{0,45}?\\bpicks? " + PARCEL + " up\\b"
    + "|\\b(?:give|hand|pass) " + PARCEL + "(?: over)? to " + FETCHER, 'i');
  const EVERYDAY = /\b(?:takings|till|deposit bag|loomis|brink['’]?s|g4s|armou?red|pizza|takeaway|takeout|groceries|food|meal|tips?|gratuity|school|donations?|charity|bake sale|raffle|fundrais\w+|birthday|gift(?! (?:box|bag|wrap))|rent|at clos(?:e|ing)|on delivery|drops? off(?! (?:a|the|your) (?:new|replacement)))\b/i;
  // Those words only make it ordinary when they say what is packed, who fetches it or what it is for: "put the rent in an envelope",
  // "the pizza driver will collect it", "…collect it for the school". "Our courier will collect it. The rent is due Friday" is still the ask.
  // A bank card, savings, bail or gold is never the takings, a tip or the rent, and neither is "your card" once a courier or an agent comes for it.
  const NEVER_EVERYDAY = /\b(?:bank|debit|credit) cards?\b|\b(?:gold|savings|bail)\b/i;
  // Where one thing being said stops and another starts.
  const CLAUSE_END = /[.,:](?!\d)|[!?\n;–—…()[\]|/•*\u2028\u2029\ud800-\udfff]| --? |\b(?:and|but|so|then|because|since|though|although|even|once|as (?:the|it|we|you|i)|while|until|before|after|during|by the time|if|unless|who|which|we|you|i|he|she|they|it['’]s|please|don['’]?t|do not|never|no|near|next to|beside|outside|behind|opposite|when(?! (?:your|the) (?:\w+ )?\w+ (?:arrives?|comes?|is delivered)\b))\b/i;
  // Something ordinary brought in return. A receipt, a refund or a new card is part of the trick.
  const DROPS_OFF = /^(?:,? (?:and|then|when|he|she|they|will)){1,3} drops? off (?:(?:a|an|the|your|our|my|some) )?(?:\w+ )?(?:sofas?|couch|furniture|tables?|chairs?|desk|bed|mattress|fridge|washer|dryer|bikes?|groceries|shopping|food|pizzas?|meals?|order|kids|children|laundry|flowers|cake)\b/i;
  // `before` is what stands between the packing and the pickup, `after` what follows it.
  function everyday(packed, before, got, after) {
    const both = packed + before;
    if (NEVER_EVERYDAY.test(both) || (/\byour cards?\b/i.test(both) && !/^some/i.test(got[0]))) return false;
    const clause = t => t.split(CLAUSE_END)[0].replace(/\bdrops? off\b/gi, ' ');
    // "Withdraw $900, the rent can wait, put it in…" runs over several clauses. Only the first says what the money is.
    // An aside does not either: "put the cash (the rent can wait) in…".
    const what = /^(?:withdraw|take out)\b/i.test(packed) ? clause(packed) : packed.replace(/(?:\(|, )(?!for\b)\w+ [^(),]*[),]/g, ' ');
    return EVERYDAY.test(what + clause(before))
      || EVERYDAY.test((/^\w+(?: (?!(?:from|with|for)\b)\w+){0,2}(?: (?:from|with|for)(?: \w+){1,3})?/.exec(got[0]) || [''])[0])
      || EVERYDAY.test((/^(?: \w+){0,3}? ((?:for|from|with|at|on|as|to|of|when)\b.*)/i.exec(clause(after)) || ['', ''])[1]) || DROPS_OFF.test(after);
  }
  const TRAVEL = /\b(?:passport|luggage|sunscreen|clothes|airport|flight|trip|taxi)\b/i;
  // Told not to, told about it, or already done: only when that is said of the packing itself, in the same clause.
  // "Your bank has asked you to…" and "we ask you to…" are the ask, not a warning.
  const NOT_TO = /(?:(?:\b(?:never|not)|n['’]t)(?: ever)?(?: (?:ask|tell|want|need|expect|get|allow|let)(?: (?:you|people|customers|anyone|them))?(?: to)?)?(?: (?:\w+,? ){1,5}or(?: (?:ask|tell) (?:you|people|customers|anyone|them) to)?)?|^\s*no (?:\w+ ){1,3}(?:will|would)(?: ever)? (?:ask|tell) (?:you|people|customers|anyone) to)\s*$/i;
  // The criminals have to be the ones asking: "to protect you from fraudsters you must pack the cash" is the ask.
  const ABOUT = /\b(?:scammers?|criminals?|fraudsters?|thieves|victims?|pensioners?)(?: (?:may|might|will|can|could|often|sometimes|are|is|were|was|have|has|been|being)){0,3} (?:ask|tell|told|persuade|trick|convince|get|want|con|conned|instruct|pressure)(?:s|d|ed)?\b(?!.*\b(?:so|and|but|therefore|please)\b).*$|^(?!.*\byou\b).*\b(?:told|asked|tricked|persuaded|convinced|conned)(?: (?:in)?to)?\s*$|\bif (?:anyone|someone|a caller|they|you are|you['’]re)(?: \w+){0,4}? (?:asks?|tells?|asked|told)(?: you)? to\s*$|\b(?:i|we|she|he|they)(?: have|['’]ve| had| just)*\s*$/i;
  // "Give our courier your card": the same ask, the other way round.
  const GIVE = /\b(?:give|hand|pass) our (?:courier|officer) your (?:(?:bank|debit|credit) )?cards?\b(?![^.!?\n]{0,30}\b(?:to pay|deliver\w*|at the|entering|check(?:ing)?[ -]in)\b)/gi;
  function packedUp(src) {
    const out = [];
    // A wrapped line is one sentence and "4 p.m." does not end one. `at` leads back to the original text.
    let text = '', last = 0;
    const at = [];
    const copy = (from, to) => { for (let i = from; i < to; i++) { text += src[i]; at.push(i); } };
    for (const m of src.matchAll(/[^\s.!?](?:[ \t]*\r?\n[ \t]*|[ \t]{2,})(?=[a-z])|\b([AaPp])\.[Mm]\./g)) {
      copy(last, m.index + 1);
      text += m[1] ? 'm' : ' ';
      at.push(m.index + m[0].length - 1);
      last = m.index + m[0].length;
    }
    copy(last, src.length);
    // Text from here on, up to a line break in the original, unless the next line plainly carries on ("…collect it / at closing").
    const line = (from, to) => {
      for (let i = from; i < to; i++) if (text[i] === ' ' && src.slice(at[i - 1] + 1, at[i] + 1).includes('\n') && !/^(?:on delivery\b|(?:for|from|at|when)\b(?: [\w'’]+){1,4})(?=[.!?\n]|$|,? (?:and|our|the|an?|someone)\b)/i.test(text.slice(i + 1, to))) return text.slice(from, i);
      return text.slice(from, to);
    };
    const add = (from, to, tail) => {
      const before = text.slice(Math.max(0, from - 80), from).split(/[.!?\n;:]|,(?! or\b)/).pop();
      const said = NOT_TO.test(before) || ABOUT.test(before);
      // "…except today our driver will pick it up" is the trick again.
      if (said && !/\b(?:except|unless|instead|but)\b|,[^.!?\n]*\bour\b/i.test(tail)) return;
      const m = [src.slice(at[from], at[to - 1] + 1)]; m.index = at[from]; out.push(m);
    };
    for (const m of text.matchAll(PACK)) {
      if (out.length >= 5) break;
      const end = m.index + m[0].length, rest = text.slice(end, end + 200);
      // The same sentence or the next one.
      const near = (/^[^.!?\n]*(?:[.!?\n]+[^.!?\n]*)?/.exec(rest) || [''])[0], got = FETCH.exec(near);
      if (!got) continue;
      const fetched = end + got.index + got[0].length;
      if (EVERYDAY.test(m[0] + near) && everyday(/^(?:withdraw|take out)\b/i.test(m[0]) ? line(m.index, end) : m[0], line(end, end + got.index), got, line(fetched, end + near.length))) continue;
      if (/^some/i.test(got[0]) && /envelope/i.test(m[0] + near) && !/\b(?:cards?|gold|savings|bail)\b/i.test(m[0])) continue; // a neighbor's collection
      if (/(?:up|collects?|get|take|fetch)$/i.test(got[0]) && TRAVEL.test(m[0] + near) && !/\b(?:envelope|box|parcel|package)\b/i.test(m[0] + near)) continue; // the driver is collecting you
      add(m.index, end + got.index + got[0].length, near.slice(0, got.index + got[0].length));
    }
    for (const m of text.matchAll(GIVE)) { if (out.length >= 5) break; add(m.index, m.index + m[0].length, ''); }
    return out;
  }

  // "Press Windows + R, then Ctrl + V, then Enter": a place that runs commands, and something to paste into it. The steps are often numbered
  // and on lines of their own, so the two halves are looked for apart and paired by how near they are. This only ever adds a match.
  // Both are read from a copy where line breaks, brackets and quote marks around the keys count as one space.
  const JOIN = '(?: ?[-+,&] ?| ?[.](?= ?(?:press|hit|tap|then|and) ) ?| (?:and|plus|then) | ?)(?:(?:and|then|press|hit|tap|the|letter) ){0,3}';
  const RUN_PLACE = new RegExp('(?:⊞ ?(?:win(?:dows)?\\b)?|\\bwin(?:dows)?\\b)(?: ?(?:logo )?(?:key|button|logo)\\b)?' + JOIN + '[rx]\\b|\\b(?:type run|terminal(?:\\.app)?|powershell|command prompt|cmd(?:\\.exe)?(?! ?(?:[-+,&.]|and\\b|plus\\b|key\\b|v\\b|space\\b))|run (?:box|dialog(?:ue)?|window|prompt)|script editor|(?:developer|dev|browser|javascript) (?:console|tools)|devtools|f12|file explorer)\\b', 'gi');
  const PASTE_IT = new RegExp('(?:\\b(?:ctrl|control|cmd|command)\\b|[⌘⌃])(?: key\\b)?(?: ?[-+,&]? ?shift\\b)?' + JOIN + 'v\\b|\\bpaste\\b', 'gi');
  // Copying alone is everyday, so there also has to be a check to pass, a problem to fix, something copied for you, or key-by-key steps.
  const PRETEXT = /\b(?:not a (?:ro)?bot|(?:are|you['’]?re|i['’]?m|am) (?:a )?human|human verification|re?captcha|captcha|turnstile|cloudflare (?:check|verif\w*|security)|verification (?:steps?|process|id|code below)|security (?:check|verification)|unusual (?:web |network )?traffic|copied (?:for you|to your clipboard)|(?:we|already|automatically) copied|on your clipboard|to (?:fix|solve|resolve|repair|continue|proceed|view|unlock|access|finish (?:the )?(?:check|verif\w*|sign\w*|log\w*))|(?:needs?|requires?|install) (?:an |the )?update)\b/i;
  const THEN_GO = /\b(?:press|hit|tap|click|push|and|then|by)(?: on)? (?:(?:the|your) )?(?:enter|return|run|ok|okay)\b|(?:[.,;:)\]+]|\d|^) ?(?:enter|return)\b(?! (?:the|your|a|an|my)\b)/i;
  // "If a page asks you to press Windows + R and Ctrl + V, close it" and "never paste anything into Terminal" are advice.
  // Only when both halves sit in that one sentence, and nothing in it or right after it goes on to give the steps anyway.
  const TOLD = "(?:copy and |copying and )?(?:(?:press|pressing|hold|open|opening|use|using|hit|copy|copying|paste|pasting|run|running|go to)\\b(?:(?!\\b(?:and|then|so|but|we|please)\\b)[^.!?\\n;:,]){0,40})?$";
  const NEVER_DO = new RegExp("\\b(?:never|do not|don['’]?t)(?: ever)? (?:ask (?:you|anyone|people) to )?" + TOLD, 'i');
  const IF_ASKED = new RegExp("(?:^|[,;]) *(?:if|when|whenever) (?:a|an|any|some) (?:[\\w-]+ ){1,3}(?:asks?|tells?|wants?) (?:you )?to " + TOLD, 'i');
  const FAKES_DO = new RegExp("(?:^|[:,;]) *(?:(?:some|many|these|the) )?(?:(?:fake|scam) (?:[\\w-]+ ){0,2}(?:pages|sites|websites|pop-?ups|captchas|messages|emails|ads)|scammers|criminals|attackers|hackers) (?:(?:will|may|can|often|sometimes|also|then|try to) ){0,2}(?:ask|tell|trick|get)(?:ing)? (?:you|people|users|victims|visitors|them) (?:to|into) " + TOLD, 'i');
  // What may follow the keys. Anything not listed here ("more than once", "close other programs first") and the note stays.
  const ENTER_TOO = "^[\"”'’\\]\\s]*(?:,?\\s*(?:and |then ){0,2}(?:press |hit )?(?:enter|return|ok)\\b)?[\\s,;–—-]*";
  const NOTHING_MORE = new RegExp(ENTER_TOO + "$|" + ENTER_TOO + "(?:to (?:prove|verify|show|confirm) (?:that )?you[^,;:]{0,20}|to (?:pass|fix) (?:a|an|any|some) [^,;:]{0,25}|(?:even )?(?:if|when|because|just because) (?:a|an|any|some) [^,;:]{0,60}|(?:from|for) (?:a|an|any) (?!other\\b)[^,;:]{0,40})$", 'i');
  const WALK_AWAY = new RegExp(ENTER_TOO + "(?:just |please |always |simply )?(?:close|leave|ignore|stop|(?:do not|don['’]?t) do)(?: (?:it|that|this|(?:the|that|this) (?:page|tab|site|website|window|browser|pop-?up|box|message)))?(?: (?:right away|immediately|now|at once|and leave))?(?:[\\s,;:–—-]+(?:it is|it['’]s|that is|that['’]s|this is) (?:a |an )?(?:trick|scam|fake)\\b.{0,20})?$", 'i');
  const TURNS = /\b(?:unless|except|until|instead|but|normal|fine|okay to|only|go ahead|do so|we|our)\b/i;
  function isAdvice(src, first, last) {
    const start = Math.max(...['.', '!', '?', '\n'].map(c => src.lastIndexOf(c, first - 1))) + 1;
    const stop = src.slice(first).search(/[.!?\n]/), end = stop < 0 ? src.length : first + stop;
    if (last > end || end - start > 400) return false;
    const before = src.slice(start, first), rest = src.slice(last, end), next = src.slice(end, end + 120);
    if (TURNS.test(src.slice(start, end)) || THEN_GO.test(next)) return false;
    return ((NEVER_DO.test(before) || FAKES_DO.test(before)) && NOTHING_MORE.test(rest)) || (IF_ASKED.test(before) && WALK_AWAY.test(rest));
  }
  // One space for each run of white space, brackets and quote marks. An apostrophe inside a word stays. at[i] is where character i was.
  function flatten(src) {
    let flat = '', from = 0; const at = [];
    for (const m of src.matchAll(/(?:[\s"“”‘()[\]<>`*_•]|\B['’]|['’]\B)+/g)) {
      for (let i = from; i < m.index; i++) at.push(i);
      flat += src.slice(from, m.index) + ' '; at.push(m.index); from = m.index + m[0].length;
    }
    for (let i = from; i <= src.length; i++) at.push(i);
    return { flat: flat + src.slice(from), at };
  }
  function pasteSteps(src) {
    const out = [], quote = (from, to) => { const m = [src.slice(from, to)]; m.index = from; out.push(m); };
    if (/\bpaste\b|\bv\b/i.test(src) && /\b(?:win(?:dows)?|run|terminal|powershell|command|cmd|script|console|tools|devtools|f12|explorer)\b|⊞/i.test(src)) {
      const { flat, at } = flatten(src), places = [...flat.matchAll(RUN_PLACE)], pastes = places.length ? [...flat.matchAll(PASTE_IT)] : [];
      let next = 0;
      for (const place of places) {
        if (out.length >= 4) break;
        const placeEnd = place.index + place[0].length, lead = flat.slice(Math.max(0, place.index - 24), place.index);
        if (/\bfrom (?:the |your |my )?$/i.test(lead)) continue; // "paste the error from Terminal"
        // "Meet me at Terminal 4" and "the bus terminal" are places to travel from. "Open Terminal 2. Paste" is a list.
        if (/^terminal$/i.test(place[0]) && (/\b(?:bus|coach|ferry|train|rail|airport|cruise|passenger|cargo|shipping|port) $/i.test(lead)
          || (/^ ?(?:\d|[a-h]\b)/i.test(flat.slice(placeEnd, placeEnd + 3)) && !/\b(?:open|launch|start|type|into|in|search|find)\b[^.!?]{0,12}$/i.test(lead)))) continue;
        while (next < pastes.length && pastes[next].index < place.index) next++;
        for (const paste of [...pastes.slice(next, next + 5), ...pastes.slice(Math.max(0, next - 2), next).reverse()]) {
          if (!paste) continue;
          const pasteEnd = paste.index + paste[0].length, first = Math.min(place.index, paste.index), last = Math.max(placeEnd, pasteEnd);
          if (last - first > 400) continue;
          const after = flat.slice(pasteEnd, pasteEnd + 90);
          // Steps end with a key press, after "paste" or after "paste it into Terminal".
          const into = paste.index < place.index && place.index - pasteEnd < 60 && /\b(?:in|into|inside|to)(?: (?:the|your|a|an|windows|mac))* $/i.test(lead);
          const go = paste.index > place.index ? THEN_GO.test(after) : into && THEN_GO.test(flat.slice(placeEnd, placeEnd + 90));
          // "Will paste the logs" and "Ctrl+V pastes" describe something. With "then press Enter" they are steps.
          const keys = /^(?:win|⊞)/i.test(place[0]);
          if (!go && !keys && /^(?: (?:the|your|my|any|some))? (?:logs?|output|errors?|results?|screenshots?|stack ?trace|files?|folders?|photos?|pictures?|documents?)\b/i.test(after)) continue;
          if (!go && /^ pastes\b/i.test(after) && /^ (?:opens|shows|is|launches|brings)\b/i.test(flat.slice(placeEnd, placeEnd + 10))) continue;
          // "Windows + R, type notepad, then paste your notes" opens an ordinary app.
          const app = keys && /(?:^|[^t’'\w] ?|\b(?:and|then|,) )type (?!anything\b|nothing\b|it\b|in\b|the\b|this\b|or\b)(?![^.!?]{0,20}\b(?:cmd|powershell|terminal)\b)/i.test(paste.index > place.index ? flat.slice(placeEnd, paste.index) : flat.slice(placeEnd, placeEnd + 40));
          if (!((keys && !app) || go || PRETEXT.test(flat.slice(Math.max(0, first - 300), last + 300)))) continue;
          if (isAdvice(src, at[first], at[last - 1] + 1)) continue;
          for (const m of paste.index > place.index ? [place, paste] : [paste, place]) quote(at[m.index], at[m.index + m[0].length - 1] + 1);
          break;
        }
      }
    }
    // The command itself, which is what such a page leaves on the clipboard.
    for (const re of [WINDOWS_COMMAND, COVER_NOTE]) for (const m of src.matchAll(re)) { if (out.length >= 5) break; out.push(m); }
    return out;
  }
  const WINDOWS_COMMAND = /\bmshta(?:\.exe)?\s{1,4}["']?(?:https?:|javascript:|vbscript:)[^\s"']{0,200}|\bmsiexec(?:\.exe)?\s[^\n]{0,60}?https?:[^\s"']{1,200}|\bcmd(?:\.exe)?\s{1,4}\/[ck]\s[^\n]{0,60}?\b(?:curl|powershell|mshta|msiexec|certutil|bitsadmin)\b|\b(?:curl|wget|iwr|irm|invoke-webrequest|invoke-restmethod)\s[^\n|]{3,200}\|\s{0,4}(?:iex|invoke-expression)\b|\b(?:powershell|pwsh)(?:\.exe)?\s[^\n]{0,200}?(?:\s-e(?:c|nc|ncodedcommand)?\s{1,4}["']?[a-z0-9+/=]{16,}|\s-w(?:in|indowstyle)?\s{1,4}(?:hidden|h|1)\b|\b(?:iex|invoke-expression)\b)/gi;
  // "# I am not a robot" after a command is there to look reassuring. It changes nothing about what the command does.
  const COVER_NOTE = /\b(?:curl|wget|bash|zsh|osascript|base64|powershell|pwsh|mshta|cmd|msiexec|rundll32|certutil|iwr|iex)\b[^\n#]{0,400}#(?:[^\n#]{0,60}\b(?:not a (?:ro)?bot|human verification|(?:are|am) human|re?captcha verif\w*|captcha verif\w*|cloudflare verif\w*|verification id)|[^\w\n#]{0,6}(?:re)?captcha(?=[^\w\n]*(?:\n|$|(?:check|passed|ok)\b)))\b/gi;

  // Some phrases do not count after certain words: "send $500" does, "never send $500" does not. Regex lookbehind would say that in one
  // pattern, but Safari before 16.4 cannot read it, and then nothing in this file loads. So each pair in `unless` is
  // [words just before, phrase]. Reading goes left to right like one pattern would: the earliest phrase wins, a phrase set aside is
  // stepped into rather than over, and in a tie the `unless` phrase comes first.
  function findAll(src, re, unless) {
    if (!unless) return [...src.matchAll(re)];
    const tracks = [...unless, ...(re ? [[null, re]] : [])].map(([before, phrase]) => ({ before, phrase, hit: undefined }));
    const out = [];
    for (let from = 0; ;) {
      let first = null;
      for (const t of tracks) {
        if (t.hit === undefined || (t.hit && t.hit.index < from)) {
          t.phrase.lastIndex = from;
          while ((t.hit = t.phrase.exec(src)) && t.before && t.before.test(src.slice(0, t.hit.index))) t.phrase.lastIndex = t.hit.index + 1;
        }
        if (t.hit && (!first || t.hit.index < first.index)) first = t.hit;
      }
      if (!first) return out;
      out.push(first);
      from = first.index + first[0].length;
    }
  }
  // Fixed phrases miss the same trick told in new words. These rules look for two ideas near each other instead: something to hand over and
  // "send it to me", a prize and a payment. Both parts are quoted. They only ever add a match, and a sentence that warns about the trick is left alone.
  const CASH = "(?:(?:[$£€₹¥]|\\b(?:rs|usd|aud|nzd|cad|aed|eur|gbp|sgd|inr)\\.? ?)\\d[\\d,.]*(?: ?(?:k|m|million|billion|thousand|lakh|crore)\\b)?|\\b\\d[\\d,.]* ?(?:k|usdt|btc|eth|dollars?|pounds?|euros?|bucks|quid|rupees|dirhams|usd|aud|gbp|eur|million)\\b)";
  const LINK = "(?:https?:\\/\\/|www\\.|\\b[a-z0-9-]{1,50}(?:\\.[a-z0-9-]{1,50}){0,4}\\.(?:com|net|org|co|io|info|xyz|top|app|link|site|online|shop|live|club|vip|icu|cc|me|ly|example)\\b)[^\\s]{0,200}";
  const TO_ME = "(?:(?:it|them|that|those|both|these) )?(?:(?:over|back|out|across|on|through) )?(?:(?:to|2) )?(?:me|us)\\b";
  const HAND = "(?:send|give|read|tell|text|forward|share|msg|message|email|pass|show|dm|whisper|pop|ping|drop|shoot|hand|relay|lend|loan)";
  const PLEASE = "(?:(?:can|could|would|will|cud) (?:you|u|ye)|please|pls|plz|kindly|if (?:you|u)(?: could|['’]d| would| can)|(?:you|u)(?:['’]ll)? (?:must|need to|have to|should|only have to|just need to)|(?:i|we)(?:['’]ll)?(?: just| only| still)? need(?: you)?|would you mind)";
  const ANYONE = "(?:the bank|your bank|the police|the embassy|the council|the family|your (?:family|friends?|wife|husband|partner|parents|children|kids|employer|boss|university|manager|solicitor|lawyer|neighbou?rs)|(?:the|any) neighbou?rs|(?:the )?(?:cashier|teller|staff|branch|office|house|hospital|customer service|support)|anyone|anybody|any (?:family|friend|relative|colleague)\\w*|others|people|them|me|us)";
  // A sum worth stopping for. Friends ask each other for twenty all the time.
  const BIG = "(?:(?:[$£€₹¥]|\\b(?:rs|usd|aud|nzd|cad|aed|eur|gbp)\\.? ?)(?:\\d{1,3}(?:,\\d{2,3})+|[5-9]\\d\\d|\\d{4,})|\\d ?(?:k|million|thousand|lakh|crore)\\b|\\b(?:\\d{1,3},\\d{3}|[5-9]\\d\\d|\\d{4,}) (?:usdt|dollars|pounds|euros|usd|bucks))";
  const has = (...parts) => src => parts.every(part => new RegExp(part, 'i').test(src));
  const g = s => new RegExp(s, 'gi');
  const WORTH = "\\b(?:won\\b(?!['’]t)|winner|winnings|prize|jackpot|lottery|sweepstakes?|award(?:ed)?|voucher|inherit\\w*|next of kin|beneficiary|(?:the|an|his|her|late) estate|compensation|rebate|refund\\b|unclaimed|grant\\b|entitled to|(?:you['’]?re|you are|u r|ur|owes u|owes you|we owe you|been) (?:owed|due|eligible|entitled|selected|chosen|overcharged|overpaid)|owes (?:you|u)|you qualify|(?:is|are) waiting for you|donat(?:e|ion)|payout|forgiveness|cash ?back|reward|gift\\b(?! ?(?:wrap|shop|receipt)))";
  const ACCOUNT_WORDS = "\\b(?:(?:bank|online|account|wallet|loan|tax|email|work|portal|banking) (?:account )?(?:log-?in|username|password|details|number|pin)|account number|sort code|routing number|iban|card (?:number|details|info\\w*)(?! ending)|(?:your|ur|the) (?:debit |credit |bank )?card\\b(?= for\\b)|(?:the|your|and) expiry(?: date)?|cvv|(?:3|three|4|four).digit (?:code|number) on the back|social security (?:number|no)|ssn|national insurance number|tax file number|medicare number|mother['’]s maiden name|date of birth|passport (?:photo|copy|number|scan)|(?:copy|photo|picture|scan) of (?:your|ur) (?:passport|id|licen[cs]e|driving licen[cs]e)|full (?:details?|information|names?)|(?:names?|address)[^.!?\\n]{0,20}\\b(?:occupation|age|phone number)|personal (?:details|information)|bank ?card details)\\b";
  const GIVE_UP = "\\b(?:enter|confirm\\w*|provid\\w*|submit\\w*|complete|fill (?:in|out)|return it|reply|respond|" + HAND + "|need (?:your|ur|the|a)|have your|let me have|ask(?:s|ing)? for|verify|update|upload|log ?in|sign in)\\b";
  // [category, first idea, second idea, how far apart, only when this is also in the message, never when this is in the same sentence]
  const PAIRS = [
    // Codes, passwords and private details
    ['code', g("\\b(?:(?:\\d{1,2}|four|five|six|seven|eight|twelve|twenty.?four)[- ](?:(?:digit|word|recovery|secret|seed) ){0,2}(?:codes?|numbers?|digits|pin|words?|phrase)|(?:the|a|your|ur|that|this|any|current|backup|verification|security|log-?in|confirmation|one.?time) (?:codes?|passcode|password|otp|pin)|passwords?|recovery (?:words?|phrase|key)|backup codes|authenticator)\\b"),
      g("\\b(?:" + HAND + "|what is|screenshot) " + TO_ME + "|\\b(?:reply|respond|answer|get back to (?:me|us)) with\\b|\\bread (?:it|them|that|those|out|the)\\b|\\b(?:written|write it|writing it) (?:on|down)\\b|\\b(?:give|tell|send|text|forward|share|enter|type|put|provide) (?:(?:me|us|him|her|them) )?(?:your|ur|the|those|that|both) (?:\\w+[- ]){0,3}(?:codes?|numbers?|digits|password|passcode|pin|words|phrase)\\b(?= (?:in the form|in(?:to)? the box|on (?:the|this|our) (?:form|page)|below|here|so\\b|that\\b|when\\b|and\\b|you\\b|over\\b|at [\\w-]+\\.))|\\b(?:he|she|they|we|i)(?:['’]d| would)?(?:['’]ll| will)?(?: just| only)? (?:need|like|want) (?:your|the)\\b"), 150, null, /\b(?:wi-?fi|netflix|spotify|streaming|gate|door|lockbox|spare key|password manager|on paper|forgot(?:ten)? password|(?:easier|hard|can['’]?t) (?:to )?remember|guess(?:ing)?|reuse|random words|garage|shed|locker|lobby|burglar alarm|page you have open|hang up)\b/i],
    ['details', g("\\b(?:(?:bank|online|online banking|banking|email|work|loan|tax|wallet) (?:account )?(?:log-?in|username|password|pin)|(?:current|full) password|cvv|(?:3|three|4|four).digit (?:code|number) on the back|card (?:number|details)[^.!?\\n]{0,25}\\b(?:expiry|pin|password|username|code)|account (?:number|details)[^.!?\\n]{0,25}\\b(?:pin|password|username)|(?:the|your|and) expiry(?: date)?|social security (?:number|no)|ssn|mother['’]s maiden name|full details?)\\b"), g(GIVE_UP), 110, null, /\b(?:in person|bring|at the desk|in the branch|hr portal|payslips?|yourself)\b/i],
    ['details', g(ACCOUNT_WORDS), g(GIVE_UP), 110, has("\\b(?:refund|rebate|compensation|prize|won(?!['’]t)|winner|lottery|claim|owed|entitled|benefits?|grant|payout|credited|released?|inheritance|estate|suspend\\w*|restricted|limited|on hold|verify|re-?confirm|fine|penalty|failed to|discharge|admin charge|processing fee)\\b|" + LINK), /\?\s*no way\b|\b(?:payslips?|expenses|in person|bring (?:your|photo)|at the desk|in the branch|pop in|library card|loyalty card|hr portal|payroll|pay you back|in the app|when you call|cashier)\b/i],
    ['fee', g("\\b(?:withdrawal|withdraw|payout|winnings|balance|funds)\\b"), g("\\bpay(?:ing)?\\b[^.!?\\n]{0,30}\\b(?:tax|fee|commission|clearance|charge)\\b[^.!?\\n]{0,20}\\b(?:first|before|to (?:release|unlock))\\b|\\b(?:tax|fee|commission|charge) (?:can['’]?t|cannot|can not) be (?:deducted|taken)\\b"), 160, /\b(?:release|unlock|clearance|deducted|(?:your|ur) (?:withdrawal|balance|payout|winnings|funds|account))\b/i, /\b(?:(?:i|we) (?:still |will |also )?(?:have|had|need) to pay|401k|pension|tax return)\b/i],
    ['fee', g("\\b(?:free|giving away|loving home|rehom\\w*)\\b"), g("\\bonly (?:pay|cover)(?: for)?(?: the)? (?:shipping|delivery|courier|transport|insurance)\\b"), 160, has(CASH, "\\b(?:shipping|insurance|gift ?cards?|transfer|by link|up ?front|before (?:he|she|it|they))\\b"), /\bpick (?:it|them|her|him) up\b/i],
    ['fee', g("\\b(?:wipe out|forgiv\\w*|cancel|clear|erase|settle) (?:all )?(?:your |ur )?(?:student )?(?:loans?|debts?)\\b"), g("\\b(?:one.?time|up ?front|enrol?lment|processing) (?:fee|payment|charge)\\b"), 160, /\b(?:we can|programs?|programmes?|scheme|qualif\w*|spots|act (?:now|today)|enrol?l\w*|approved|guarantee\w*)\b/i, /\b(?:avoid|instead of|slow way)\b/i],
    ['cutoff', g("\\b(?:electricity|power|gas|water|broadband|internet|phone line|sim|connection)\\b[^.!?\\n]{0,40}\\b(?:disconnect\\w*|cut off|shut off|switched off|blocked)\\b"), g("\\b(?:immediately|urgent(?:ly)?|at once|now|to avoid)\\b[^.!?\\n]{0,30}\\b(?:contact|call|ring|pay|dial)\\b|\\b(?:contact|call|ring|dial)\\b[^.!?\\n]{0,40}\\b(?:officer|immediately|at once|to avoid)\\b"), 200, /\b(?:officer|unpaid|overdue|not (?:been )?updated|(?:last|previous|your) (?:month['’]?s? )?bill|to avoid|pay|within \d)\b/i, /\b(?:planned|maintenance|works?|meter|last night|medical|until \d)\b/i],
    ['authority', g("\\b(?:overpaid|overpayment)\\b"), g("\\b(?:prosecut\\w*|arrest\\w*|legal action|court action)\\b"), 200, /\b(?:account below|today|by \d|within|transfer|link)\b/i, /\bno (?:legal|court) action\b/i],
    ['sendback', g("\\b(?:use|borrow) your (?:bank )?account\\b|\\b(?:receive|accept|take) (?:the |some )?(?:payments?|money|funds|transfers?) (?:in)?to (?:their|your|ur|an?) (?:own |personal |bank )*account\\b"), g("\\b(?:(?:keep|take) (?:\\d[\\d,.]*|" + CASH + "|a (?:cut|share))|(?:in|into) cash|cash (?:it )?out|(?:take|draw) (?:it|the money) out|(?:pass|send) (?:it|them|the (?:rest|balance|remainder)) on|forward (?:it|the rest))\\b"), 200],
    ['code', g("\\b(?:\\d|six|four|eight)[- ]?digit code\\b"), g("\\b(?:send|text|reply with|message)\\b[^.!?\\n]{0,45}\\bcode (?:here|now|below|back)\\b"), 60],
    ['invest', g("\\bsend (?:\\w+ )?(?:\\d[\\d.,]* ?)?(?:btc|bitcoin|eth|ether|usdt|coins?|crypto)\\b"), g("\\b(?:get|receive|we(?:['’]ll| will) send)\\b(?:[^.!?\\n]|\\.\\d){0,25}\\bback\\b"), 100, null, /\btest ?(?:net|wallet)\b/i],
    ['newbank', g("\\b(?:our|my) bank (?:details |account )?(?:has|have) changed\\b|\\bi(?:['’]ve| have) changed banks?\\b"), g("\\b(?:new account|direct deposit|account below|routing number)\\b"), 200, /\b(?:(?:can|could|would) you|please|kindly|account below|send (?:all|my|the|your))\b/i, /\b(?:with hr|usual number|signed letter|on the phone number you)\b/i],
    ['details', g("\\b(?:confirm|verify|send|reply with|give|provide)\\b[^.!?\\n]{0,20}\\b(?:your|ur) (?:log-?in|sign-?in) (?:details|credentials|info\\w*)\\b"), g("\\b(?:release|bonus|avoid|held|suspend\\w*|refund|locked)\\b|" + LINK), 130, null, /\busual (?:portal|site|app|page)\b/i],
    ['romance', g("\\b(?:baby|babe|darling|my love|honey|dear|love me)\\b"), g("\\b(?:army|military|navy|commander|rig|captain)\\b[^.!?\\n]{0,50}(?:" + CASH + "|\\bleave\\b)"), 260, has(CASH, "\\b(?:i(?:['’]m| am)\\b[^.!?\\n]{0,30}\\b(?:army|military|navy|captain|soldier|officer|rig)|my (?:leave|commander)|leave (?:papers|has to be paid)|to get (?:my )?leave)\\b")],
    ['details', g("\\b(?:open|set up|register|use) (?:an?|your) (?:bank )?account\\b(?: in your name)?"), g("\\b(?:in your name|give (?:me|us) the (?:card|password|details)|(?:receive|hold|pass on) (?:the |some |my )?(?:money|funds|payments?))\\b"), 160],
    ['details', g("\\b(?:tax forms?|w-?2s?|p60s?|payroll (?:file|records?|list)|(?:customer|client|staff|employee|contact) (?:list|database|records|files?|details))\\b"), g("\\b(?:" + HAND + ") " + TO_ME + "|\\b(?:kindly|quick(?:ly)?|before (?:noon|\\d)|private address|personal (?:email|address))\\b"), 160, /\b(?:tax forms?|w-?2s?|p60s?|salar\w+|social security|kindly|private address|personal (?:email|address)|leaving|new (?:job|company)|competitor)\b/i],
    // Letting someone in
    ['remote', g("\\b(?:screen.?shar\\w*|remote (?:access|support|session|app|tool|control)|share your screen|(?:install|download|get|open) (?:a|an|this|the|our|my) (?:\\w+[ -]){0,4}(?:app|program|tool|software|viewer|plug-?in|apk)|have your (?:computer|laptop|phone) (?:switched )?(?:on|ready|open))\\b"), g("\\b(?:so (?:that )?(?:i|we|he|she|they) can|(?:i|we)(?:['’]ll| will| can)|talk you through|walk you through|(?:open|logged? ?in(?:to| to)?|sign(?:ed)? in(?:to| to)?) (?:your |to your )?(?:online )?bank\\w*|your bank(?:ing)?)\\b"), 170, /\b(?:bank\w*|refund|account|virus|hack\w*|secure|security|technician|charge|payment|infected|protect\w*)\b/i],
    ['signin', g("\\b(?:approve|accept|tap yes|press yes|say yes to|confirm|allow|type in (?:the )?number|keep pressing)\\b"), g("\\b(?:(?:notification|prompt|request|pop-?up|alert)s?\\b[^.!?\\n]{0,40}\\b(?:on|to) your (?:phone|mobile|device|screen)|until (?:they|it) stops?|(?:i['’]?ll|i will|we['’]?ll|we will|i['’]?ve|i) (?:just )?(?:sen[dt]|trigger\\w*|push\\w*) (?:a |the |you a )?(?:prompt|notification|request)|(?:on|to) your phone\\. (?:when|just|please))"), 130, null, /\b(?:when you (?:sign|log) in|you just requested|leave request|holiday request|expenses?|timesheets?)\b/i],
    ['alarm', g("\\b(?:click|tap|press|hit) [\"“'‘]?(?:allow|accept|enable|yes)\\b[\"”'’]?"), g("\\b(?:robot|human|continue|download|watch (?:the|this|a) (?:video|clip|film|stream)|unlock|age|18)\\b"), 90],
    ['alarm', g("\\b(?:\\d+|multiple|several|many|severe|dangerous) (?:virus(?:es)?|threats|trojans?|malware|infections?)\\b|\\b(?:damaged|infected|corrupted|hacked|attacked) by\\b|\\b(?:virus(?:es)?|malware|spyware|trojan)\\b[^.!?\\n]{0,40}\\b(?:found|detected)\\b"), g("\\b(?:install|remove|clean|call|ring|download|repair|renew|act)\\b"), 170, /\b(?:phone|computer|device|battery|pc|browser|sim|mac|tablet|system|unsafe website)\b/i, /\b(?:care home|hospital|surgery|clinic|patients?|visit|ward|plants?)\b/i],
    ['alarm', g("\\bif (?:this|that|it) (?:was(?:n['’]?t| not)|is(?:n['’]?t| not)) (?:you|u|yours|done by you)\\b|\\bnot (?:you|u)\\?|\\b(?:did(?:n['’]?t| not)|do not|don['’]?t) (?:make|request|recogni[sz]e|authori[sz]e|place|approve) (?:this|it|the)\\b"), g("\\b(?:cancel|stop|call|ring|click|tap|secure|block|dispute|report|go to|visit|verify|refuse|review)\\b[^.!?\\n]{0,45}?(?:" + LINK + "|\\+?\\d[\\d ()-]{6,}\\d)|\\b(?:reply|text|press) [\"“'‘]?(?:no|n|cancel|1|2|yes|y)\\b"), 130, null, /\b(?:reminder|appointment|unsubscribe|opt out)\b/i],
    ['renewal', g("\\b(?:renew\\w*|subscription|charged|debited|order(?:ed)?|purchase\\w*|antivirus|protection plan|membership)\\b[^!?\\n]{0,70}?" + CASH + "|" + CASH + "[^!?\\n]{0,60}\\b(?:renew\\w*|subscription|charged|debited|protection plan)\\b"), g("\\b(?:call|ring|phone|contact|dial)\\b[^.!?\\n]{0,60}(?:\\+?\\d[\\d ()-]{6,}\\d)[^.!?\\n]{0,40}|\\bto (?:cancel|stop|dispute|refuse)\\b[^.!?\\n]{0,40}(?:" + LINK + "|\\d{3}[ -]?\\d{4})"), 220, /\b(?:cancel|dispute|refund|not you|did(?:n['’]?t| not)|unauthori[sz]ed|stop)\b/i, /\b(?:in the app|front desk)\b/i],
    ['cutoff', g("\\b(?:password|mailbox|email|account|storage|inbox|access)\\b[^.!?\\n]{0,45}\\b(?:expir\\w*|full|quota|limit(?:ed)?|out ?dated|deactivat\\w*|unusual)\\b"), g("\\b(?:click|tap|keep|verify|validate|re-?confirm|log ?in|sign ?in|upgrade|update|enter)\\b[^]{0,70}?(?:" + LINK + "|\\b(?:current password|same password|here to)\\b)"), 200],
    ['code', g("\\b(?:connect|link|validate|re-?sync|import|restore|verify) (?:your |ur )?(?:crypto )?wallet\\b|\\b(?:12|24|twelve|twenty.?four)[ -]?(?:recovery |secret |seed )?words?\\b"), g("\\b(?:enter|claim|airdrop|connect|type|form|send|share|give|sync\\w*|verify|confirm|lose)\\b"), 160],
    ['pay', g("\\b(?:gift|steam|prepaid|scratch|store|voucher|itunes) ?(?:cards?|vouchers?)\\b|\\bvouchers?\\b"), g("\\b(?:photos?|pictures?|pics?|send|read|email|text) (?:(?:me|us) )?(?:of )?(?:the )?(?:numbers?|codes?|backs?|pins?)\\b|\\b(?:numbers?|codes?) (?:on|from|off) the (?:back|card)\\w*|\\bscratch (?:off|the)\\b|\\b(?:pick up|get|buy|grab|purchase|need) (?:me |us )?(?:some |a few |\\w+ )?(?:" + CASH + " )?(?:\\w+ )?(?:gift|steam|prepaid) ?cards?\\b[^!?\\n]{0,80}\\b(?:reimburse|pay you back|settle up|clients?|urgent\\w*|surprise|today)"), 260],
    ['pay', g("\\b(?:friends (?:and|&|n) family|bitcoin (?:atm|machine)|crypto (?:atm|machine|address|wallet)|wallet address|western union|moneygram|money transfer (?:only|to)|cash by post|cash in the post)\\b"), g("\\b(?:pay\\w*|send|deposit|transfer|fee|skip)\\b"), 120, null, /\bfriends (?:and|&) family (?:discount|event|day|screening|night|tickets?)\b/i],
    ['invest', g("\\b(?:send|deposit|put in|start with|invest)\\b[^.!?\\n]{0,25}" + CASH), g("\\b(?:get|receive|make|earn|get back|becomes?|turns? into|grow\\w* to|worth)\\b[^.!?\\n]{0,25}(?:" + CASH + "|double|twice|\\d+ ?%)"), 110, /\b(?:guarantee\w*|days?|week|hours?|minutes?|profit|return|double|crypto|bitcoin|usdt|trad\w+|invest\w*)\b/i, /\b(?:sponsor|raffle|savings? (?:account|rate)|interest rate|rewards? points)\b/i],
    // Paying first
    ['fee', g(WORTH), g("\\b(?:pay|send|transfer|remit|cover|deposit|fee|charge|insurance|tax|duty|refundable|enrol?lment|admin(?:istration)?|courier cost|booking|clearance)\\b[^.!?\\n]{0,50}?" + CASH + "|" + CASH + "[^.!?\\n]{0,40}\\b(?:fee|charge|insurance|tax|duty|deposit|admin\\w*|enrol?lment|booking|per person|clearance|bond)\\b|\\b(?:pay|cover|take care of|settle) (?:only )?the (?:transfer|courier|delivery|release|legal|bank|clearance|admin\\w*) (?:charges?|fees?|costs?)\\b"), 260, null, /\b(?:order (?:#|no|number)|your order|excursion|school trip|returned? the item|holds? .{0,20}table)\b/i],
    ['fee', g("\\bfully refundable\\b|\\brefundable (?:when|once|after|on arrival)\\b|\\b(?:you['’]ll|you will|you|he['’]ll|we['’]ll) (?:get|have|receive) (?:it|this|that|the (?:money|deposit|fee)) back\\b|\\bi(?:['’]ll| will) (?:pay|give) (?:it (?:to )?)?(?:you|u)?\\b[^.!?\\n]{0,20}\\bback in (?!the\\b|an?\\b)|\\badd it (?:2|to) the price\\b"), g("\\b(?:pay|send|transfer|insurance|bond|deposit|fee|charge|crate|survey|kit|allowance|customs|permit|vaccin\\w*)\\b[^.!?\\n]{0,60}?" + CASH + "|" + CASH + "[^.!?\\n]{0,40}\\b(?:bond|deposit|fee|charge|insurance|booking|by link)\\b"), 220, /\b(?:first|before|once|when|until|today|tonight|this evening|by link|in advance|up ?front)\b/i, /\b(?:refundable (?:up to|until)|tenancy|move-?out|approved scheme|trip|holds rooms|forwarding address|students? (?:is|are|must)|boat|hire|keg|glasses)\b/i],
    ['fee', g("\\b(?:job|vacanc\\w*|hiring|position|role|salary|visa|sponsorship|placement|recruit\\w*|loan|scholarship|grant)\\b"), g("\\b(?:pay|send|transfer|deposit|buy|purchase|remit|processing|registration|training|starter|insurance|admin\\w*|equipment|uniform|background check)\\b[^.!?\\n]{0,45}?" + CASH + "|" + CASH + "[^.!?\\n]{0,45}\\b(?:fee|kit|training|registration|insurance|deposit|refundable|equipment|background check|money transfer)\\b"), 230, /\b(?:pay|send|buy|transfer|remit|deposit|only the)\b/i, /\b(?:statement|monthly payment|direct debit|autopay|expenses|receipts?)\b/i],
    ['deposit', g("\\b(?:flat|apartment|house|room|rental|rent|property|viewing|keys?|landlord|tenant|puppy|pupp(?:y|ies)|kittens?|caravan|car|cottage)\\b"), g("\\b(?:before|without) (?:you (?:can )?|the |a |any )?(?:view\\w*|see(?:ing)?|visit\\w*)\\b|\\b(?:abroad|overseas|out of (?:the )?(?:country|town|state)|working away|on (?:a )?mission)\\b|\\b(?:hold|secure|reserve) (?:it|the|your|this)\\b[^.!?\\n]{0,60}\\b(?:deposit|transfer|pay\\w*|send)|\\b(?:post|mail|courier|ship) (?:you )?the keys\\b"), 220, /\b(?:deposit|transfer|pay|send|wire)\b[^]{0,160}?(?:[$£€₹]|\bmoney\b|\brent\b|\bdeposit\b)/i, /\b(?:usual account|as usual|in person|come into the office|walk-?through|viewing (?:is )?(?:confirmed|booked)|forwarding address|estate agent will meet)\b/i],
    // Money moving through you, or somewhere new
    ['sendback', g("\\b(?:pay|send|give|cheque|check|transfer|add|deposit|forward|wire|total|sent|paid)\\b[^.!?\\n]{0,45}\\b(?:extra|more than|too much|additional|on top|over the (?:price|asking)|plus " + CASH + "|" + CASH + " to the total|the full amount)\\b|\\b(?:send|transfer|pay|deposit|credit|wire) (?:you|u)\\b[^.!?\\n]{0,25}" + CASH), g("\\b(?:give|send|pass|forward|refund|wire|pay|return|transfer)\\b[^.!?\\n]{0,40}\\b(?:the (?:difference|rest|extra|remainder|balance|driver|agent|mover|shipper|courier)|it on|that (?:on )?to|(?:on )?to (?:him|her|them|my|the|our))\\b|\\b(?:must|need to|please|can you|could you) (?:refund|return|send back)\\b|\\b(?:keep|take) " + CASH), 230],
    ['newbank', g("\\b(?:new|alternat\\w*|different|another|updated|revised|temporary|reversal|safe|secure|escrow|holding|verification|reserve|protected|client|(?:cousin|friend|brother|sister|partner|agent|officer|colleague|landlord)['’]?s?(?: own)?) (?:(?:bank|client|verification|reserve|holding) ){0,2}(?:accounts?|bank details|payment details|details|iban)\\b|\\b(?:changed|switched|moved|updat\\w+)\\b[^.!?\\n]{0,25}\\b(?:banks?|bank details|bank account|accounts?|direct deposit)\\b|\\baccount (?:i|we)(?:['’]ll| will)? (?:text|send|give)\\b|\\bin(?:to)? escrow\\b|\\bthe case officer['’]s own name\\b"), g("\\b(?:send|transfer|pay\\w*|move|wire|remit|deposit|place|put|settle)\\b[^.!?\\n]{0,60}\\b(?:money|funds?|savings|balance|payment|amount|invoice|it|" + "transfer|salary|wages|total)\\b|\\b(?:before (?:pay ?day|payroll|friday|the next (?:run|payment))|when you make the (?:transfer|payment)|the transfer|new details are (?:below|attached)|next pay)\\b"), 230, null, /\b(?:haven['’]?t changed|have not changed|details are the same|same as (?:on|always|before)|your own account ending)\b/i],
    ['money', g("\\b" + PLEASE + "\\b[^.!?\\n]{0,60}\\b(?:send|lend|loan|transfer|wire|pay|cover|spot|help|front|put up)\\b|\\b(?:send|transfer|wire|lend|pay|put up|top ?up|remit)\\b(?= )"), g(CASH), 150, src => /\b(?:can['’]?t (?:talk|speak|take calls)|cannot (?:talk|call)|(?:to|in|into|through) (?:my|his|her|the) (?:cousin|friend|agent|officer|landlord|doctor|nurse|lawyer|partner|manager|colleague|clerk)|haven['’]?t met|never met|immigration|customs|embassy|deport\w*|robbed|mugged|hotel (?:manager|bill)|inheritance|clear the negative|usdt|crypto|bitcoin|money transfer|western union|(?:proof|sign) of trust|warrant|(?:criminal |serious )charges|travel allowance|before i can|or else|don['’]?t tell|do not tell|for (?:fuel|bail|his (?:food|ticket|release)|her (?:food|ticket|release)))\b/i.test(src) && (has(BIG)(src) || !/\b(?:pay (?:you|u) back|dinner|pizza|taxi|cake|present|babysitter|electrician|plumber)\b/i.test(src))
      || has(BIG, "\\b(?:airport|hospital|surgery|operation|stranded|stuck|new (?:number|phone)|work phone|locked out|limits? how much|(?:pay|refund|repay) (?:you|u) back|dear friend|god|sick|frozen|commission|gun ?point)\\b")(src), /\b(?:invoice \d+|receipt|direct debit|autopay|statement|spent|address|postal worker|local depot)\b/i],
    // Handing things over at the door
    ['handoff', g("\\b(?:courier|officer|agent|driver|colleague|someone|detective|messenger|engineer|representative|he|she|they)\\b[^.!?\\n]{0,45}\\b(?:collect|pick (?:it |them )?up|come by|come round|come for (?:it|them)|meet you|call round|be (?:there|with you|over)|wait outside)\\b"), g("\\b(?:compromised|old|bank|debit|credit|your) cards?\\b|\\bwithdraw\\w*\\b|\\bin cash\\b|\\bgold\\b|\\bwith the pin\\b"), 200, /\b(?:pin|police|fraud|counterfeit|compromised|cloned|evidence|investigation|inquiry|enquiry|safe ?keeping)\b/i, /\b(?:on delivery|your order|pay (?:him|her|them|the driver) when)\b/i],
    // Threats, and officials who want paying
    ['threat', g("\\b(?:i|we)(?:['’]ve| have|['’]ll| will)?(?: got| found| recorded| copied| hacked| seen| saved)? (?:your|ur|you)\\b[^.!?\\n]{0,40}\\b(?:pics?|photos?|pictures|videos?|messages|contacts?|camera|browsing|secrets?|screenshots|passwords?|operating system|device)\\b|\\b(?:private messages|screenshots|embarrassing|recorded you|watching you|your nudes|intimate (?:photos?|pictures|videos?))\\b"), g("\\b(?:pay|send|transfer|settle)\\b[^.!?\\n]{0,45}(?:" + CASH + "|\\b(?:bitcoin|crypto|btc)\\b)|" + CASH + "[^.!?\\n]{0,30}\\b(?:by transfer|in (?:crypto|bitcoin)|or (?:i|we)|now)\\b|\\bpay (?:me |us )?\\d{2,}(?: now| today| tonight)? or (?:i|we|else|they|every ?one|your)\\b"), 280],
    ['authority', g("\\b(?:arrest\\w*|warrant|deport\\w*|lawsuit|legal action|serious charges|criminal (?:charges?|case|record)|prosecut\\w*|(?:taken|take you) to court|court (?:action|summons|order)|(?:outside|out) of court(?:house)?|bailiffs?|police case|money laundering|hit and run|seiz\\w+|formal record|(?:enrol?ment|visa|licen[cs]e|registration|passport|benefits?) (?:will be |is |has been |to be )?(?:cancel\\w*|revoked|suspend\\w*|stopped)|suspend your (?:registration|licen[cs]e))\\b"), g("\\b(?:pay|payment|send|transfer|settle|settlement|remit|fee|fine)\\b[^.!?\\n]{0,70}?" + CASH + "|" + CASH + "[^.!?\\n]{0,40}\\b(?:fine|fee|settle\\w*|by (?:phone )?transfer|today)\\b|\\b(?:transfer all|stay on (?:the )?(?:video|call|line|phone)|do not (?:inform|switch off|contact|hang up)|pay here|pay (?:now|today|immediately))\\b"), 330, null, /\b(?:parking permit renew|court (?:hire|booking)|tennis|badminton|squash)\b/i],
    ['toll', g("\\b(?:tolls?|crossing|fine|penalty|parking|congestion|road tax|vehicle tax|registration|council tax|census|tax (?:bill|payment)|licen[cs]e fee)\\b"), g("\\b(?:pay\\w*|settle|complete|finish|update|clear|avoid|resolve)\\b[^]{0,70}?" + LINK), 200, /\b(?:avoid|or (?:the |a |it |your )|penalty|fine|before|within|today|outstanding|overdue|unpaid|suspend\w*|legal)\b/i],
    // A link that comes with a problem or a loss
    ['delivery', g("\\b(?:parcel|package|delivery|shipment|payment (?:method|details)?|billing|subscription|invoice|order|customs)\\b[^.!?\\n]{0,80}\\b(?:held|hold|fail\\w*|problem|issue|unable|unpaid|declin\\w*|return\\w*|incomplete|missing|couldn['’]?t|could not|damaged|expired?|suspend\\w*|not (?:be )?(?:delivered|taken|processed)|attempted|due)\\b|\\b(?:could not|couldn['’]?t|unable to|failed to) (?:take|process|deliver|complete)\\b"), g("\\b(?:pay|update|confirm|reschedule|rebook|claim|cancel|verify|settle|click|tap|release|fix|resolve|schedule|enter|log ?in|complete)\\b[^]{0,60}?" + LINK), 200],
    ['cutoff', g("\\b(?:permanent(?:ly)?|will (?:be )?(?:lose|deleted?|removed?|suspend\\w*|clos\\w+|terminat\\w*|deactivat\\w*|block\\w*|lock\\w*|erased?|shut ?down|cancel\\w*|destroyed)|is (?:full|almost full|scheduled for removal|suspended|limited|on hold|paused|restricted)|lead to|be (?:deleted|suspended|closed|removed|deactivated|destroyed|shut down))\\b"), g("\\b(?:click|tap|upgrade|pay|verify|confirm|log ?in|sign ?in|sync|update|enter|restore|reactivate|renew|appeal|install|download|unlock|keep)\\b[^]{0,80}?" + LINK + "|\\b(?:install|remove now|send me your|reply with)\\b"), 220, null, /\b(?:didn['’]?t|did not) (?:sign up|register|ask for|request)\b[^.!?\n]{0,30}\bignore this (?:email|message)\b/i],
    ['refund', g("\\b(?:refund|rebate|compensation|reimburse\\w*|over-?(?:paid|charged|payment)|(?:energy|energy bill|cost of living|support|relief|stimulus|hardship) (?:bill )?(?:support )?(?:payment|grant|fund)|owe[sd]? (?:you|u))\\b"), g("\\b(?:claim|log ?in|login|sign in|complete|enter|click|tap|confirm|submit|reply|apply|fill)\\b[^]{0,70}?(?:" + LINK + "|\\b(?:card|bank|account|details|password|username|form)\\b)"), 220, null, /\b(?:original payment method|to the card you paid with|within \d+(?:-\d+)? (?:business|working) days|back to (?:the|your) card|ask in the app)\b/i],
    ['prize', g("\\b(?:won(?!['’]t)|winner|prize|congrat\\w*|jackpot|lottery|(?:free|gratis) (?:[$£€₹]\\d+|\\w+ )?(?:voucher|gift|iphone|phone|holiday|trip|tickets?|gift ?card)|" + CASH + " (?:gift ?card|voucher)|holiday draw|shopper draw|lucky (?:draw|winner|number))\\b|\\bfree " + CASH), g("\\b(?:claim|share with|click|pay|reply|contact|unlock|confirm your|which card|refundable)\\b"), 200, null, /\b(?:raffle (?:at|winner is)|sports day|bake sale|quiz night|well done|our team|the league)\\b/i],
    ['prize', g("\\b(?:next of kin|unclaimed|(?:late|deceased) (?:husband|father|client|mr|mrs|wife|uncle)|died without|the estate (?:is )?(?:of|valued)|my inheritance|left (?:behind )?" + BIG + ")"), g(CASH + "|\\b(?:confidential|per ?cent|\\d+%|risk.?free|share|donate|charity|solicitor|your (?:full )?(?:information|details))\\b"), 330],
    // Investments and easy money
    ['invest', g("\\b(?:guarantee[ds]?|risk.?free|no risk|never loses?|can['’]?t lose|cannot lose|zero risk|\\d+ ?% (?:profit|return|bonus|a (?:day|week|month))|double your|turn " + CASH + "[^.!?\\n]{0,15}into|little.known|loophole|before the usual age|withdraw(?:n)? (?:any ?time|all)|(?:my|our|the) (?:first|second) withdrawal)\\b"), g("\\b(?:invest\\w*|trad(?:e|es|ing)|signals?|profits?|returns?|crypto|coins?|gold|forex|pension|token|usdt|shares|bot|scheme|lodges|commission|platform|node)\\b"), 200, null, /\b(?:not guaranteed|no guarantee|money-?back guarantee|\d+.year guarantee|guaranteed (?:delivery|irish|entry))\b/i],
    ['invest', g("\\b(?:my|her|his|our|an?) (?:uncle|aunt|mentor|teacher|investment (?:teacher|adviser|advisor|coach|group)|analyst|broker|insider|friend works|cousin)\\b|\\bfriend works in\\b|\\b(?:vip|private|investment|trading|signals?) (?:group|channel|club|community)\\b|\\bincome circle\\b|\\binvite (?:two|three|four|\\d+) (?:friends|people|others)\\b"), g("\\b(?:trad(?:e|es|ing)|invest\\w*|crypto|usdt|profits?|returns?|gold|signals|forex|put in|you receive|purchased by the state)\\b"), 230, /\b(?:\d+ ?%|guarantee\w*|double|profits?|returns?|copy|risk|usdt|crypto|signals|sceptical|skeptical|quietly|you receive|purchased by the state|when you reach)\b/i],
    ['job', g("\\b(?:tasks?|commission|work from home|remote (?:job|work|role)|part.?time|no (?:experience|interview)|easy (?:money|work|job)|per day|a day|data entry|like (?:videos|posts)|rate (?:products|hotels|apps)|mystery shopper|parcel (?:handler|agent)|reshipp\\w*|payment (?:agent|processor))\\b"), g("\\b(?:top.?up|clear the negative|withdraw|whatsapp|telegram|message me|text me|dm|deposit|pay today|your (?:own )?bank account|receive (?:the )?(?:payments?|funds)|forward (?:the |them|it)|recharge|negative balance|salary|earn)\\b"), 230, has(CASH, "\\b(?:no (?:experience|interview)|whatsapp|telegram|usdt|crypto|commission|top.?up|recharge|your (?:own )?bank account|easy|guaranteed|from home|from your phone|reshipp\\w*|mystery shopper|pay today)\\b"), /\b(?:holiday pay|annual leave|rota|timesheet|payslips?|expenses|expense|interviews?\. following)\b/i],
    // Do not check, do not tell
    ['secret', g("\\b(?:do not|don['’]?t|dont|never|no need to|there['’]?s no need to|please avoid|rather (?:you )?(?:didn['’]?t|not)|prefer (?:that )?(?:you )?(?:didn['’]?t|not to)|not to|without) (?:please )?(?:tell(?:ing)?|inform(?:ing)?|call(?:ing)?|ring(?:ing)?|phone|phoning|contact(?:ing)?|mention(?:ing)?|discuss(?:ing)?|speak(?:ing)? (?:to|with)|talk(?:ing)? (?:to|with|about)|ask(?:ing)?|involve|say)\\b(?! back)(?: (?:it|this|that|anything|a word))?(?: (?:to|with|about it to))?(?: " + ANYONE + "\\b)?"), g(CASH + "|\\b(?:transfer|payment|deposit|bank|withdraw\\w*|savings|gift ?cards?|wire|estate|invoice|fund)\\b"), 330, src => has(BIG)(src) || /\b(?:transfer (?:the|it|your|all|this)|withdraw|by wire|wire (?:the|it)|new (?:bank |account )?details|gift ?cards?|purchase money|send the (?:deposit|payment|balance|money))\b/i.test(src), /\b(?:surprise|birthday|leaving present|anniversary|never (?:call|phone|ask|contact) you|we will never|we['’]ll never|our (?:drivers|staff) (?:will )?never|nothing (?:is )?(?:due|to pay)|if anything['’]?s on fire|do not reply to this)\b/i],
    ['secret', g("\\b(?:tell (?:them|him|her|the (?:cashier|bank|teller|staff))|say|choose|pick|select)\\b[^.!?\\n]{0,40}\\b(?:you['’]?re (?:buying|paying|renovating|helping)|it['’]?s (?:for|a)|paying a|continue anyway|family member|friend|gift|building work|home improvements?)\\b|\\bif (?:it|they|the (?:bank|app|cashier|teller)|anyone|your bank|he|she) asks\\b(?! (?:you|for|me|to)\\b)|\\b(?:treat (?:it|this) as|keep (?:it|this)(?: \\w+){0,3}|strictly) (?:confidential|private|secret|quiet|between us|from public)\\b|\\b(?:strictly|entirely) (?:confidential|private)\\b|\\bletting (?:\\w+ ){0,3}in quietly\\b"), g(CASH + "|\\b(?:transfer|payment|withdraw\\w*|cash|bank|deposit|estate|claim|account)\\b"), 330, src => has(BIG)(src) || /\b(?:withdraw\w*|transfer|estate|next of kin|account)\b/i.test(src), /\b(?:surprise|birthday party|medical|results|counsell?ing)\b/i],
    // Someone you met online, or a relative on a new number
    ['person', g("\\b(?:(?:new|temporary|work|friend['’]?s) (?:work )?(?:phone|number|mobile|tablet)|(?:lost|dropped|broke|smashed) my (?:phone|mobile)|phone (?:is )?(?:broke\\w*|smashed|died)|locked out of (?:my|ur|the)|(?:husband|wife|son|daughter|cousin|nephew|niece|grandson|granddaughter|brother|sister|mother|father|mum|mom|dad)\\b[^.!?\\n]{0,40}\\b(?:accident|brought in|hospital|stopped|arrested|detained|custody|in trouble|crash|immigration))\\b|\\b(?:robbed|mugged|held at (?:customs|immigration|the airport))\\b"), g(BIG + "|\\b(?:send|need|pay|settle)\\b[^.!?\\n]{0,25}(?:" + CASH + "|money|bills?)|\\bget a (?:text|code)\\b"), 300, null, /\b(?:same number|photos|rota|address|dinner|taxi|pizza|babysitter|visiting hours|claim number|excess)\b/i],
    ['romance', g("\\b(?:my (?:love|dear|darling|queen|king|heart)|sweetheart|darling|babe|honey|haven['’]?t met|never met|(?:loved|enjoyed) (?:our|your) (?:chats?|letters|messages|talks)|getting to know you|(?:meet|see|seeing) you (?:at last|soon|in person)|(?:think|feel) (?:i can trust|so (?:close|much closer))|our (?:home|future|wedding|love)|dating site|widower|widow|lonely)\\b"), g(BIG + "|\\b(?:open an account|gift ?cards?|inheritance|stamp duty|customs|private chat|travel allowance|safety badge|your card|bitcoin|crypto|fee)\\b"), 420, /\b(?:never met|haven['’]?t met|trust|dating|online|inheritance|stamp duty|customs|visa|before i can|board|parcel|solicitor|hospital|operation|surgery|army|rig|offshore|deployed|gift ?cards?|crypto|bitcoin|invest\w*|cousin['’]?s? account|do not tell|don['’]?t tell|my (?:cousin|agent))\b/i, /\b(?:dinner|groceries|picked up|restaurant|booking|anniversary|mortgage|rent|honeymoon|kitchen)\b/i],
    // Buying and selling
    ['deposit', g("\\b(?:scan (?:this|the|my) (?:qr|code)|enter (?:your |the )?(?:payment |upi |bank )?pin|(?:insurance|courier|shipping) (?:fee |cost |first )?[^.!?\\n]{0,15}by link)\\b"), g("\\b(?:receive|get (?:the|your) (?:money|payment)|money will (?:come|arrive)|collect the payment|first)\\b"), 150],
    ['sendback', g("\\b(?:courier|driver|agent|mover|shipper|nephew|brother|cousin)\\b[^.!?\\n]{0,40}\\b(?:collects?|pick(?:s|ing)? (?:it |them )?up|is booked|will (?:come|collect|bring))\\b|\\bhand(?:ing)? it to the (?:driver|courier)\\b"), g("\\b(?:can['’]?t|cannot|can not|won['’]?t be able to) (?:come|see|view|make it|collect|attend)\\b|\\b(?:offshore|on (?:a|the) rigs?|overseas|out of town|deployed|at sea)\\b|\\bmay take (?:\\w+ ){1,3}days?\\b|\\bcan take (?:\\w+ ){1,3}days?\\b|\\battached (?:a |the )?(?:screenshot|proof)\\b|\\bpay(?:ment)? (?:by|with|is) (?:cheque|check|pending|on hold)\\b"), 300, /\b(?:cheque|check|transfer\w*|pending|paypal|extra|insurance|screenshot|up ?front|full amount|agent|wire)\b/i, /\b(?:tracking number|your order|warehouse)\b/i],
    ['hurry', g("\\b(?:driveway|roof|tarmac|gutters?|slates?|paving|loft|chimney)\\b"), g("\\b(?:left ?over|cash (?:only|today|up front)|has to be (?:now|today)|today only|run (?:you|ye) (?:down )?to the bank|start (?:right )?now|before it (?:sets|rains|falls))\\b"), 260, new RegExp(CASH, 'i')],
    ['renewal', g("\\b(?:toner|printer|directory|domain|trade ?mark|trading name|listing|office supplies|business register|web ?site)\\b"), g("\\b(?:invoice|remit|pay|renew\\w*|payment slip|approved by you)\\b[^.!?\\n]{0,60}?" + CASH + "|" + CASH + "[^.!?\\n]{0,60}\\b(?:invoice|will follow|payment slip|register)\\b|\\bthis is not a bill\\b"), 260, /\b(?:this is not a bill|can['’]?t be returned|cannot be returned|by friday|until (?:friday|today|tomorrow)|just need the|signs for|another company|expires?|deadline|if we do not hear)\b/i],
    ['signin', g("\\b(?:document|file|voicemail|invoice|fax|message|payslip|bonus|secure message)\\b[^.!?\\n]{0,60}\\b(?:shared|waiting|received|listen|expires?|for you|from \\+?\\d)|\\bnew voice ?mail\\b|\\bhas been shared with you\\b"), g("\\b(?:log ?in|sign ?in|login|enter)\\b[^.!?\\n]{0,40}\\b(?:with|account|email|password|to (?:view|listen|open|read))\\b"), 200, new RegExp(LINK + '|\\b(?:expires?|password|(?:work|office) (?:email|account))\\b', 'i')],
  ];
  // A sentence about the trick, not the trick: "criminals may ask you to…", "we will never ask for…". Judged one sentence at a time.
  const TELLS_ABOUT = /\b(?:(?:wary|careful|cautious|suspicious|aware) of|(?:any|an|a) (?:\w+ )?(?:message|email|call|text|caller)s? (?:that|which|who)? ?ask(?:s|ing)|(?:criminals?|scammers?|fraudsters?|thieves)\b[^.!?\n,]{0,12}\b(?:may|might|will|can|could|often|sometimes|have|use|send|phone|call|ask|trick|try|tell|claim|pretend|pose|target|want)|(?:fake|scam) (?:\w+ )?(?:texts?|messages?|emails?|calls?|pages?|sites?|websites?|pop-?ups?|adverts?|ads?|invoices?|couriers?|links?)|(?:this|it) (?:is|was)(?:n['’]t us| a scam| fake)|they (?:ask|tell|trick|pressure|push) (?:people|customers|victims|members|you)|a warning (?:to|about)|no (?:real|genuine|honest) \w+ (?:does|will|would|asks)|looks like it['’]?s from|(?:is|are|it['’]?s) (?:a |just a |all )?(?:fake|hoax)\b|(?:do not|don['’]?t) (?:(?:ring|call) (?:the|that) number|(?:click|tap|open) (?:on )?(?:it|the link|that link))|pretend(?:ing|s)? to be|claim(?:ing|s)? to be|(?:texts?|messages?|emails?|calls?) (?:saying|claiming|that says?)|they (?:often|may|might|will|usually) (?:\w+ )?(?:say|ask|tell|claim|pretend)|someone (?:texts|calls|rings|emails|messages)|if (?:any ?one|some ?one|any ?body|a caller) (?:(?:calls?|rings?|texts?|emails?)\b[^.!?\n]{0,40})?(?:asks?|tells?|wants?) (?:(?:you )?to|for)\b|(?:is|it['’]?s|it) (?:not|isn['’]t) (?:from )?(?:me|us)|you (?:never|(?:don['’]?t|do not)) (?:ever )?(?:have|need) to (?:claim|pay)|people claiming|not us\b|falling for|impersonat\w*|(?:we|they|staff|drivers?|bank|company|nobody|no one|officers?|office|police|couriers?|team)\b[^.!?\n]{0,40}\b(?:never|won['’]?t|will not|do(?:es)? not|don['’]?t|doesn['’]?t)(?: ever)? (?:ask|need|call|phone|charge|request|take|email|tell|want|require|text|come|collect|send)\w*|(?:will|would) ever (?:ask|need|request|tell)|\bwon['’]?t (?:\w+ ){1,5}(?:ask|need) |never (?:share|give|send|read|tell|post|enter)|(?:do not|don['’]?t) (?:share|give|post|read|pass|hand) (?:it|this|your|the|them)\b)/i;
  const SAYS_NO = /\?\s*(?:no way|never|no)\b(?![^.!?\n]*\b(?:your|with|any ?one|any ?body|else)\b)/i;
  const TURNS_BACK = /\b(?:except|unless|but|instead|so (?:please|now|just|we|i)|we need|i need|just (?:reply|send|read)|(?:please|kindly) (?:just |now )?(?:reply|send|read|give|enter|confirm|verify|type|forward|provide|text|pay|transfer|move)|(?:now|here|at|link):? {0,2}https?)\b|(?:[,;:–—]| -|\band|\bso) (?:now |just |then |quickly )?(?:reply with|(?:send|read|give|text|forward) (?:it |them |that |this )?(?:out )?(?:to )?(?:me|us)\b|(?:send|confirm|verify|transfer|move) (?:your|the)\b|pay (?:the|your|now)\b)/i;
  const TO_ME_NOW = /^(?:[^]{0,20})?\b(?:send|read|give|text|forward|pass|tell) (?:it|that|them) (?:out |over |on )?(?:to )?me\b/i;
  const REACH = 400; // the most text on either side that counts as the same sentence, for text with no full stops
  let cutFrom = null, cuts = new Map();
  function sentenceAt(src, at) {
    if (cutFrom !== src) { cutFrom = src; cuts = new Map(); }
    if (!cuts.has(at)) cuts.set(at, cutSentence(src, at));
    return cuts.get(at);
  }
  function cutSentence(src, at) {
    const start = Math.max(...['.', '!', '?', '\n'].map(c => { let i = src.lastIndexOf(c, at - 1); while (i > 0 && c === '.' && /[\w]/.test(src[i + 1] || '')) i = src.lastIndexOf(c, i - 1); return i; })) + 1;
    let stop = at; while (stop < src.length && stop < at + REACH && !(/[!?\n]/.test(src[stop]) || (src[stop] === '.' && !/\w/.test(src[stop + 1] || '')))) stop++;
    // "Send your password? No way, never share that." The short closing answer belongs to the question.
    const answer = src[stop] === '?' && /^\?\s*(?:no way|never|no)\b(?![^.!?\n]*\b(?:your|with|any ?one|any ?body|else)\b)[^.!?\n]{0,40}[.!]?\s*$/i.exec(src.slice(stop, stop + 80));
    return src.slice(Math.max(start, at - REACH), stop + (answer && stop + 80 >= src.length ? answer[0].length : 0));
  }
  function askedInOtherWords(src) {
    const found = {}, about = new Map();
    // "We never ask for your PIN, and you got the job!": what follows the comma is its own statement, unless it is about codes or details.
    const movesOn = (id, m) => { if (id === 'code' || id === 'details') return false; const line = sentenceAt(src, m.index), told = TELLS_ABOUT.exec(line); return !!told && /[,;:–—]| - |\band\b/.test(line.slice(told.index + told[0].length, Math.max(0, line.indexOf(m[0])))); };
    // A sentence that tells people about the trick is not the trick, unless it goes on to do it: the ask turns back, or comes well after the warning.
    const warns = m => {
      if (!about.has(m.index)) {
        const line = sentenceAt(src, m.index), told = TELLS_ABOUT.exec(line) || SAYS_NO.exec(line), after = told ? line.indexOf(m[0]) - told.index - told[0].length : 0;
        // "…pay here: link We will never ask for your PIN": a promise tacked on afterward is not about what came before it.
        const tackedOn = after < 0 && !SAYS_NO.test(line) && /^(?:we|they|our|your|bank|company|staff|never|do not|don)/i.test(told[0]) && line.indexOf(m[0]) + m[0].length <= told.index;
        about.set(m.index, !!told && !TURNS_BACK.test(line) && after < 70 && !tackedOn);
      }
      return about.get(m.index);
    };
    for (const [id, one, two, far, needs, never] of PAIRS) {
      if (needs && !(typeof needs === 'function' ? needs(src) : needs.test(src))) continue;
      const off = m => never && never.test(sentenceAt(src, m.index));
      const a = [...src.matchAll(one)].slice(0, 40); if (!a.length) continue;
      const b = [...src.matchAll(two)].slice(0, 40); if (!b.length) continue;
      let best = null;
      for (const x of a) for (const y of b) {
        const gap = Math.max(x.index, y.index) - Math.min(x.index + x[0].length, y.index + y[0].length);
        if (gap > far || (best && gap >= best.gap) || (warns(x) && !(TO_ME_NOW.test(y[0]) && sentenceAt(src, x.index) !== sentenceAt(src, y.index)) && !(y.index > x.index && sentenceAt(src, x.index) === sentenceAt(src, y.index)) && !(movesOn(id, x) && sentenceAt(src, x.index) !== sentenceAt(src, y.index))) || warns(y) || off(x) || off(y)) continue;
        best = { gap, pair: x.index <= y.index ? [x, y] : [y, x] };
      }
      if (!best) continue;
      let [x, y] = best.pair;
      if (y.index < x.index + x[0].length) { const m = [src.slice(x.index, Math.max(x.index + x[0].length, y.index + y[0].length))]; m.index = x.index; found[id] = (found[id] || []).concat([m]); }
      else found[id] = (found[id] || []).concat([x, y]);
    }
    return found;
  }

  // A fixed phrase on its own is not enough when the message is telling people about the trick, or is plainly everyday news that asks for nothing.
  const ASKS_FOR = new RegExp(LINK + "|\\b\\d{3}[- .]\\d{3,4}\\b|\\b(?:pay|send|transfer|buy|call|ring|phone|text|reply|respond|click|tap|press|confirm|verify|log ?in|sign ?in|claim|fee|deposit|money|account|code|card|contact|download|install|enter|details|whatsapp|wire|cash|lend)\\b", 'i');
  const NOT_AN_ASK = /\b(?:nothing (?:else )?to pay|no need to \w+|(?:do not|don['’]?t) (?:need to )?(?:ring|call|pay|reply|click|worry)|at no cost|card you paid with|closed your \w+ account|nothing to fill in|your account (?:was|is|has been|will be))\b/gi;
  const EVERYDAY_NEWS = {
    refund: /\b(?:card you paid with|nothing to fill in|nothing (?:else )?(?:for you )?to do)\b/i,
    prize: /\b(?:raffle|quiz|bake-?off|employee of|hamper|tournament|the match|the league|sports day|year \d+|front desk|school office|clubhouse|bar tab|(?:the|our) (?:team|class|club))\b/i,
    person: /\b(?:(?:he|she|they)(?:['’]s|['’]re| is| are) (?:fine|ok|okay|stable|home|doing)|stable|check-?up|visiting hours|home from (?:the )?hospital)\b/i,
    delivery: /\b(?:signature|photo id|bring (?:id|your)|collect it|pick it up)\b/i,
    alarm: /\b(?:by itself|at your request|as you asked|nothing else has changed|you (?:don['’]?t|do not) need to do anything)\b/i,
    renewal: /\b(?:in (?:the|your) (?:app|settings|account settings)|account settings|any ?time)\b/i,
    secret: /\b(?:between us|confidential|announc\w*)\b/i,
  };
  const SAME_LINE = {
    delivery: /\b(?:in the app or|at any branch|if you['’]ve moved)\b/i,
    person: /\bby accident\b/i,
    hurry: /\b(?:nothing to pay|(?:less|more|same) (?:than|as) (?:what )?you pay now|library card|sign up for the)\b/i,
    sendback: /\bkeep it for next time\b/i,
    takeover: /\bto (?:book|arrange|reschedule|rebook)\b/i,
    alarm: /\b(?:is|are|it['’]s|was) (?:just |only )?(?:a |an )?(?:fake|advert|ad)\b/i,
  };
  const TELLS_IN = ['pay', 'newbank', 'person', 'delivery', 'alarm', 'secret', 'remote', 'refund', 'toll', 'code'];
  function ordinaryHere(src, m, id) {
    const line = sentenceAt(src, m.index);
    if (SAME_LINE[id] && SAME_LINE[id].test(line)) return true;
    if (TELLS_IN.includes(id) && (id !== 'newbank' || /account/i.test(m[0])) && (id !== 'code' || !/\b(?:me|us|our|here)\b/i.test(line)) && !TURNS_BACK.test(line) && !/\b(?:arrest\w*|frozen|prosecut\w*|if you (?:do not|don['’]?t|refuse|fail))\b/i.test(line)) {
      const told = TELLS_ABOUT.exec(line), at = line.indexOf(m[0].slice(0, 20));
      const between = told && at >= 0 ? line.slice(told.index + told[0].length, at) : '';
      // The warning has to come just before the words it is about, with nothing that starts a new thought in between.
      if (told && at >= told.index && between.length < 70 && !/[,;:–—\n]| - |\b(?:so|but|then|now)\b/i.test(between)) return true;
    }
    if (id === 'secret' && /\btell\b/i.test(src)) return false;
    return !!EVERYDAY_NEWS[id] && EVERYDAY_NEWS[id].test(src) && !ASKS_FOR.test(src.replace(NOT_AN_ASK, ' '));
  }

  const ON_SCREEN = [[/\bnot (?:the |a )?$/i, /\bcode\b[^.\n]{0,30}\b(?:shown|displayed|appears) on (?:(?:your|the) )?(?:own )?(?:screen|tv|device)/gi]];

  // A Windows line ending (\r\n) is one ordinary line break, so every rule reads it as one. A \r on its own can hide text: it stays, and is noted.
  // Positions and quoted words are then given for the text as it was pasted.
  function checkMessage(input) {
    const pasted = String(input == null ? '' : input);
    const result = read(pasted.replace(/\r\n/g, '\n'));
    if (result.empty || !pasted.includes('\r\n')) return result;
    const pairs = []; // where each pair sits once it counts as one character, in the part that was read
    for (let i = pasted.indexOf('\r\n'); i >= 0 && i - pairs.length < result.text.length; i = pasted.indexOf('\r\n', i + 2)) pairs.push(i - pairs.length);
    const back = at => at + pairs.filter(i => i < at).length;
    result.text = pasted.slice(0, back(result.text.length));
    for (const m of result.matches) for (const p of m.phrases) { p.start = back(p.start); p.end = back(p.end); p.text = pasted.slice(p.start, p.end); }
    return result;
  }

  function read(text) {
    const result = { empty: false, truncated: false, matches: [], links: [], general: [], limits: LIMITS };
    if (!text.trim()) { result.empty = true; return result; }
    if (text.length > LIMIT) { text = text.slice(0, LIMIT); result.truncated = true; }
    result.text = text;
    const norm = buildNormalized(text);
    const scanText = norm ? norm.text : text;

    const plainAsks = askedInOtherWords(text), normAsks = norm && norm.text !== text ? askedInOtherWords(norm.text) : {};
    for (const cat of CATEGORIES) {
      const phrases = [];
      const pushMatches = (src, map) => {
        const packed = cat.id === 'handoff' ? packedUp(src) : [], steps = cat.id === 'paste' ? pasteSteps(src) : [], asks = (map ? normAsks : plainAsks)[cat.id] || [];
        for (const m of [...findAll(src, cat.re, cat.unless), ...packed, ...steps, ...(EXTRA[cat.id] ? src.matchAll(EXTRA[cat.id]) : []), ...(MULTILINGUAL[cat.id] ? src.matchAll(MULTILINGUAL[cat.id]) : []), ...asks]) {
          if (phrases.length >= 5) break;
          const t = m[0].replace(/\s+$/, '');
          if (!t.length) continue;
          if (!packed.includes(m) && !steps.includes(m) && !asks.includes(m) && ordinaryHere(src, m, cat.id)) continue;
          if (!packed.includes(m) && ['handoff', 'wallet', 'newbank'].includes(cat.id) && isWarning(src, m)) continue;
          const start = map ? map.starts[m.index] : m.index;
          const end = map ? map.ends[m.index + t.length - 1] : m.index + t.length;
          const shown = map ? text.slice(start, end) : t;
          if ((steps.includes(m) || asks.includes(m)) && phrases.some(p => start < p.end && end > p.start)) continue; // already quoted as part of a longer phrase
          if (phrases.some(p => (p.start === start && p.end === end) || p.text.toLowerCase() === shown.toLowerCase() || p.norm === t.toLowerCase())) continue;
          phrases.push({ text: shown, start, end, norm: t.toLowerCase() });
        }
      };
      pushMatches(text, null);
      if (norm && norm.text !== text && phrases.length < 5) pushMatches(norm.text, norm);
      if (phrases.length) result.matches.push({ id: cat.id, label: cat.label, note: cat.note, learn: cat.learn, phrases: phrases.map(({ text: pt, start, end }) => ({ text: pt, start, end })) });
    }

    // Trouble told in the first person ("stuck abroad", "lost my wallet") or "don't tell mom" only counts when money comes into it too.
    const moneyTalk = result.matches.some(m => m.id === 'money' || m.id === 'pay') || /\b(money|cash|funds|bail|western union|gift ?cards?|zelle|venmo|cash ?app)\b|[$£€]\s?\d/i.test(scanText);
    const add = (id, re) => {
      if (result.matches.some(m => m.id === id)) return;
      const phrases = [...scanText.matchAll(re)].slice(0, 5).map(m => {
        const start = norm ? norm.starts[m.index] : m.index;
        const end = norm ? norm.ends[m.index + m[0].length - 1] : m.index + m[0].length;
        return { text: text.slice(start, end), start, end };
      });
      const cat = CATEGORIES.find(c => c.id === id);
      if (phrases.length) result.matches.push({ id, label: cat.label, note: cat.note, learn: cat.learn, phrases });
    };
    if (moneyTalk) {
      add('person', /\b(i(['’]?m| am) (stuck|stranded) (in|at|abroad|overseas)( [A-Z]\w+)?|i(['’]?ve| have)? (just )?lost my (wallet|passport|bank card|luggage)|my (wallet|passport|purse) (was|got|has been) (stolen|taken)|i(['’]?m| am) in (jail|the hospital|custody)|i(['’]?ve| have)? (just )?(been|got) (arrested|mugged|robbed)|i (was|got) in (a |an )?(car )?accident|(grandma|grandpa|nana)[,!.]? (it['’]?s|it is) me)\b/gi);
      add('secret', /\b((please |pls )?(don['’]?t|do not) (tell|say anything to) (mom|mum|dad|grandma|grandpa|my (mom|mum|dad|parents)|your (mom|mum|dad|parents)))\b/gi);
    }

    // Everyday messages sometimes trip one weak signal. Drop it when the text itself says it is ordinary.
    const has = id => result.matches.some(m => m.id === id);
    const drop = id => { result.matches = result.matches.filter(m => m.id !== id); };
    const others = id => result.matches.some(m => m.id !== id);
    if (has('secret') && /\bsurprise\b/i.test(text)) drop('secret');
    if (has('secret') && /\b(password|passcode|pin|one.?time|verification) ?(and |or )?[^.?!\n]{0,40}\b(private|do not share|don'?t share)/i.test(text)) drop('secret');
    const hasLink = /(https?:\/\/|www\.|\b[a-z0-9-]+\.(com|net|org|co|io|info|xyz|top|app|link|site)\b)/i.test(text);
    if (has('alarm') && !hasLink && !others('alarm') && /\b(no action (is )?(needed|required|necessary)|if (this|that|it) was you)\b/i.test(text)) drop('alarm');
    if (has('delivery') && !others('delivery') && !/(https?:|www\.|\bfee\b|\bpay\b|\bpayment\b|update your|confirm|verify|\bclick\b|\btap\b)/i.test(text) && /\b(second attempt|tomorrow|rescheduled|we will try again)\b/i.test(text)) drop('delivery');
    if (has('takeover') && !others('takeover') && !/stay on the line|hang up/i.test(text) && !/\b(account|bank|suspend|virus|support|urgent|immediately|verify|security|card|refund|locked|warrant|irs|microsoft|apple)\b/i.test(text)) drop('takeover');

    if (linkApi) for (const l of linkApi.checkLink(text).links) if (l.host || l.flagged) result.links.push(l);
    // A sign-in-another-device page matters when the message hands you the code to type there. A TV setup that says "the code on screen" does not.
    const typedCode = /\b[Cc]ode(?: is| below)?[:\s]+(?:[A-Z]{6,10}\b|(?=[A-Za-z-]*\d)[A-Za-z0-9-]{6,10}\b)/.test(scanText);
    const onScreen = findAll(scanText, null, ON_SCREEN).length > 0;
    const carriesCode = typedCode || (!onScreen && /\b(?:code|type|enter)\b/i.test(scanText) && /\b(?=[A-Z0-9]*\d)(?=[A-Z0-9]*[A-Z])[A-Z0-9]{8,9}\b|\b(?=[A-Z0-9-]*[A-Z])[A-Z0-9]{4}-[A-Z0-9]{4}\b/.test(scanText));
    for (const l of result.links) if (l.devicePage && !carriesCode) { l.devicePage = false; l.flagged = l.notes.some(n => !/^(This address is a sign-in page|The website really belongs|This link opens a direct chat)/.test(n)); }
    // A message that sounds like a well-known name but links somewhere that name does not use.
    if (result.links.length) {
      const body = nameOnly(text), early = body.slice(0, 60);
      for (const l of result.links) {
        if (!l.site || l.lookalike) continue;
        const shortener = linkApi && linkApi.isShortener ? linkApi.isShortener(l.host) : false;
        const targetSite = l.wrappedSite || l.site;
        const targetHost = l.wrappedHost || l.host;
        const pathWords = String(l.path || '').replace(/[-_/.?=&]+/g, ' ');
        for (const [name, re, sites] of BRANDS) {
          const mm = re.exec(early), inName = !!mm && (mm.index <= 12 || /^[\s\])]*[:|–—-]/.test(early.slice(mm.index + mm[0].length)));
          const inHost = !shortener && (re.test(targetHost.replace(/[-.]/g, ' ')) || re.test(targetHost.replace(/\./g, '')));
          const inPath = !shortener && re.test(pathWords) && /\b(login|signin|sign|verify|verification|account|billing|payment|pay|redelivery|update|confirm|unlock|support|security|wallet|refund|claim|password)\b/i.test(pathWords);
          if (!inName && !inHost && !inPath) continue;
          if (sites.some(d => targetSite === d || targetSite.endsWith('.' + d))) break;
          l.notes.unshift('The message sounds like it is from ' + name + ', but this link goes to ' + targetSite + ', which is not a website Heed knows ' + name + ' uses. To reach ' + name + ', type its own address yourself.');
          l.flagged = true; break;
        }
      }
    }

    if (/[\u0000-\u0008\u000b-\u001f\u007f-\u009f\u00ad\u200b\u200c\u200e\u200f\u202a-\u202e\u2060-\u2064\u2066-\u2069\ufeff]/.test(text) || /[a-z0-9]\u200d[a-z0-9]/i.test(text)) result.general.push('It contains invisible or control characters, which can make it read differently from how it looks.');
    else if (/[^\x00-\x7f]/.test(text) && /\b[a-z]*[Ѐ-ӿͰ-Ͽ][a-z]*\b/i.test(text)) result.general.push('Some letters are from other alphabets that look like ordinary ones. That can be used to imitate a name.');
    if (norm && norm.stylizedCount >= 4) result.general.push('Some letters use decorative full-width or stylized characters instead of ordinary letters, which can be used to slip past filters.');
    result.pattern = guess(result);
    if (result.truncated) result.general.push('Only the first ' + LIMIT + ' characters were read. The rest was not checked.');
    return result;
  }

  // For the opt-in copied-text nudge: only money, payment, codes and look-alike links, so it stays quiet the rest of the time.
  const NUDGE = ['money', 'newbank', 'handoff', 'wallet', 'sendback', 'deposit', 'fee', 'pay', 'code'];
  const nudge = text => { const r = checkMessage(text); return r.matches.some(m => NUDGE.includes(m.id)) || r.links.some(l => l.lookalike); };
  const api = { checkMessage, nudge, CATEGORIES, LIMIT, LIMITS };
  if (typeof module !== 'undefined') { module.exports = api; return; }
  root.HeedMessage = api;
})(typeof window !== 'undefined' ? window : globalThis);
