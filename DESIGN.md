# Heed design brief

## Feel
Calm, clear, kind. Heed is the quiet pause before you paste. It should feel like StillSentry's relative, not its twin: same warm paper and deep green, simpler and smaller.

Never: red alarm colours, skulls, locks, shields, ghosts, "protected" or "safe" badges. Heed describes; it doesn't promise.

## Influence from StillSentry
- Palette (from stillsentry.com): paper `#f5f2e9`, ink `#192d23`, muted `#586552`, rule `#c8cebf`, sage `#d4dec2`, forest `#153329`, gold `#d5b984`, focus ring `#9aaf73`.
- Type: Inter, weight about 530 for headings, tight tracking (-0.055em), generous line height (1.65 body). Monospace (`ui-monospace`, Menlo) only for the pasted command.
- Layout: lots of space, one clear action, soft rounded corners, sage cards on paper.
- Respect reduced motion and dark mode (dark: forest background, paper text).

## Screens
1. **Web demo:** three tabs (Message, Link, Command), one large text box, a quiet "Check it" button, then a plain-words result: the text with numbered gold underlines, a sage "Things to notice" panel, a calm "If someone is pressuring you" box and links to stillsentry.com. Always visible below: "This describes the text. It is not a safety check."
2. **Mac menu-bar popover (later):** the same card in a small popover, opened from a menu-bar icon. Reads the clipboard once, when clicked.

## Result wording rules
- Plain words, short sentences, no jargon without a gloss.
- Say what a command does; point out what to notice; never say it is fine to run.
- Always show the limits line. No fear language.

## Icon
- macOS-style rounded square, forest green `#153329`.
- One simple cream mark that means "pause and look": a gentle arc over a dot (a pause mark) or a small margin-note speech bubble. Flat, no gradients beyond a faint soft light, no text.
- Must read at 16 px in the menu bar (a one-colour template version is needed) and at 1024 px.
- Avoid anything that looks like a shield, lock, eye-in-circle or ghost.

## Process
Draw a few options, pick one, and finish it as clean SVG so it scales, then export the Mac sizes and a one-colour menu-bar template.

## Naming in text and logo
- Write **Heed** (capital H) in sentences, headings and the README. Repo and package: lowercase `heed-explain`.
- Logo wordmark: try small, widely spaced capitals (H E E D) as a sleek option alongside the plain "Heed". Never use all caps in running text.
