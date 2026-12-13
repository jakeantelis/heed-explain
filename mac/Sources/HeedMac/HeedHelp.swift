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
            return more("StillSentry", "StillSentry makes Heed and offers free lessons and guides on spotting scams.")
        }
        if has(#"^(who (made|makes|built|created|owns) (you|heed|this( app)?)|who are you (made|built) by)\??$"#) {
            return more("Who made Heed", "StillSentry, from Antelis Labs LLC.")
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
        if has(#"^(is there |do you have |where is |where's )(any |a |free |the )?(training|lessons?|courses?|training modules?)( available)?\??$"#) || has(#"^(any |a |free |the )?(training|lessons?|courses?|training modules?)( available)?\?$"#) || has(#"^(is|are|does|do|where|what|how)\b[^.!?]*\b(heed|stillsentry)\b[^.!?]*\b(training|lessons?|courses?)\b[^.!?]*\??$"#) {
            return HeedAnswer(title: "Free training", body: "StillSentry has free lessons on spotting scams: calls, texts, fake invoices and more.", link: training, linkTitle: "Open the free training")
        }
        if has(#"^(is (heed|this( app)?|it) (free|private|safe to use)|do(es)? (heed|this app) (save|store|send|upload|share) (my (data|messages?|stuff|files?|pictures?|info(rmation)?)|what i( \w+){1,2}|anything|data|stuff)( (to|on|online|anywhere)( \w+)?)?|do you (save|store|upload) (my (data|messages?|stuff|files?|pictures?|info(rmation)?)|what i (paste|type|check|send|drop|give you)|anything|data|stuff)( (to|on|online|anywhere)( \w+)?)?|do you (send|share) (my data|anything|data)( (to|on|online|anywhere)( \w+)?)?|how much (is|does) (heed|this( app)?)( cost)?)\??$"#) {
            return more("Free and private", "Heed is free and open source (MIT). It keeps no history, and what you check stays on this Mac. It only goes online if you turn on following link redirects, or check for updates.")
        }
        // Only the name "Heed": "this app" is how a scam asks someone to install something.
        if has(#"^((does|can|is|will) heed\b|(how|what|where|why|can i)\b[^.!?]*\bheed\b)"#) && t.hasSuffix("?") {
            return more("I don’t have an answer for that", "I only know a few things about Heed itself. StillSentry has more.")
        }
        return nil
    }
}
