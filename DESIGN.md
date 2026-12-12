# Heed design brief

## Feel
Calm, clear, kind, and sharp. Heed is the quiet pause before you paste. It is a practical tool, not a mood: dark neutral surfaces, white text, one small bit of color. It should look like its own product next to StillSentry, not a copy of it.

Never: red alarm colors, skulls, ghosts, "protected" or "safe" badges. Heed describes; it doesn't promise.

## Look (one flat system)
- **Neutrals only:** canvas `#0e0f11`, surface `#16181b`, fill `#1d2024`, hairline `#2b2e33`, text `#f1f2f3`, muted text `#9a9fa6`.
- **Primary button:** pale `#f1f2f3` with dark text. Everything else is a quiet outline.
- **Emphasis:** underline and weight, not color. Quotes from the user's own message use a soft gray-blue `#c3c8d0`. Links are underlined.
- **The only color** is the blue of the pause bars in the logo (`#4d7cff`).
- No gradients, glow, grain or shadows. Rounded shapes (large radius, pill buttons). Results sit together in one rounded card with thin dividers, not a stack of boxes.
- Type: Inter on the web, the system font in the Mac app. Headings are semibold with slightly tight tracking.
- Respect reduced motion. Dark by default; the web page also has a light version.

## Screens
1. **Web page:** one large text box, tabs (Message, Link, Command, Number, Email details), a drop area for pictures and voice notes, then a plain-words result: the text with numbered underlines, a "Things to notice" panel, a "Pause before you act" box and links to stillsentry.com. A "not a verdict" note is always visible.
2. **Mac menu-bar app:** the same content in a small window opened from the menu bar icon, plus Setup and "Who can see or hear this Mac?" pages that open full-page with a Back button.

## Result wording rules
- Plain words, short sentences, no jargon without a gloss.
- Say what a command does; point out what to notice; never say it is fine to run.
- Always show the limits line. No fear language.

## Logo
- A dark rounded square with four white viewfinder corners around two blue pause bars: look closer, and pause first.
- A one-color outline version is the menu-bar template. It must read at 16 px and at 1024 px.
- Files: `brand/heed-icon.svg`, `brand/heed-menubar-template.svg`, `web/icon.svg`. The Mac app draws the same shape in `HeedMark` (`mac/Sources/HeedMac/Views.swift`).

## Naming in text and logo
- Write **Heed** (capital H) in sentences, headings and the README. Repo and package: lowercase `heed-explain`.
- Wordmark: small, widely spaced capitals (H E E D). Never all caps in running text.
