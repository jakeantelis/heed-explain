import Foundation

/// Fixed answers to questions about Heed itself. Plain matching, no AI. Anything else is checked as usual.
struct HeedAnswer: Equatable {
    let title: String, body: String, link: String, linkTitle: String
}

enum HeedHelp {
    private static let site = "https://stillsentry.com/", training = "https://stillsentry.com/training/"

    static func answer(_ text: String) -> HeedAnswer? {
        let t = text.lowercased().replacingOccurrences(of: "’", with: "'").trimmingCharacters(in: .whitespacesAndNewlines)
        // Only short questions that are clearly about Heed. A message to check must never be swallowed.
        guard t.count <= 80, t.range(of: #"https?://|www\.|[$£€]\s?\d|\d{4,}"#, options: .regularExpression) == nil else { return nil }
        func has(_ p: String) -> Bool { t.range(of: p, options: .regularExpression) != nil }
        func more(_ title: String, _ body: String) -> HeedAnswer { HeedAnswer(title: title, body: body, link: site, linkTitle: "More at stillsentry.com") }
        if has(#"^((are|r) (you|u) (an? )?(ai|a\.i\.|bot|chatbot|robot|human|real|a real person)|(is|does) (this|heed|it) (an? )?(use )?(ai|a\.i\.|a chatbot)|what (ai|model) (are you|is this|do you use)|how (were|are) you trained)\??$"#) {
            return more("Not an AI chatbot", "I’m not an AI that writes replies, and I wasn’t trained on your messages. My answers about Heed and StillSentry are written ahead of time, and messages are checked with fixed rules. To read pictures and speech, Heed uses Apple’s recognition on this Mac. Nothing you type is sent anywhere.")
        }
        if has(#"^(what (is|'s) still ?sentry|who is still ?sentry|about still ?sentry)\??$"#) {
            return more("StillSentry", "StillSentry makes Heed — plus a local Mac guard (for live mic, camera, and system-audio alerts and Screen Recording visibility) and free scam-spotting training and browser tools.")
        }
        if has(#"^(who (made|makes|built|created|owns) (you|heed|this( app)?)|who are you (made|built) by)\??$"#) {
            return more("Who made Heed", "StillSentry, from Antelis Labs LLC.")
        }
        if has(#"^(help|how do i use (this|heed)|get started|start)\??$"#) {
            return more("How to use Heed", "Paste any message, link, number, or Terminal command below — or drop a screenshot, PDF, email, voice note, or download right onto this window. Heed points out what to notice on this Mac without opening or sending anything.")
        }
        if has(#"^(what (is|'s) a? ?code ?word|how does (a |the )?code ?word work|family (safety )?card)\??$"#) {
            return more("Family code word", "Pick one ordinary word with your family in person — never texted. If someone calls claiming to be in trouble and asks for money, ask for the word. Click Code word at the top to copy tips or save a printable 1-page Family Safety Card PDF.")
        }
        if has(#"^(i (already )?(clicked|opened|replied|paid|sent|gave|shared)( (a |the )?(link|money|code|password|gift card|file))?|what if i clicked)\??$"#) {
            return HeedAnswer(title: "Already clicked, paid, or shared something?", body: "Pause and act calmly: click “I clicked” in the top bar for step-by-step recovery (cards, passwords, remote access, and reporting).", link: "https://stillsentry.com/learn/#web-recovery", linkTitle: "Recovery guide at stillsentry.com")
        }
        if has(#"^(what (is|'s) (this( app)?|heed)|what are you|who are you|about( heed)?|tell me about (heed|yourself|this app))\??$"#) {
            return more("What Heed is", "Heed helps you pause and look closer. It reads what you give it and points out things worth a second look. It never says something is real, fake, safe or a scam, and it works on this Mac.")
        }
        if has(#"^((what )?features|what (else )?(can (you|heed|this app)|does (heed|this app)) do|how (does (heed|this( app)?)|do you) work)\??$"#) {
            return more("What Heed can do", "Check a message, link, number or Terminal command. Read a picture, PDF, email, Office doc, script, Apple profile, voice note, zip or download without opening it. Look at part of your screen. Listen live with a sound-level meter. Pin on top, check copied items with Control-Option-H, or turn on optional clipboard nudge, Watch Downloads, or Auto-clear in Settings.")
        }
        if has(#"^((what (are )?(the )?)?(keyboard )?shortcuts|hotkeys?)\??$"#) {
            return more("Keyboard shortcuts", "⌃⌥H checks copied text or a copied file from any app. ⇧⌘V pastes inside Heed. ⇧⌘S reads a screen area. ⌘L starts or stops Listen live. ⌘O chooses a file. ⌘K clears. ⌘, opens Settings.")
        }
        if has(#"^how (do|can) (i|you) (check|scan|inspect|read|test) (a |an |my )?(pdf|file|photo|picture|image|screenshot|email|eml|zip|doc|document|download|attachment|script|profile)\??$"#) {
            return more("Checking a file or picture", "Drop it anywhere on this window (or Heed’s Dock icon), click the paperclip (⌘O), or copy it in Finder and press ⌘V. Heed reads it on this Mac and never opens or runs it.")
        }
        if has(#"^how (do|can) (i|you) (check|scan|inspect|read|test) (a |an |my )?(link|url|website|site|qr|qr code)\??$"#) {
            return more("Checking a link or QR code", "Paste the link below, drop a screenshot of the QR code, or press ⇧⌘S to grab a box on your screen. Heed shows who really owns the website without opening it.")
        }
        if has(#"^how (do|can) (i|you) (check|listen to|record|transcribe) (a |an |my )?(call|phone call|voicemail|voice note|recording|audio)\??$"#) {
            return more("Listening to a call or voice note", "Put the call on speaker next to your Mac and press Listen (⌘L) — live sound bars show when Heed hears it, and everything stays on this Mac. Or drop a voice note file right onto the window.")
        }
        if has(#"^how (do|can) (i|you) (check|capture|grab|read|scan) (a |an |my )?(screen|window|popup|pop-up|browser)\??$"#) {
            return more("Checking what’s on your screen", "Press Area (⇧⌘S) to drag a box around anything on screen, or choose Window or Screen at the bottom. Heed looks once and keeps nothing.")
        }
        if has(#"^(is there |do you have |where is |where's )(any |a |free |the )?(training|lessons?|courses?|training modules?)( available)?\??$"#) || has(#"^(any |a |free |the )?(training|lessons?|courses?|training modules?)( available)?\?$"#) || has(#"^(is|are|does|do|where|what|how)\b[^.!?]*\b(heed|stillsentry)\b[^.!?]*\b(training|lessons?|courses?)\b[^.!?]*\??$"#) {
            return HeedAnswer(title: "Free training", body: "StillSentry has free lessons on spotting scams: calls, texts, fake invoices and more.", link: training, linkTitle: "Open the free training")
        }
        if has(#"^((free |online |offline |browser |web )?tools|where (are|is) (the )?(free |web |browser )?tools)\??$"#) {
            return HeedAnswer(title: "Free Web Tools", body: "StillSentry offers free 100%-offline browser tools — safe link defanging, phone & area-code checks, Wi-Fi QR cards, and more — on any Mac, PC, or phone.", link: "https://stillsentry.com/tools/", linkTitle: "Open free web tools")
        }
        if has(#"^(is (heed|this( app)?|it) (free|private|safe to use)|do(es)? (heed|this app) (save|store|send|upload|share) (my (data|messages?|stuff|files?|pictures?|info(rmation)?)|what i( \w+){1,2}|anything|data|stuff)( (to|on|online|anywhere)( \w+)?)?|do you (save|store|upload) (my (data|messages?|stuff|files?|pictures?|info(rmation)?)|what i (paste|type|check|send|drop|give you)|anything|data|stuff)( (to|on|online|anywhere)( \w+)?)?|do you (send|share) (my data|anything|data)( (to|on|online|anywhere)( \w+)?)?|how much (is|does) (heed|this( app)?)( cost)?)\??$"#) {
            return more("Free and private", "Heed is free and open source (MIT). It keeps no history, and what you check stays on this Mac. It only goes online if you switch on an optional lookup (link redirects or domain age) or check for updates.")
        }
        // Only the name "Heed": "this app" is how a scam asks someone to install something.
        if has(#"^((does|can|is|will) heed\b|(how|what|where|why|can i)\b[^.!?]*\bheed\b)"#) && t.hasSuffix("?") {
            return more("I don’t have an answer for that", "I only know a few things about Heed itself. StillSentry has more.")
        }
        return nil
    }
}
