// "Check before you paste": describes a pasted Terminal command in plain words.
// It only reads the text. Nothing is run, sent or saved, and it never judges
// a command to be all right to run.
(function (root) {
  'use strict';

  const LIMIT = 5000, MAX_DEPTH = 4, MAX_STEPS = 40;
  const LIMITS = 'This describes the text. It cannot tell you whether a command is safe or harmful, and it gives no guarantee either way. Finding nothing does not mean it is safe to run, and finding something does not prove it is harmful. If a web page, pop-up, message or caller told you to paste this, don’t run it. Close the page and ask someone you trust.';

  const SHELLS = new Set(['sh', 'bash', 'zsh', 'dash', 'ksh', 'csh', 'tcsh', 'fish']);
  const SCRIPTERS = new Set(['python', 'python3', 'perl', 'ruby', 'node', 'osascript', 'php', 'swift']);
  const DOWNLOADERS = new Set(['curl', 'wget']);

  // One plain sentence for commands whose arguments need no special reading.
  const SIMPLE = {
    ls: 'Lists the files in a folder.', pwd: 'Shows which folder you are in.', cd: 'Moves to another folder.',
    echo: 'Prints text.', printf: 'Prints text.', cat: 'Reads files and prints what is in them.', head: 'Shows the start of a file or of incoming text.', tail: 'Shows the end of a file or of incoming text.',
    less: 'Shows text a screen at a time.', more: 'Shows text a screen at a time.', grep: 'Searches for matching text.', find: 'Searches for files.', wc: 'Counts lines, words or characters.', sort: 'Puts lines in order.', uniq: 'Drops repeated lines.', cut: 'Keeps part of each line.', tr: 'Swaps characters in incoming text.', sed: 'Edits text as it passes through, and can change files.', awk: 'Processes text with a small program, which can also run other commands.',
    date: 'Shows the date and time.', whoami: 'Shows your account name.', id: 'Shows your account and group numbers.', uptime: 'Shows how long the computer has been on.', hostname: 'Shows or sets the computer’s name.', uname: 'Shows basic information about the system.', sw_vers: 'Shows your macOS version.', which: 'Shows where a command is installed.', man: 'Opens a command’s manual page.', clear: 'Clears the Terminal window.', true: 'Does nothing.', sleep: 'Waits for a moment.', exit: 'Ends the Terminal session or script.',
    df: 'Shows free disk space.', du: 'Shows how much space files use.', ps: 'Lists running programs.', top: 'Shows running programs.', file: 'Reports what kind of file something is.', stat: 'Shows details about a file.', diff: 'Compares files.', ping: 'Sends test messages to another computer to see if it answers.', ifconfig: 'Shows or changes network settings.', lsof: 'Lists open files and network connections.', netstat: 'Shows network connections.', dig: 'Looks up a web address.', nslookup: 'Looks up a web address.',
    mkdir: 'Creates a folder.', touch: 'Creates an empty file or updates its date.', cp: 'Copies files, and can replace existing ones.', mv: 'Moves or renames files, and can replace existing ones.', ln: 'Creates a link to a file or folder.', zip: 'Packs files into an archive.', unzip: 'Unpacks files from an archive.', tar: 'Packs or unpacks an archive of files.', shasum: 'Calculates a fingerprint of a file.', md5: 'Calculates a fingerprint of a file.',
    tee: 'Passes incoming text along and also saves a copy to a file.', pbcopy: 'Replaces what is on your clipboard.', pbpaste: 'Reads what is on your clipboard.', screencapture: 'Takes a picture of your screen.', say: 'Speaks text aloud.', caffeinate: 'Keeps the Mac from sleeping.',
    brew: 'Uses Homebrew, a tool that installs, removes or updates software.', npm: 'Uses the npm package tool, which can download and run other people’s code.', npx: 'Downloads and runs a package of other people’s code.', pip: 'Installs Python packages, which can run other people’s code.', pip3: 'Installs Python packages, which can run other people’s code.', git: 'Uses Git to copy or change code folders.', make: 'Runs the build instructions in this folder, which can run other commands.',
    export: 'Sets a value for later commands in this window.', set: 'Changes how this shell behaves.', unset: 'Removes a stored value.', alias: 'Gives a command a new name, which can disguise what a later command does.', read: 'Waits for you to type something and stores it.', test: 'Checks a condition.', '[': 'Checks a condition.', '[[': 'Checks a condition.',
    kill: 'Stops a running program.', killall: 'Stops running programs by name.', pkill: 'Stops running programs by name.', shutdown: 'Shuts down or restarts the computer.', reboot: 'Restarts the computer.',
    ssh: 'Connects to another computer.', scp: 'Copies files between this computer and another one.', sftp: 'Moves files between this computer and another one.', rsync: 'Copies files, possibly to or from another computer.', ftp: 'Moves files between this computer and another one.', nc: 'Opens a raw network connection. It can be used to give another computer control of this one.', ncat: 'Opens a raw network connection. It can be used to give another computer control of this one.', telnet: 'Opens a connection to another computer.',
    softwareupdate: 'Uses Apple’s software update tool.', installer: 'Installs a software package.', hdiutil: 'Opens or changes disk images.', system_profiler: 'Collects details about this Mac.', mdfind: 'Searches your files with Spotlight.', plutil: 'Reads or changes settings files.', diskutil: 'Manages disks. Some options erase them.', dd: 'Copies raw data. Pointed at a disk, it can overwrite everything on it.', mkfs: 'Formats a disk, which erases it.', newfs_apfs: 'Formats a disk, which erases it.', srm: 'Deletes files.', rmdir: 'Removes empty folders.', unlink: 'Deletes a file.',
    tccutil: 'Resets privacy permissions for apps.', csrutil: 'Changes System Integrity Protection, one of the Mac’s core protections.', spctl: 'Changes or checks Gatekeeper, which screens apps before they open.', dscl: 'Reads or changes user accounts on this Mac.', passwd: 'Changes an account password.', visudo: 'Changes who may act as administrator.', pmset: 'Changes power and sleep settings.', nvram: 'Changes settings stored in the Mac’s firmware.', scutil: 'Reads or changes system network and name settings.', mount: 'Attaches a disk or network share.', history: 'Shows or clears the list of commands you have typed.',
  };

  const KEYWORDS = new Set(['if', 'then', 'else', 'elif', 'fi', 'for', 'while', 'until', 'do', 'done', 'case', 'esac', 'in', 'function', '!', '{', '}']);

  const CLOSERS = new Set(['fi', 'done', 'esac', 'then', 'else', 'do', '{', '}']);

  const SENSITIVE = [
    [/keychain/i, 'It mentions the Keychain, where passwords are stored.'],
    [/\.ssh\b|id_rsa|id_ed25519|authorized_keys/i, 'It mentions SSH keys, which unlock access to computers and services.'],
    [/login data|cookies|(chrome|firefox|brave|safari)[^\n]{0,40}(profile|default)/i, 'It mentions browser data, which can include saved logins.'],
    [/wallet|metamask|exodus|electrum|ledger live/i, 'It mentions cryptocurrency wallets.'],
    [/LaunchAgents|LaunchDaemons|crontab|login ?items|\.(zshrc|zprofile|bashrc|bash_profile|zshenv)\b/i, 'It touches a place used to start things automatically, so something may keep running after a restart.'],
  ];

  // ---- reading the text ----

  // Returns the text inside a "(...)" that starts at `from`, and where it ends.
  function balanced(s, from) {
    let depth = 1, quote = '';
    for (let i = from; i < s.length; i++) {
      const c = s[i];
      if (c === '\\' && quote !== "'") { i++; continue; }
      if (quote) { if (c === quote) quote = ''; continue; }
      if (c === '"' || c === "'") quote = c;
      else if (c === '(') depth++;
      else if (c === ')' && --depth === 0) return { inner: s.slice(from, i), end: i };
    }
    return { inner: s.slice(from), end: s.length, open: true };
  }

  const ansi = text => text.replace(/\\x([0-9a-fA-F]{1,2})|\\([0-7]{1,3})|\\(.)/g, (m, hex, oct, other) =>
    hex ? String.fromCharCode(parseInt(hex, 16)) : oct ? String.fromCharCode(parseInt(oct, 8)) : ({ n: '\n', t: '\t' }[other] || other));

  function parse(s) {
    const steps = [], flags = new Set(), comments = [];
    let step, word, from = 0, pipe = null, redirect = '', heredocs = [];
    const newStep = () => { step = { words: [], redirects: [], from: pipe, text: '' }; pipe = null; };
    const w = () => word || (word = { v: '', subs: [], quoted: false, built: false });
    function endWord() {
      if (!word) return;
      if (redirect) {
        if (redirect === '<<' || redirect === '<<-') heredocs.push({ step, end: word.v });
        step.redirects.push({ op: redirect, word }); redirect = '';
      } else if (step.words.length || word.quoted || (word.v !== '{' && word.v !== '}')) step.words.push(word);
      word = null;
    }
    function endStep(at, op) {
      endWord(); redirect = '';
      const done = step;
      done.text = s.slice(from, at).trim();
      from = at + op.length;
      const piped = op === '|' || op === '|&';
      const empty = !done.redirects.length && done.words.every(w => CLOSERS.has(w.v));
      if (!empty) { steps.push(done); if (piped) pipe = done; }
      // A "|" after a closing bracket carries on from the last step inside it.
      else pipe = done.from || (piped ? steps[steps.length - 1] || null : null);
      newStep();
    }
    // Reads $(...), `...` or <(...) and remembers what is inside it.
    function substitution(i, open) {
      let inner, end, unclosed;
      if (open === '`') {
        end = s.indexOf('`', i + 1); unclosed = end < 0; if (unclosed) end = s.length; inner = s.slice(i + 1, end);
      } else ({ inner, end, open: unclosed } = balanced(s, i + 2));
      if (unclosed) flags.add('unclosed');
      w().subs.push(inner); w().built = true; w().v += '$(…)';
      return end;
    }
    newStep();
    for (let i = 0; i < s.length; i++) {
      const c = s[i], n = s[i + 1];
      if (c === '\\') {
        if (n === '\n') { i++; continue; }
        if (n === undefined) continue;
        if (/[a-z]/i.test(n)) flags.add('disguised');
        w().v += n; w().quoted = true; i++;
      } else if (c === "'" || (c === '$' && n === "'")) {
        const start = c === '$' ? i + 2 : i + 1;
        let end = s.indexOf("'", start);
        if (end < 0) { end = s.length; flags.add('unclosed'); }
        let text = s.slice(start, end);
        if (c === '$') { text = ansi(text); flags.add('disguised'); }
        if (word && word.v && (!text || /^[a-z]+$/i.test(text)) && !step.words.length) flags.add('disguised');
        w().v += text; w().quoted = true; i = end;
      } else if (c === '"') {
        const mark = w().v;
        let j = i + 1, text = '';
        for (; j < s.length && s[j] !== '"'; j++) {
          if (s[j] === '\\' && j + 1 < s.length) { if (!/["\\$`\n]/.test(s[j + 1])) text += '\\'; text += s[++j]; if (text.endsWith('\n')) text = text.slice(0, -1); }
          else if (s[j] === '`' || (s[j] === '$' && s[j + 1] === '(')) { w().v += text; text = ''; j = substitution(j, s[j] === '`' ? '`' : '$('); }
          else { if (s[j] === '$' && /[a-z_{]/i.test(s[j + 1] || '')) w().built = true; text += s[j]; }
        }
        if (j >= s.length) flags.add('unclosed');
        if (mark && (j === i + 1 || /^[a-z]+$/i.test(text)) && !step.words.length) flags.add('disguised');
        w().v += text; w().quoted = true; i = j;
      } else if (c === '`') i = substitution(i, '`');
      else if (c === '$' && n === '(') i = substitution(i, '$(');
      else if ((c === '<' || c === '>') && n === '(') i = substitution(i, '<(');
      else if (c === '$') {
        const ifs = /^\$(\{IFS[^}]*\}|IFS)/.exec(s.slice(i, i + 20));
        if (ifs) { flags.add('disguised'); endWord(); i += ifs[0].length - 1; }
        else { w().v += c; if (/[a-z_{0-9]/i.test(n || '')) w().built = true; }
      } else if (c === ' ' || c === '\t' || c === '\r') endWord();
      else if (c === '#' && !word) {
        // Pasted into the Mac's default Terminal (zsh), # does not start a comment:
        // everything after it can still run. Note it, then keep reading the rest as commands.
        let end = s.indexOf('\n', i);
        if (end < 0) end = s.length;
        comments.push(s.slice(i + 1, end).trim());
        w().v += c;
      } else if (c === '>' || c === '<' || (c === '&' && n === '>')) {
        if (word && /^\d$/.test(word.v)) word = null; else endWord();
        const op = /^(&>>|&>|<<<|<<-?|>>|>&|<&|>\||>|<)/.exec(s.slice(i, i + 3))[0];
        i += op.length - 1;
        if (op === '>&' && /[\d-]/.test(s[i + 1] || '')) { i++; continue; }
        redirect = op;
      } else if (c === '\n' || c === ';' || c === '&' || c === '|' || c === '(' || c === ')') {
        const op = (c === '|' && (n === '|' || n === '&')) || (c === '&' && n === '&') ? c + n : c;
        if (op === '&') step.background = true;
        endStep(i, op); i += op.length - 1;
        // The lines after "<<END", up to END, are text handed to that command.
        if (c === '\n' && heredocs.length) {
          for (const doc of heredocs) {
            const lines = [];
            while (i + 1 < s.length) {
              let end = s.indexOf('\n', i + 1);
              if (end < 0) end = s.length;
              const line = s.slice(i + 1, end);
              i = end;
              if (line.trim() === doc.end) break;
              lines.push(line);
            }
            doc.step.body = lines.join('\n');
          }
          heredocs = []; from = i + 1;
        }
      } else w().v += c;
    }
    endStep(s.length, '');
    return { steps, flags, comments };
  }

  // ---- describing what was read ----

  const base = path => path.slice(path.lastIndexOf('/') + 1);
  const options = args => args.filter(a => a.v.startsWith('-') && a.v.length > 1).map(a => a.v);
  const operands = args => args.filter(a => !a.v.startsWith('-') || a.v === '-');
  const short = (list, letter) => list.some(o => /^-[a-z0-9]+$/i.test(o) && o.includes(letter));
  const clip = (text, size) => text.length > size ? text.slice(0, size) + '…' : text;

  function decode(text) {
    if (!/^[A-Za-z0-9+/\s]{8,}={0,2}\s*$/.test(text)) return '';
    try {
      const out = root.atob(text.replace(/\s+/g, ''));
      return /^[\x09\x0a\x0d\x20-\x7e]+$/.test(out) ? out : '';
    } catch (e) { return ''; }
  }

  // Strips "sudo", "nohup" and similar words that sit in front of the real command.
  function unwrap(words, notes, report) {
    let i = 0, name = '';
    for (; i < words.length; i++) {
      const v = words[i].v, b = base(v);
      if (/^[A-Za-z_]\w*\+?=/.test(v)) { notes.push('Stores a value named ' + v.split(/\+?=/)[0] + ' for this command or later ones.'); continue; }
      if (KEYWORDS.has(v)) continue;
      const wrapper = b === 'sudo' || b === 'doas' ? 'admin' : b === 'su' ? 'admin' : b === 'nohup' || b === 'disown' || b === 'setsid' ? 'keep' : b === 'xargs' ? 'xargs' : ['env', 'command', 'exec', 'time', 'nice', 'builtin', 'noglob', 'caffeinate', 'timeout'].includes(b) ? 'plain' : '';
      if (!wrapper || i === words.length - 1) { name = v; break; }
      if (wrapper === 'admin') { notes.push('Runs with administrator power, which can change anything on the computer. It may ask for your password.'); report('It asks for administrator power.'); }
      if (wrapper === 'keep') notes.push('Keeps running even after you close the window.');
      if (wrapper === 'xargs') notes.push('Hands the incoming text to the next command.');
      while (i + 1 < words.length && words[i + 1].v.startsWith('-')) {
        const option = words[++i].v;
        if (/^-[ugnIP]$/.test(option) && i + 1 < words.length - 1) i++;
      }
      if (b === 'timeout' && i + 2 < words.length && /^[\d.]+[smhd]?$/.test(words[i + 1].v)) i++;
    }
    return { word: words[i], name, args: words.slice(i + 1) };
  }

  function explain(input) {
    const all = String(input == null ? '' : input);
    const text = all.slice(0, LIMIT).replace(/\r\n?/g, '\n').trim();
    const result = { empty: !text, truncated: all.length > LIMIT, warnings: [], steps: [], limits: LIMITS };
    if (!text) return result;
    const warnings = new Set(), seen = { downloaded: false };
    const report = message => warnings.add(message);

    const RUN_DOWNLOAD = 'It downloads something from the internet and runs it. What runs is whatever that address sends at that moment, which this page cannot see.';
    const RUN_HIDDEN = 'It unpacks scrambled text and runs it. Scrambling is a common way to hide what a command does.';
    const HIDES = 'Parts of it are written in a way that hides what will run. Treat that as a strong reason not to run it.';

    function analyse(source, depth, within) {
      if (depth > MAX_DEPTH) { report(HIDES); return; }
      const { steps, flags, comments } = parse(source);
      if (flags.has('disguised')) report(HIDES);
      if (flags.has('unclosed')) report('A quote or bracket is never closed, so I could not read all of it.');
      if (comments.length) report('Text after # may still run. In the Mac’s Terminal, # doesn’t always mark a note, so I read what follows it as part of the command. Notes can also be written to look reassuring.');
      for (const step of steps) {
        if (result.steps.length >= MAX_STEPS) { report('It has more steps than I show here.'); return; }
        describe(step, depth, within);
      }
    }

    // What the earlier parts of a pipeline are doing to the text they pass on.
    function upstream(step) {
      const found = { download: false, decode: false };
      for (let s = step.from, n = 0; s && n < MAX_STEPS; s = s.from, n++) {
        if (s.download) found.download = true;
        if (s.decode) found.decode = true;
      }
      return found;
    }

    function describe(step, depth, within) {
      const notes = [], inner = [];
      const entry = { code: clip(step.text, 200), notes, unknown: false, depth, within: within || '' };
      result.steps.push(entry);
      const { word, name, args } = unwrap(step.words, notes, report);
      const opts = options(args), plain = operands(args);
      // The usual Mac disk ignores capitals, so "CURL" runs curl.
      const cmd = base(name).toLowerCase();
      if (cmd !== base(name) && (Object.prototype.hasOwnProperty.call(SIMPLE, cmd) || SHELLS.has(cmd) || SCRIPTERS.has(cmd) || DOWNLOADERS.has(cmd) || ['rm', 'chmod', 'xattr', 'open', 'security', 'launchctl', 'eval', 'source', 'base64'].includes(cmd))) report('It writes a command name in unusual capital letters. A Mac usually runs it all the same.');
      const downloadsInside = word => word.subs.some(sub => /\b(curl|wget)\b/.test(sub));
      const unknown = message => { entry.unknown = true; notes.push(message); };

      if (!word) { /* only stored values or keywords */ }
      else if (word.subs.length && word.v.startsWith('$(…)')) {
        unknown('The command to run is produced while it runs, so I can’t tell what it is.');
        report(downloadsInside(word) ? RUN_DOWNLOAD : HIDES);
      } else if (word.built) {
        unknown('The name of this command is assembled while it runs, so I can’t tell what it is.'); report(HIDES);
      } else if (/^(\.\/|\.\.\/|~\/|\/(tmp|private|var|Users|Volumes|Library\/(?!Apple))|[^/]+\/)/.test(name) && !/^\/(usr|bin|sbin|opt)\//.test(name)) {
        unknown('Runs a program file at ' + clip(name, 120) + '. I can’t see what is inside it.');
        if (seen.downloaded) report(RUN_DOWNLOAD);
      } else if (DOWNLOADERS.has(cmd)) {
        const sends = opts.some(o => /^(-d|-F|-T|--data|--form|--upload-file|--post-data|--post-file)/.test(o)) || opts.some(o => /^-[a-zA-Z]*[dFT]$/.test(o));
        notes.push(sends ? 'Contacts an internet address and sends information or files to it.' : 'Downloads from an internet address.');
        if (sends) report('It can send information from this computer to the internet.');
        if (short(opts, 'k') && cmd === 'curl' || opts.includes('--insecure') || opts.includes('--no-check-certificate')) notes.push('Skips the check that the other server is who it claims to be.');
        const toScreen = args.some((a, i) => /^-[a-zA-Z]*[oO]-$/.test(a.v) || /^(-[a-zA-Z]*[oO]|--output|--output-document)$/.test(a.v) && args[i + 1] && args[i + 1].v === '-') || opts.includes('--output-document=-');
        const toFile = step.redirects.some(r => r.op.includes('>') && r.word.v !== '/dev/null');
        const saves = toFile || !toScreen && ((cmd === 'curl' && (short(opts, 'o') || short(opts, 'O') || opts.includes('--output') || opts.includes('--remote-name'))) || cmd === 'wget');
        if (saves) notes.push('Saves what it downloads to a file.');
        step.download = true; seen.downloaded = true;
      } else if (SHELLS.has(cmd) || cmd === 'eval' || cmd === 'source' || cmd === '.') {
        const at = args.findIndex(a => /^-[a-z]*c$/.test(a.v));
        const code = cmd === 'eval' ? args : at >= 0 ? args.slice(at + 1, at + 2) : [];
        const feed = upstream(step), here = step.redirects.find(r => r.op === '<<<');
        const given = step.body || step.from && step.from.body;
        if (given && !code.length) inner.push([given, 'Inside the block of text']);
        // "echo some words | sh" hands those words to the shell.
        const printed = !code.length && !plain.some(a => a.v !== '-') && step.from;
        if (printed && /^(echo|printf)$/.test(printed.words[0] && printed.words[0].v) && !printed.from) inner.push([operands(printed.words.slice(1)).map(a => a.v).join(' '), 'Inside the printed text']);
        if (args.concat(step.redirects.map(r => r.word)).some(w => w.subs.some(sub => /\b(base64|xxd|openssl)\b/.test(sub)))) report(RUN_HIDDEN);
        const subs = args.concat(step.redirects.map(r => r.word)).some(downloadsInside);
        if (subs) { notes.push('Runs, as instructions, what another part of this line downloads.'); report(RUN_DOWNLOAD); }
        if (code.length) {
          notes.push('Runs the text that follows as shell instructions.');
          const source = code.map(a => a.v).join(' ');
          if (code.some(a => a.built) && seen.downloaded) report(RUN_DOWNLOAD);
          else if (!subs && code.some(a => /^\$(\(…\)|\{?\w+\}?)/.test(a.v))) { entry.unknown = true; report('It runs, as instructions, text this page cannot see, such as what is on your clipboard or in a file.'); }
          if (source && source !== '$(…)') inner.push([source, 'Inside that text']);
        } else if (step.from && !plain.some(a => a.v !== '-')) {
          notes.push('Runs whatever the step before it sends, as instructions.');
          report(feed.download ? RUN_DOWNLOAD : feed.decode ? RUN_HIDDEN : 'It runs text produced by an earlier step as instructions.');
        } else if (here) {
          notes.push('Runs the text that follows <<< as instructions.'); inner.push([here.word.v, 'Inside that text']);
        } else if (!subs && plain.length) {
          notes.push('Runs the instructions in a file: ' + clip(plain[0].v, 120) + '. I can’t see what is inside it.');
          entry.unknown = true;
          if (seen.downloaded) report(RUN_DOWNLOAD);
        } else if (step.body) notes.push('Runs the block of text that follows as instructions.');
        else if (!subs) notes.push('Starts a new shell.');
      } else if (cmd === 'osascript') {
        const code = args.map(a => a.v).join(' '), feed = upstream(step);
        notes.push('Runs AppleScript, which can control apps and show pop-ups.');
        if (/display (dialog|alert)/i.test(code)) notes.push('Shows a pop-up window with a message of its choosing.');
        if (/hidden answer|password/i.test(code)) { notes.push('The pop-up or script asks for something hidden, such as your password.'); report('It can ask for your password in a pop-up. A pop-up made this way is not from Apple.'); }
        if (/administrator privileges/i.test(code)) report('It asks for administrator power.');
        const shell = /do shell script\s+"((?:\\.|[^"\\])*)"/i.exec(code);
        if (shell) inner.push([shell[1].replace(/\\(["\\])/g, '$1'), 'Inside the AppleScript']);
        else if (step.from && !plain.length) report(feed.download ? RUN_DOWNLOAD : feed.decode ? RUN_HIDDEN : 'It runs text produced by an earlier step as instructions.');
      } else if (SCRIPTERS.has(cmd.replace(/[\d.]+$/, '')) || SCRIPTERS.has(cmd)) {
        const feed = upstream(step);
        if (opts.some(o => /^-[ce]$/.test(o))) unknown('Runs a small ' + cmd + ' program written inside the command. I can’t read what that program does.');
        else if (step.redirects.some(r => r.op === '<<<')) unknown('Runs the text that follows <<< as a ' + cmd + ' program. I can’t read what that program does.');
        else if (step.body && !plain.some(a => a.v !== '-')) unknown('Runs the block of text that follows as a ' + cmd + ' program. I can’t read what that program does.');
        else if (step.from && !plain.some(a => a.v !== '-')) {
          unknown('Runs whatever the step before it sends, as a ' + cmd + ' program.');
          report(feed.download ? RUN_DOWNLOAD : feed.decode ? RUN_HIDDEN : 'It runs text produced by an earlier step as instructions.');
        } else if (plain.some(a => a.v !== '-')) { unknown('Runs a ' + cmd + ' program file: ' + clip(plain.find(a => a.v !== '-').v, 120) + '. I can’t see what is inside it.'); if (seen.downloaded) report(RUN_DOWNLOAD); }
        else notes.push('Starts ' + cmd + '.');
        if (args.some(downloadsInside)) report(RUN_DOWNLOAD);
        if (opts.some(o => /^-[ce]$/.test(o)) && /urllib|requests|socket|https?:\/\//.test(args.map(a => a.v).join(' '))) { notes.push('That program appears to use the network.'); seen.downloaded = true; }
      } else if (cmd === 'base64' || cmd === 'xxd' || cmd === 'openssl' || cmd === 'uudecode' || cmd === 'gunzip') {
        const undoes = cmd === 'gunzip' || cmd === 'uudecode' || opts.some(o => o === '--decode' || /^-[a-zA-Z]*[dDr]/.test(o));
        notes.push(undoes ? 'Unpacks scrambled or packed text back into its original form.' : cmd === 'openssl' ? 'Uses an encryption tool.' : 'Packs text or files into another form.');
        if (undoes) step.decode = true;
        const here = step.redirects.find(r => r.op === '<<<');
        const source = here ? here.word : step.from && step.from.words[step.from.words.length - 1];
        const hidden = undoes && cmd === 'base64' && source ? decode(source.v) : '';
        if (hidden) {
          notes.push('The scrambled text reads: ' + clip(hidden, 300));
          // Only read it as a command when it looks like one.
          if (/[|;&$`]|^\s*(curl|wget|rm|sh|bash|zsh|sudo|osascript|chmod|open|nc|python3?)\b/.test(hidden)) inner.push([hidden, 'Inside the scrambled text']);
        }
      } else if (cmd === 'rm') {
        const forced = short(opts, 'r') || short(opts, 'R') || opts.includes('--recursive');
        notes.push(forced ? 'Deletes folders and everything in them. This does not use the Trash.' : 'Deletes files. This does not use the Trash.');
        report('It deletes files for good.');
      } else if (cmd === 'chmod') {
        notes.push(plain.some(a => /\+.*x|^[0-7]*[1357][0-7]{2}$/.test(a.v)) ? 'Marks a file as a program that can be run.' : 'Changes who can read, change or run files.');
      } else if (cmd === 'chown' || cmd === 'chflags') notes.push(cmd === 'chown' ? 'Changes who owns files.' : 'Changes file flags, such as hiding or locking a file.');
      else if (cmd === 'xattr') {
        const removes = short(opts, 'd') || short(opts, 'c') || short(opts, 'r') && short(opts, 'c');
        notes.push(removes ? 'Removes hidden labels from files. One of these labels is what makes macOS check a downloaded app before it opens.' : 'Reads or changes hidden labels on files.');
        if (removes) report('It can switch off the check macOS makes on downloaded software.');
      } else if (cmd === 'open') {
        notes.push('Opens a file, app or web address.');
        if (seen.downloaded) report('It downloads something and then opens it.');
      } else if (cmd === 'security') {
        notes.push('Uses the Keychain tool, which manages passwords and certificates.');
        report(/find-.*password|dump-keychain|export|unlock/.test(args.map(a => a.v).join(' ')) ? 'It can read passwords stored on this Mac.' : 'It changes or reads security settings.');
      } else if (cmd === 'launchctl') { notes.push('Starts, stops or installs background items.'); report('It can set something to run in the background.'); }
      else if (cmd === 'crontab') { notes.push('Reads or changes the list of scheduled tasks.'); report('It can set something to run again later.'); }
      else if (cmd === 'defaults') notes.push(plain[0] && plain[0].v === 'read' ? 'Reads app or system settings.' : 'Reads or changes app or system settings.');
      else if (cmd === 'systemsetup' || cmd === 'networksetup') notes.push('Reads or changes system or network settings, which can redirect your traffic.');
      else if (cmd === 'find') {
        notes.push(SIMPLE.find);
        if (args.some(a => a.v === '-delete')) { notes.push('Deletes what it finds. This does not use the Trash.'); report('It deletes files for good.'); }
        const at = args.findIndex(a => /^-(exec|execdir|ok)$/.test(a.v));
        if (at >= 0) {
          notes.push('Runs another command on what it finds.');
          inner.push([args.slice(at + 1).map(a => a.v).filter(v => v !== '{}' && v !== '+' && v !== ';').join(' '), 'Run on each thing found']);
        }
      } else if (cmd === 'awk') {
        notes.push(SIMPLE.awk);
        const program = args.map(a => a.v).join(' ');
        if (/system\s*\(|getline/.test(program)) report('It runs other commands from inside a small program.');
        const call = /system\s*\(\s*"((?:\\.|[^"\\])*)"/.exec(program);
        if (call) inner.push([call[1], 'Inside the awk program']);
      } else if (cmd === 'ssh') {
        notes.push(SIMPLE.ssh);
        if (plain.length > 1) { notes.push('Runs commands on that computer.'); inner.push([plain.slice(1).map(a => a.v).join(' '), 'On the other computer']); }
      } else if (Object.prototype.hasOwnProperty.call(SIMPLE, cmd)) {
        notes.push(SIMPLE[cmd]);
        if (['csrutil', 'spctl', 'tccutil'].includes(cmd) && /disable|reset/.test(args.map(a => a.v).join(' '))) report('It can weaken protections built into the Mac.');
        if (cmd === 'diskutil' && /erase|partition|delete/i.test(args.map(a => a.v).join(' ')) || cmd === 'dd' && args.some(a => a.v.startsWith('of=/dev/')) || cmd === 'mkfs' || cmd === 'newfs_apfs') report('It can erase a disk.');
        if (['nc', 'ncat'].includes(cmd)) report('It can connect this computer to another one and let it send commands.');
        if (['scp', 'sftp', 'rsync', 'ftp'].includes(cmd)) report('It can send information from this computer to another one.');
        if (cmd === 'installer' && seen.downloaded) report('It downloads something and then installs it.');
        if (cmd === 'history' && short(opts, 'c')) report('It clears the record of what you typed.');
        if ((cmd === 'git' && plain[0] && plain[0].v === 'clone') || ['npx', 'npm', 'pip', 'pip3', 'brew'].includes(cmd)) seen.downloaded = true;
      } else unknown('I don’t recognise “' + clip(cmd, 60) + '”, so I can’t say what it does.');

      for (const r of step.redirects) {
        const target = r.word.v;
        if (!r.op.includes('>') || target === '/dev/null') continue;
        notes.push((r.op.includes('>>') ? 'Adds the output to the end of ' : 'Writes the output into ') + clip(target, 120) + (r.op.includes('>>') ? '.' : ', replacing what was there.'));
      }
      if (step.words.concat(step.redirects.map(r => r.word)).some(w => /\/dev\/(tcp|udp)\//.test(w.v))) report('It can connect this computer to another one and let it send commands.');
      if (step.background) notes.push('Runs in the background, where you may not see it.');
      if (step.body !== undefined) notes.push('A block of text on the following lines is handed to it.');
      if (!notes.length) unknown('I don’t recognise this part.');

      // Anything tucked inside $( ) or backticks runs too.
      for (const w of step.words.concat(step.redirects.map(r => r.word))) for (const sub of w.subs) inner.push([sub, 'Inside the brackets']);
      for (const [source, label] of inner) analyse(source, depth + 1, label);
    }

    // Things worth saying about the text as a whole.
    if (/[\u0000-\u0008\u000b-\u001f\u007f-\u009f\u00ad\u200b-\u200f\u202a-\u202e\u2060-\u2064\u2066-\u2069\ufeff]/.test(text)) report('It contains invisible or control characters, which can make it read differently from what runs.');
    else if (/[^\x00-\x7f]/.test(text)) report('It contains characters outside the usual English set. Some look like ordinary letters but are not.');
    if (/[ \t]{30,}/.test(text)) report('It has a long run of spaces, which can push part of the command out of view.');
    if (/\bhttps?:\/\/(\d{1,3}\.){3}\d{1,3}/i.test(text)) report('It contacts a bare number address instead of a named website.');
    if (/\bhttp:\/\//i.test(text)) report('It uses an unprotected web address (http), which others on the way can alter.');
    if (/:\(\)\s*\{\s*:\s*\|\s*:/.test(text)) report('It can freeze the computer by starting copies of itself without end.');
    for (const [pattern, message] of SENSITIVE) if (pattern.test(text)) report(message);

    analyse(text, 0, '');
    if (result.truncated) report('Only the first ' + LIMIT + ' characters were read. The rest was not checked.');
    result.warnings = [...warnings];
    result.addresses = [...new Set(text.match(/\bhttps?:\/\/[^\s"'`)<>|;]+/gi) || [])].slice(0, 5).map(a => clip(a, 120));
    return result;
  }

  if (typeof module !== 'undefined') { module.exports = { explain, LIMIT, LIMITS }; return; }
  root.PasteCheck = { explain, LIMIT, LIMITS };

  const doc = root.document;
  const box = doc.querySelector('#paste'), input = doc.querySelector('#paste-input'), out = doc.querySelector('#paste-result');
  if (!box) return;
  const add = (parent, tag, text, cls) => { const el = doc.createElement(tag); if (text) el.textContent = text; if (cls) el.className = cls; parent.appendChild(el); return el; };
  function show() {
    const found = explain(input.value);
    out.textContent = '';
    if (found.empty) { add(out, 'p', 'Paste or type a command first.'); return; }
    add(out, 'h3', 'What this command appears to do');
    if (found.warnings.length) {
      const list = add(add(out, 'div', '', 'paste-warnings'), 'ul');
      for (const w of found.warnings) add(list, 'li', w);
    } else add(out, 'p', 'I did not spot a warning pattern I know. That is not a sign that it is all right to run.');
    const steps = add(out, 'ol', '', 'paste-steps');
    for (const s of found.steps) {
      const item = add(steps, 'li', '', s.depth ? 'paste-inner' : '');
      if (s.within) add(item, 'small', s.within);
      add(item, 'code', s.code);
      for (const note of s.notes) add(item, 'p', note);
    }
    if (found.addresses.length) add(out, 'p', 'Web addresses in the text (don’t visit them to find out): ' + found.addresses.join(', '), 'paste-addresses');
    add(out, 'p', found.limits, 'paste-limits');
  }
  doc.querySelector('#paste-check').addEventListener('click', show);
  doc.querySelector('#paste-clear').addEventListener('click', () => { input.value = ''; out.textContent = ''; input.focus(); });
  input.addEventListener('input', () => { out.textContent = ''; });
  box.hidden = false;
  const jump = doc.querySelector('#paste-jump');
  if (jump) jump.hidden = false;
})(typeof window !== 'undefined' ? window : globalThis);
