import SwiftUI
import AppKit
import AVFoundation
import Security
import ServiceManagement

extension Notification.Name {
    static let heedPickerDone = Notification.Name("heedPickerDone")
    static let heedWillCapture = Notification.Name("heedWillCapture")
    static let heedOpenSettings = Notification.Name("heedOpenSettings")
    static let heedCloseSettings = Notification.Name("heedCloseSettings")
    static let heedClosePanel = Notification.Name("heedClosePanel")
    static let heedPopOut = Notification.Name("heedPopOut")
    static let heedAbout = Notification.Name("heedAbout")
    static let heedClearNudge = Notification.Name("heedClearNudge")
}

/// Made-up practice messages (example numbers and addresses only), so people can see how Heed works safely.
enum HeedExamples {
    struct Example { let title: String; let text: String }
    static let all = [
        Example(title: "A text from \"the bank\"", text: "URGENT: Hi Sam, this is Example Bank. Your account has been suspended. Act now to avoid closure. Call 555-0100 immediately and verify your card number. Do not tell anyone."),
        Example(title: "A delivery notice", text: "Delivery notice for Sam Rivera: Your package is on hold. Pay the redelivery fee within 12 hours at https://parcel.redelivery-fee.example/pay or it will be returned."),
        Example(title: "\"Grandma, it's me\"", text: "Grandma it's me, Alex. I'm in trouble and need money right now. Please don't tell mom or dad. Buy gift cards and send me the codes.")
    ]
}

/// What Heed may use on this Mac. Every one is optional and Heed works without them.
enum Access {
    static var screen: Bool { CGPreflightScreenCaptureAccess() }
    static var microphone: Bool { AVCaptureDevice.authorizationStatus(for: .audio) == .authorized }
    static var microphoneAsked: Bool { AVCaptureDevice.authorizationStatus(for: .audio) != .notDetermined }
    static func openScreenSettings() { DragHelper.show(pane: "Privacy_ScreenCapture", label: "Screen Recording") }
    static func openMicrophoneSettings() { DragHelper.show(pane: "Privacy_Microphone", label: "Microphone") }
    /// Verifies a candidate StillSentry bundle is a real directory (not a symlink) with a full, intact Antelis Labs LLC (6G8C59T679) code + resource signature.
    static func verifyStillSentryBundle(_ url: URL) -> Bool {
        var st = stat()
        guard lstat(url.path, &st) == 0, (st.st_mode & S_IFMT) == S_IFDIR else { return false }
        var code: SecStaticCode?
        var req: SecRequirement?
        let rule = #"anchor apple generic and identifier "com.antelislabs.stillsentry" and certificate leaf[subject.OU] = "6G8C59T679""# as CFString
        guard SecStaticCodeCreateWithPath(url as CFURL, [], &code) == errSecSuccess, let staticCode = code,
              SecRequirementCreateWithString(rule, [], &req) == errSecSuccess, let requirement = req else { return false }
        return SecStaticCodeCheckValidity(staticCode, SecCSFlags(rawValue: 0), requirement) == errSecSuccess
    }
    /// StillSentry (Heed's sibling Mac guard) if installed and verified locally. Read-only check; never opens unless clicked.
    static var stillSentryAppURL: URL? {
        var candidates: [URL] = [URL(fileURLWithPath: "/Applications/StillSentry.app")]
        if let u = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.antelislabs.stillsentry"), !candidates.contains(u) {
            candidates.append(u)
        }
        return candidates.first(where: verifyStillSentryBundle)
    }
    static func openStillSentry() {
        DispatchQueue.global(qos: .userInitiated).async {
            guard let url = stillSentryAppURL, verifyStillSentryBundle(url) else { return }
            DispatchQueue.main.async {
                if let deepLink = URL(string: "stillsentry://open/wiretaps") {
                    NSWorkspace.shared.open([deepLink], withApplicationAt: url, configuration: NSWorkspace.OpenConfiguration())
                } else {
                    NSWorkspace.shared.openApplication(at: url, configuration: NSWorkspace.OpenConfiguration())
                }
            }
        }
    }
    /// Starts a fresh copy of Heed so a new Screen Recording permission takes effect, then quits this one.
    static func restart() {
        DragHelper.close()
        let pid = ProcessInfo.processInfo.processIdentifier
        let task = Process(); task.executableURL = URL(fileURLWithPath: "/bin/sh")
        task.arguments = ["-c", "while kill -0 \"$1\" 2>/dev/null; do sleep 0.1; done; sleep 0.2; open \"$0\"", Bundle.main.bundlePath, String(pid)]
        try? task.run(); NSApp.terminate(nil)
    }
}

final class Model: ObservableObject {
    @Published var text = ""
    @Published var outcome: Outcome?
    @Published var copied = false
    @Published var note = ""
    @Published var busy = false
    @Published var showingFile = false
    @Published var listening = false
    @Published var listeningCall = false
    @Published var micLevel: Float = 0
    @Published var speaking = false
    @Published var defangCopied = false
    @Published var stillSentryInstalled = false
    private let speaker = AVSpeechSynthesizer()

    func refreshStillSentryStatus() {
        DispatchQueue.global(qos: .utility).async {
            let installed = (Access.stillSentryAppURL != nil)
            DispatchQueue.main.async {
                if self.stillSentryInstalled != installed { self.stillSentryInstalled = installed }
            }
        }
    }
    private var speakerDelegate: SpeechDoneDelegate?
    private var listener: (any SpeechListener)?
    private(set) var operationToken = 0
    private var lastCheckedText: String?
    /// Advances the async cancellation token and clears any superseded in-flight link/age/busy state.
    private func nextOperation(busy: Bool = false) -> Int {
        operationToken += 1
        self.busy = busy
        self.tracing = false
        self.checkingAge = false
        return operationToken
    }
    var pickerOpen = false
    let engine = Engine()
    func worthANudge(_ text: String) -> Bool { engine?.nudge(text) ?? false }

    /// Tells VoiceOver what just happened, in plain words. Used only after a button press, never while typing.
    func announce(_ message: String) {
        guard !message.isEmpty else { return }
        NSAccessibility.post(element: NSApp as Any, notification: .announcementRequested, userInfo: [.announcement: message, .priority: NSAccessibilityPriorityLevel.high.rawValue])
    }

    func check() {
        stopReadAloud(); copied = false; defangCopied = false; showSetup = false; showAfter = false; showPrivacy = false; showHelp = false
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { lastCheckedText = nil; outcome = nil; return }
        if !showingFile && lastCheckedText == text && outcome != nil { return }
        lastCheckedText = text
        outcome = engine?.run(text)
    }

    /// Reads the clipboard only when you press the button. Copied files first, then words, then a copied picture such as a screenshot.
    func checkClipboard() {
        NotificationCenter.default.post(name: .heedClearNudge, object: nil)
        note = ""
        if let files = NSPasteboard.general.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL], let file = files.first {
            checkAnything(url: file); return
        }
        if let s = NSPasteboard.general.string(forType: .string), !s.isEmpty { _ = nextOperation(); text = s; check(); announce(outcome?.headline ?? "Checked. Nothing stood out."); return }
        if let image = NSImage(pasteboard: NSPasteboard.general) { checkPicture(image); return }
        _ = nextOperation(); text = ""; check()
        note = "There is nothing copied that Heed can read."
    }

    /// Reads a picture you choose or drop (words, QR code, and EXIF/GPS metadata) off the main thread. Everything happens on this Mac.
    func checkPicture(url: URL) {
        let op = nextOperation(busy: true)
        note = "Reading the picture on this Mac…"
        DispatchQueue.global(qos: .userInitiated).async {
            guard let image = PictureReader.boundedImage(url: url) else {
                DispatchQueue.main.async {
                    guard self.operationToken == op else { return }
                    self.busy = false
                    self.note = "Heed could not open that file as a picture."
                }
                return
            }
            let reading = PictureReader.read(image)
            let details = PictureReader.readPhotoDetails(url: url)
            DispatchQueue.main.async {
                guard self.operationToken == op else { return }
                self.busy = false
                guard let reading = reading else { self.note = "Heed could not read that picture."; return }
                let picked = Self.pictureContent(reading)
                if !picked.text.isEmpty {
                    self.showingFile = false; self.text = picked.text; self.check()
                    self.note = picked.note + (details?.hasGPS == true ? " This picture also stores GPS location data." : "")
                } else if let details = details {
                    self.showingFile = true; self.text = ""; self.showSetup = false; self.showAfter = false; self.showPrivacy = false; self.showHelp = false
                    self.outcome = PictureReader.photoOutcome(details, fileName: url.lastPathComponent)
                    self.note = "Checked " + url.lastPathComponent + " on this Mac. Nothing left this Mac."
                } else {
                    self.showingFile = false; self.text = ""; self.check()
                    self.note = picked.note
                }
                self.announce(self.outcome?.headline ?? self.note)
            }
        }
    }

    static func pictureContent(_ reading: PictureReader.Reading) -> (text: String, note: String) {
        let hasWords = reading.words.filter({ $0.isLetter || $0.isNumber }).count >= 3
        if let qr = reading.qr, hasWords {
            let combined = reading.words.contains(qr) ? reading.words : reading.words + "\n" + qr
            return (combined, "Heed read both the words and a QR code from your picture on this Mac. Words may contain mistakes, and a QR code is only a shortcut chosen by whoever made it.")
        }
        if let qr = reading.qr {
            return (qr, "This text was read from a QR code in your picture. A QR code is only a shortcut, and whoever made it chose where it leads.")
        }
        if hasWords {
            return (reading.words, "These words were read from your picture on this Mac and may contain mistakes.")
        }
        return ("", "Heed could not find a QR code or readable words in that picture.")
    }

    func checkPicture(_ image: NSImage, sourceURL: URL? = nil) {
        let op = nextOperation(busy: true)
        note = "Reading the picture on this Mac…"
        DispatchQueue.global(qos: .userInitiated).async {
            let reading = PictureReader.read(image)
            let details = sourceURL.flatMap { PictureReader.readPhotoDetails(url: $0) }
            DispatchQueue.main.async {
                guard self.operationToken == op else { return }
                self.busy = false
                guard let reading = reading else { self.note = "Heed could not read that picture."; return }
                let picked = Self.pictureContent(reading)
                if !picked.text.isEmpty {
                    self.showingFile = false; self.text = picked.text; self.check()
                    self.note = picked.note + (details?.hasGPS == true ? " This picture also stores GPS location data." : "")
                } else if let details = details, let url = sourceURL {
                    self.showingFile = true; self.text = ""; self.showSetup = false; self.showAfter = false; self.showPrivacy = false; self.showHelp = false
                    self.outcome = PictureReader.photoOutcome(details, fileName: url.lastPathComponent)
                    self.note = "Checked " + url.lastPathComponent + " on this Mac. Nothing left this Mac."
                } else {
                    self.showingFile = false; self.text = ""; self.check()
                    self.note = picked.note
                }
                self.announce(self.outcome?.headline ?? self.note)
            }
        }
    }

    /// Listen live: only when you press the button and macOS has allowed the microphone. Nothing is saved or sent.
    func toggleListening() {
        if listening { stopListening(); return }
        guard SpeechEngine.supportsOnDevice else {
            note = "On-device speech recognition isn’t available on this Mac. You can enable Dictation in System Settings, Keyboard, or paste text instead."
            return
        }
        guard Bundle.main.object(forInfoDictionaryKey: "NSMicrophoneUsageDescription") != nil else {
            note = "Listening needs the Heed app. Build it with mac/make-app.sh and open it from Applications."
            return
        }
        AVCaptureDevice.requestAccess(for: .audio) { granted in
            DispatchQueue.main.async {
                guard granted else { self.note = "Heed needs the microphone to listen. You can allow it in System Settings, Privacy and Security, Microphone."; return }
                self.beginListening()
            }
        }
    }

    /// Listens to the sound playing on this Mac (the other side of a call). Off until switched on in Setup. Never saved or sent.
    func toggleCallListening() {
        if listening { stopListening(); return }
        guard SpeechEngine.supportsOnDevice else {
            note = "On-device speech recognition isn’t available on this Mac. The rest of Heed still works."
            return
        }
        guard Access.screen else { note = ""; showSetup = true; return }
        beginListening(call: true)
    }

    private func beginListening(call: Bool = false) {
        stopReadAloud()
        let live = SpeechEngine.make(localeId: speechLocaleId)
        live.onText = { [weak self] words in
            guard let self = self, self.listening else { return }
            self.showingFile = false; self.text = words; self.check()
        }
        live.onLevel = { [weak self] level in
            guard let self = self, self.listening else { return }
            self.micLevel = self.micLevel * 0.35 + level * 0.65
        }
        live.onStopped = { [weak self, weak live] in
            DispatchQueue.main.async {
                guard let self = self, let live = live, self.listening, self.listener === live else { return }
                self.listening = false; self.listeningCall = false; self.micLevel = 0; self.listener = nil
                self.note = "macOS stopped the sound capture, so Heed is no longer listening. Press Listen to start again."
                Task { await live.stop() }
            }
        }
        listener = live; listening = true; listeningCall = call; micLevel = 0; showSetup = false; showAfter = false; showPrivacy = false; showHelp = false; showingFile = false; outcome = nil; text = ""
        note = call ? "● Listening to the sound playing on this Mac. The words are written here and nothing is saved or sent. Tell anyone on the call that you are listening." : "● Listening… the words are written on this Mac and nothing is saved or sent. Tell anyone on the call that you are listening."
        Task {
            do { if call { try await live.startCallAudio() } else { try await live.start() } } catch {
                await MainActor.run {
                    guard self.listening, self.listener === live else { return }
                    self.listening = false; self.listeningCall = false; self.micLevel = 0; self.listener = nil
                    if case SpeechError.permissionDenied = error {
                        self.note = "Heed needs Speech Recognition permission to write down speech on this Mac. You can allow it in System Settings, Privacy and Security, Speech Recognition."
                    } else if case SpeechError.onDeviceUnavailable = error {
                        self.note = "On-device speech recognition isn’t available on this Mac. You can enable Dictation in System Settings, Keyboard, or paste text instead."
                    } else {
                        self.note = call ? "Heed could not listen to this Mac's sound. Check that Screen Recording is allowed for Heed in System Settings, Privacy and Security, then try again." : "Heed could not start listening. Check that the microphone is allowed in System Settings, Privacy and Security, and that no other app is using it, then try again."
                    }
                }
            }
        }
    }

    func stopListening(quiet: Bool = false) {
        let live = listener
        listener = nil
        listening = false
        listeningCall = false
        micLevel = 0
        guard let live = live else { return }
        let op = operationToken
        Task {
            await live.stop()
            guard !quiet else { return }
            await MainActor.run {
                guard self.operationToken == op else { return }
                self.note = "Stopped listening. These words were written on this Mac and may contain mistakes, and Heed checks what is said, not whether a voice is real."
            }
        }
    }

    /// Pictures, PDFs, Office docs, emails, shortcuts, HTML pages, calendar invites, scripts, profiles, voice notes, zips, apps, disk images and installers are all read on this Mac without opening or running them.
    func checkAnything(url: URL) {
        let ext = url.pathExtension.lowercased()
        let kind = FileInspector.entryKind(at: url.path)
        switch kind {
        case .missing:
            _ = nextOperation()
            showingFile = false; text = ""; outcome = nil
            note = "Heed could not find that file."
            announce(note)
            return
        case .special:
            _ = nextOperation()
            showingFile = false; text = ""; outcome = nil; showSetup = false; showAfter = false; showPrivacy = false; showHelp = false
            note = "Heed did not read “" + FileInspector.clean(url.lastPathComponent) + "” because it is a special system pipe, socket, or device rather than an ordinary file."
            announce(note)
            return
        case .symlink:
            // Never silently follow a symlink for any extension; let FileInspector warn without dereferencing.
            checkFile(url: url)
            return
        case .directory:
            if !["app", "pkg", "mpkg", "bundle", "prefpane"].contains(ext) {
                _ = nextOperation()
                showingFile = false; text = ""; outcome = nil; showSetup = false; showAfter = false; showPrivacy = false; showHelp = false
                note = "That’s a folder (“" + FileInspector.clean(url.lastPathComponent) + "”). Drop a single file from inside it — like a PDF, screenshot, email, zip, or installer — and Heed will inspect it without opening it."
                announce(note)
                return
            }
            checkFile(url: url)
            return
        case .regular:
            break
        }
        if ["png", "jpg", "jpeg", "heic", "gif", "tiff", "tif", "bmp", "webp"].contains(ext) { checkPicture(url: url) }
        else if ext == "pdf" { checkPDF(url: url) }
        else if ext == "rtf" { checkRTFFile(url: url) }
        else if ["webloc", "url"].contains(ext) { checkWebShortcut(url: url) }
        else if ["html", "htm", "svg"].contains(ext) { checkHTMLFile(url: url) }
        else if ext == "ics" { checkCalendarFile(url: url) }
        else if ["command", "sh", "zsh", "bash", "scpt", "applescript"].contains(ext) { checkScriptFile(url: url) }
        else if ext == "mobileconfig" { checkMobileConfig(url: url) }
        else if ["m4a", "mp3", "wav", "aif", "aiff", "caf", "aac", "flac", "mp4", "mov", "m4v"].contains(ext) { transcribeFile(url: url) }
        else if ["eml", "txt"].contains(ext) { checkTextFile(url: url) }
        else { checkFile(url: url) }
    }

    /// Pure-Swift RTF plain-text extractor (never invokes AppKit's RTF parser on untrusted files).
    static func stripRTF(_ data: Data) -> String {
        guard let raw = String(data: data, encoding: .isoLatin1) else { return "" }
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.hasPrefix("{\\rtf") else { return "" }
        let skipGroups: Set<String> = ["fonttbl", "colortbl", "stylesheet", "info", "pict", "object", "header", "footer", "headerl", "headerr", "headerf", "footerl", "footerr", "footerf", "listtable", "listoverridetable", "revtbl", "rsidtbl", "generator", "xmlnstbl", "datastore", "themedata", "colorschememapping", "latentstyles", "fldinst"]
        let chars = Array(trimmed.unicodeScalars)
        var out = ""
        out.reserveCapacity(min(chars.count, 20_000))
        var i = 0, depth = 0, skipDepth: Int? = nil
        var ucSkip = 1
        while i < chars.count && out.count < 20_000 {
            let c = chars[i]
            if c == "{" {
                depth += 1
                i += 1
                if skipDepth == nil {
                    // Check for ignorable destination {\*\...} or metadata group {\fonttbl...}
                    var j = i
                    while j < chars.count && (chars[j] == " " || chars[j] == "\r" || chars[j] == "\n") { j += 1 }
                    if j + 1 < chars.count && chars[j] == "\\" {
                        if chars[j + 1] == "*" {
                            skipDepth = depth
                        } else {
                            var k = j + 1
                            var word = ""
                            while k < chars.count && ((chars[k] >= "a" && chars[k] <= "z") || (chars[k] >= "A" && chars[k] <= "Z")) {
                                word.append(Character(chars[k])); k += 1
                            }
                            if skipGroups.contains(word.lowercased()) { skipDepth = depth }
                        }
                    }
                }
                continue
            }
            if c == "}" {
                if let sd = skipDepth, depth <= sd { skipDepth = nil }
                depth = max(0, depth - 1)
                i += 1
                continue
            }
            if skipDepth != nil { i += 1; continue }
            if c == "\r" || c == "\n" { i += 1; continue }
            if c == "\\" {
                i += 1
                guard i < chars.count else { break }
                let next = chars[i]
                if next == "\\" || next == "{" || next == "}" {
                    out.append(Character(next)); i += 1; continue
                }
                if next == "~" { out.append(" "); i += 1; continue }
                if next == "_" { out.append("-"); i += 1; continue }
                if next == "\n" || next == "\r" { out.append("\n"); i += 1; continue }
                if next == "'" && i + 2 < chars.count {
                    let hex = String(chars[i + 1]) + String(chars[i + 2])
                    if let byte = UInt8(hex, radix: 16) {
                        let cp1252: [UInt8: Character] = [0x85: "…", 0x91: "‘", 0x92: "’", 0x93: "“", 0x94: "”", 0x96: "–", 0x97: "—"]
                        out.append(cp1252[byte] ?? Character(UnicodeScalar(byte)))
                    }
                    i += 3; continue
                }
                var word = ""
                while i < chars.count && ((chars[i] >= "a" && chars[i] <= "z") || (chars[i] >= "A" && chars[i] <= "Z")) {
                    word.append(Character(chars[i])); i += 1
                }
                var sign = 1, num: Int? = nil
                if i < chars.count && chars[i] == "-" { sign = -1; i += 1 }
                while i < chars.count && (chars[i] >= "0" && chars[i] <= "9") {
                    let d = Int(chars[i].value - 48)
                    if let cur = num { if cur <= 10_000_000 { num = cur * 10 + d } } else { num = d }
                    i += 1
                }
                if i < chars.count && chars[i] == " " { i += 1 }
                let low = word.lowercased()
                if low == "par" || low == "line" { out.append("\n") }
                else if low == "tab" { out.append(" ") }
                else if low == "uc", let n = num { ucSkip = max(0, min(8, n * sign)) }
                else if low == "u", let n = num {
                    let code = n * sign < 0 ? (65536 + n * sign) : n * sign
                    if let scalar = UnicodeScalar(code) { out.append(Character(scalar)) }
                    var skipped = 0
                    while skipped < ucSkip && i < chars.count && chars[i] != "{" && chars[i] != "}" {
                        if chars[i] == "\\" && i + 3 < chars.count && chars[i + 1] == "'" { i += 4 } else { i += 1 }
                        skipped += 1
                    }
                }
                continue
            }
            out.append(Character(c))
            i += 1
        }
        return out.replacingOccurrences(of: #"[ \t]{2,}"#, with: " ", options: .regularExpression)
            .replacingOccurrences(of: #"\n{3,}"#, with: "\n\n", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Reads a Rich Text (.rtf) file locally using a pure-Swift stripper (never invokes AppKit's RTF parser or Word/TextEdit).
    func checkRTFFile(url: URL) {
        let op = nextOperation(busy: true)
        showingFile = false; text = ""; outcome = nil
        note = "Reading " + url.lastPathComponent + " on this Mac…"
        DispatchQueue.global(qos: .userInitiated).async {
            var extracted = ""
            if let data = FileInspector.safeReadData(url: url, limit: 512_000), !data.isEmpty {
                extracted = Self.stripRTF(data)
            }
            DispatchQueue.main.async {
                guard self.operationToken == op else { return }
                self.busy = false
                guard extracted.filter({ $0.isLetter || $0.isNumber }).count >= 3 else {
                    self.note = "Heed could not find readable words in " + url.lastPathComponent + "."
                    return
                }
                self.text = String(extracted.prefix(20_000)); self.check()
                self.note = "Read " + url.lastPathComponent + " as plain text on this Mac. Nothing was opened or run."
                self.announce(self.outcome?.headline ?? self.note)
            }
        }
    }

    /// Reads a shell/AppleScript file (.command, .sh, .scpt, .applescript) as plain text (never running it) and explains its commands.
    func checkScriptFile(url: URL) {
        let op = nextOperation(busy: true)
        showingFile = true; lastCheckedText = nil; text = ""; outcome = nil
        note = "Reading script " + url.lastPathComponent + " as plain text on this Mac…"
        let checker = self.engine
        let ext = url.pathExtension.lowercased()
        DispatchQueue.global(qos: .userInitiated).async {
            let raw = Self.readTextFile(url: url, limit: 20_000)
            let cmdOut = raw.flatMap { checker?.run($0, forced: "command") }
            let nameWarns = FileInspector.filenameWarnings(for: url)
            DispatchQueue.main.async {
                guard self.operationToken == op else { return }
                self.busy = false
                var blocks: [Block] = nameWarns
                if ["command", "scpt", "applescript"].contains(ext) {
                    blocks.append(Block(title: "Double-clicking this file runs commands", body: "A ." + ext + " file is a script. Opening it can run commands on your Mac right away without asking. Only open scripts you wrote or clearly expect."))
                }
                if let b = cmdOut?.blocks { blocks.append(contentsOf: b) }
                if blocks.isEmpty {
                    blocks.append(Block(title: "Could not read script text", body: "This file may be compiled or empty. Do not open scripts you did not expect."))
                }
                let headline: String
                if cmdOut?.headline?.contains("be careful") == true { headline = cmdOut!.headline! }
                else {
                    let count = max(1, nameWarns.count + (["command", "scpt", "applescript"].contains(ext) ? 1 : 0))
                    headline = count == 1 ? "One thing worth a second look" : "\(count) things worth a second look"
                }
                let limits = "Heed read this script as plain text without running it. Finding nothing does not mean it is safe to run."
                let summary = "Heed looked at " + FileInspector.clean(url.lastPathComponent) + ":\n" + blocks.map { "- " + $0.title + ": " + $0.body }.joined(separator: "\n") + "\n(" + headline + " " + limits + ")"
                self.showSetup = false; self.showAfter = false; self.showPrivacy = false; self.showHelp = false
                self.outcome = Outcome(empty: false, mode: "file", headline: headline, blocks: blocks, limits: limits, summary: summary)
                self.note = "Read " + url.lastPathComponent + " as plain text on this Mac. Nothing was run."
                self.announce(headline)
            }
        }
    }

    /// Reads an Apple configuration profile (.mobileconfig) plist locally without installing it, flagging high-impact payloads.
    static func inspectMobileConfig(url: URL) -> Outcome {
        let name = url.lastPathComponent
        let limits = "Heed read this configuration profile as data without installing it. Only install profiles from an organization or IT team you already trust."
        guard let data = FileInspector.safeReadData(url: url, limit: 512_000), !data.isEmpty else {
            return Outcome(empty: false, mode: "file", headline: "Heed could not read this configuration profile.", blocks: [Block(title: "Unreadable profile", body: "The file may be damaged or empty.")], limits: limits, summary: nil)
        }
        // Signed .mobileconfig files may wrap XML or binary plist bytes inside CMS/DER. Unwrap with Apple's CMSDecoder first.
        var plistData = data
        var decoder: CMSDecoder?
        if CMSDecoderCreate(&decoder) == errSecSuccess, let dec = decoder {
            let status = data.withUnsafeBytes { buf -> OSStatus in
                guard let base = buf.baseAddress else { return errSecParam }
                let s1 = CMSDecoderUpdateMessage(dec, base, buf.count)
                return s1 == errSecSuccess ? CMSDecoderFinalizeMessage(dec) : s1
            }
            if status == errSecSuccess {
                var unwrapped: CFData?
                if CMSDecoderCopyContent(dec, &unwrapped) == errSecSuccess, let cf = unwrapped {
                    let content = cf as Data
                    if !content.isEmpty { plistData = content }
                }
            }
        }
        if plistData == data,
           let start = data.range(of: Data("<?xml".utf8)) ?? data.range(of: Data("<plist".utf8)),
           let end = data.range(of: Data("</plist>".utf8), options: .backwards),
           start.lowerBound < end.upperBound {
            plistData = data.subdata(in: start.lowerBound..<end.upperBound)
        }
        guard let dict = try? PropertyListSerialization.propertyList(from: plistData, options: [], format: nil) as? [String: Any] else {
            return Outcome(empty: false, mode: "file", headline: "One thing worth a second look", blocks: [Block(title: "Configuration profile (could not read contents)", body: "A .mobileconfig file can change system settings, network routing, or trusted certificates on your Mac. Do not install it unless your workplace or school asked you to.")], limits: limits, summary: nil)
        }
        var blocks: [Block] = FileInspector.filenameWarnings(for: url)
        var flagged = blocks.count
        let display = (dict["PayloadDisplayName"] as? String).map { FileInspector.clean($0).trimmingCharacters(in: .whitespacesAndNewlines) }
        let org = (dict["PayloadOrganization"] as? String).map { FileInspector.clean($0).trimmingCharacters(in: .whitespacesAndNewlines) }
        var info: [String] = []
        if let d = display, !d.isEmpty { info.append("Name: " + String(d.prefix(80))) }
        if let o = org, !o.isEmpty { info.append("Claims to be from: " + String(o.prefix(80))) }
        let payloads = dict["PayloadContent"] as? [[String: Any]] ?? []
        info.append("Settings groups inside: \(payloads.count)")
        blocks.append(Block(title: "Apple configuration profile", body: info.joined(separator: " · ") + ". Anyone can write any organization name into a profile."))
        let types = payloads.compactMap { ($0["PayloadType"] as? String)?.lowercased() }
        if types.contains(where: { $0.contains("security.root") || $0.contains("security.pkcs") || $0.contains("security.pem") }) {
            blocks.append(Block(title: "Installs a trusted certificate", body: "This profile adds a security certificate to your Mac. A rogue root certificate lets whoever controls it read encrypted web traffic.")); flagged += 1
        }
        if types.contains(where: { $0.contains("mdm") }) {
            blocks.append(Block(title: "Enrolls this Mac in remote management (MDM)", body: "Device management lets an administrator install apps, read settings, or lock your Mac remotely. Only install this for a work or school Mac.")); flagged += 1
        }
        if types.contains(where: { $0.contains("dns") || $0.contains("proxy") || $0.contains("vpn") || $0.contains("webcontent-filter") }) {
            blocks.append(Block(title: "Changes your network, DNS, proxy, or VPN", body: "This profile can route your internet traffic through another server. Do not install unless you expect it from a trusted provider.")); flagged += 1
        }
        func hasMCXBrowserForce(_ obj: Any, depth: Int = 0) -> Bool {
            guard depth < 8 else { return false }
            if let d = obj as? [String: Any] {
                for (k, v) in d {
                    let lk = k.lowercased()
                    if lk == "extensioninstallforcelist" || lk == "extensionsettings" || lk == "com.google.chrome" || lk == "com.brave.browser" || lk == "com.microsoft.edge" || lk == "com.apple.safari" {
                        return true
                    }
                    if hasMCXBrowserForce(v, depth: depth + 1) { return true }
                }
            } else if let arr = obj as? [Any] {
                return arr.contains { hasMCXBrowserForce($0, depth: depth + 1) }
            }
            return false
        }
        let hasBrowserPolicy = types.contains(where: { $0.contains("managedclient.preferences") || $0.contains("google.chrome") || $0.contains("microsoft.edge") || $0.contains("brave.browser") })
            || payloads.contains { hasMCXBrowserForce($0) }
        if hasBrowserPolicy {
            blocks.append(Block(title: "Changes browser policies or forces extensions", body: "This profile modifies browser management settings (such as forced extensions or locked search/homepage settings). Malicious profiles often use this to hijack Chrome, Safari, or Edge.")); flagged += 1
        }
        if flagged == 0 {
            blocks.append(Block(title: "Changes Mac settings if installed", body: "Configuration profiles change system settings in System Settings. Only install profiles from someone you trust.")); flagged = 1
        }
        let headline = flagged == 1 ? "One thing worth a second look" : "\(flagged) things worth a second look"
        let summary = "Heed looked at " + FileInspector.clean(name) + ":\n" + blocks.map { "- " + $0.title + ": " + $0.body }.joined(separator: "\n") + "\n(" + headline + " " + limits + ")"
        return Outcome(empty: false, mode: "file", headline: headline, blocks: blocks, limits: limits, summary: summary)
    }

    func checkMobileConfig(url: URL) {
        let op = nextOperation(busy: true)
        showingFile = true; lastCheckedText = nil; text = ""; outcome = nil
        note = "Reading configuration profile " + url.lastPathComponent + " on this Mac…"
        DispatchQueue.global(qos: .userInitiated).async {
            let result = Self.inspectMobileConfig(url: url)
            DispatchQueue.main.async {
                guard self.operationToken == op else { return }
                self.busy = false; self.showSetup = false; self.showAfter = false; self.showPrivacy = false; self.showHelp = false
                self.outcome = result
                self.note = "Read " + url.lastPathComponent + " on this Mac. Nothing was installed."
                self.announce(result.headline ?? self.note)
            }
        }
    }

    /// Reads the target address inside a .webloc (macOS plist) or .url (Windows INI) shortcut without opening it.
    static func readWebShortcut(url: URL) -> String? {
        guard let data = FileInspector.safeReadData(url: url, limit: 65_536), !data.isEmpty else { return nil }
        if url.pathExtension.lowercased() == "webloc",
           let dict = try? PropertyListSerialization.propertyList(from: data, options: [], format: nil) as? [String: Any],
           let target = dict["URL"] as? String {
            let trimmed = target.trimmingCharacters(in: .whitespacesAndNewlines)
            return trimmed.isEmpty ? nil : String(trimmed.prefix(4000))
        }
        if let s = String(data: data, encoding: .utf8) ?? String(data: data, encoding: .isoLatin1) {
            for line in s.replacingOccurrences(of: "\r", with: "").split(separator: "\n") {
                let t = line.trimmingCharacters(in: .whitespaces)
                if t.lowercased().hasPrefix("url=") {
                    let target = String(t.dropFirst(4)).trimmingCharacters(in: .whitespaces)
                    if !target.isEmpty { return String(target.prefix(4000)) }
                }
            }
        }
        return nil
    }

    func checkWebShortcut(url: URL) {
        let op = nextOperation(busy: true)
        showingFile = false; text = ""; outcome = nil
        note = "Reading shortcut " + url.lastPathComponent + " on this Mac…"
        let nameWarns = FileInspector.filenameWarnings(for: url)
        DispatchQueue.global(qos: .userInitiated).async {
            let target = Self.readWebShortcut(url: url)
            DispatchQueue.main.async {
                guard self.operationToken == op else { return }
                self.busy = false
                guard let target = target else { self.note = "Heed could not find a web address inside " + url.lastPathComponent + "."; return }
                self.text = target; self.check()
                let warnPrefix = nameWarns.isEmpty ? "" : "Notice: " + nameWarns.map(\.title).joined(separator: "; ") + ". "
                self.note = warnPrefix + "This shortcut file (" + url.lastPathComponent + ") points to this address. Heed read it locally and opened nothing."
                self.announce(self.outcome?.headline ?? self.note)
            }
        }
    }

    struct HTMLReading {
        var text: String
        var hasPasswordForm: Bool
        var hasScript: Bool
        var copiesText: Bool
        var formActions: [String]
    }

    /// Reads an attached .html/.htm page as plain text (never rendering or running scripts) to catch HTML-smuggling login traps.
    static func readHTMLFile(url: URL) -> HTMLReading? {
        guard let raw = readTextFile(url: url, limit: 200_000) else { return nil }
        let sample = String(raw.prefix(60_000))
        let hasPasswordForm = sample.range(of: #"<input\b[^>]{0,300}\btype\s*=\s*["']?password\b"#, options: [.regularExpression, .caseInsensitive]) != nil
        let hasScript = sample.range(of: #"<script\b|\bonload\s*=|\bjavascript:"#, options: [.regularExpression, .caseInsensitive]) != nil
        let copiesText = sample.range(of: #"\bclipboard\s*\??\.\s*write(?:Text)?\s*\(|\bexecCommand\s*\(\s*[\"']copy|\bclipboardData\s*\.\s*setData\s*\("#, options: [.regularExpression, .caseInsensitive]) != nil
        var formActions: [String] = []
        if let re = try? NSRegularExpression(pattern: #"<form\b[^>]{0,400}\baction\s*=\s*["']([^"']{1,500})["']"#, options: [.caseInsensitive]) {
            let range = NSRange(sample.startIndex..., in: sample)
            for m in re.matches(in: sample, range: range) where m.numberOfRanges > 1 {
                if let r = Range(m.range(at: 1), in: sample) {
                    let act = String(sample[r]).trimmingCharacters(in: .whitespacesAndNewlines)
                    if act.lowercased().hasPrefix("http://") || act.lowercased().hasPrefix("https://"), !formActions.contains(act) { formActions.append(act) }
                }
            }
        }
        var cleaned = sample
        cleaned = cleaned.replacingOccurrences(of: #"<style\b[\s\S]{0,12000}?</style>"#, with: " ", options: [.regularExpression, .caseInsensitive])
        cleaned = cleaned.replacingOccurrences(of: #"<script\b[\s\S]{0,20000}?</script>"#, with: " ", options: [.regularExpression, .caseInsensitive])
        cleaned = cleaned.replacingOccurrences(of: #"<a\b[^>]{0,400}\bhref\s*=\s*["']([^"']{1,500})["'][^>]{0,400}>"#, with: " $1 ", options: [.regularExpression, .caseInsensitive])
        cleaned = cleaned.replacingOccurrences(of: #"<[^>]{1,400}>"#, with: " ", options: .regularExpression)
        for (e, v) in [("&nbsp;", " "), ("&amp;", "&"), ("&lt;", "<"), ("&gt;", ">"), ("&quot;", "\""), ("&#39;", "'"), ("&plus;", "+"), ("&ldquo;", "\""), ("&rdquo;", "\""), ("&lsquo;", "'"), ("&rsquo;", "'")] {
            cleaned = cleaned.replacingOccurrences(of: e, with: v, options: .caseInsensitive)
        }
        if let re = try? NSRegularExpression(pattern: "&#(x[0-9a-f]{1,6}|[0-9]{1,7});", options: [.caseInsensitive]) {
            for m in re.matches(in: cleaned, range: NSRange(cleaned.startIndex..., in: cleaned)).reversed() {
                guard let whole = Range(m.range, in: cleaned), let part = Range(m.range(at: 1), in: cleaned) else { continue }
                let n = cleaned[part].lowercased()
                let code = n.hasPrefix("x") ? UInt32(n.dropFirst(), radix: 16) : UInt32(n)
                let shown = code.flatMap { $0 >= 32 ? Unicode.Scalar($0) : nil }.map { String(Character($0)) } ?? " "
                cleaned.replaceSubrange(whole, with: shown)
            }
        }
        cleaned = cleaned.replacingOccurrences(of: #"[ \t]{2,}"#, with: " ", options: .regularExpression).trimmingCharacters(in: .whitespacesAndNewlines)
        let extra = formActions.filter { !cleaned.contains($0) }
        if !extra.isEmpty { cleaned = (cleaned.isEmpty ? "" : cleaned + "\n") + extra.joined(separator: "\n") }
        return HTMLReading(text: String(cleaned.prefix(5000)), hasPasswordForm: hasPasswordForm, hasScript: hasScript, copiesText: copiesText, formActions: formActions)
    }

    func checkHTMLFile(url: URL) {
        let op = nextOperation(busy: true)
        showingFile = false; text = ""; outcome = nil
        let kind = url.pathExtension.lowercased() == "svg" ? "SVG" : "HTML"
        note = "Reading " + url.lastPathComponent + " as plain text on this Mac…"
        let checker = self.engine
        DispatchQueue.global(qos: .userInitiated).async {
            let html = Self.readHTMLFile(url: url)
            let base = html.flatMap { $0.text.isEmpty ? nil : checker?.run($0.text) }
            let nameWarns = FileInspector.filenameWarnings(for: url)
            DispatchQueue.main.async {
                guard self.operationToken == op else { return }
                self.busy = false
                guard let html = html else { self.note = "Heed could not read " + url.lastPathComponent + "."; return }
                var blocks: [Block] = nameWarns
                var extraFlags = nameWarns.count
                if html.hasPasswordForm {
                    let target = html.formActions.first.map { " Its form sends what you type to " + $0 + "." } ?? ""
                    blocks.append(Block(title: "Password form inside a saved " + kind + " file", body: "This attached " + kind + " file contains a password box." + target + " Real sign-in pages live on the company’s own website, not inside a file sent to you."))
                    extraFlags += 1
                }
                if html.hasScript {
                    blocks.append(Block(title: "Embedded script inside this " + kind + " file", body: "Opening an " + kind + " attachment in a browser lets its scripts run automatically. Be careful with " + kind + " files you were not expecting." + (html.copiesText ? " One of them can put text on your clipboard. Many pages do that for a Copy button, but don’t paste it into Run or Terminal." : "")))
                    extraFlags += 1
                }
                if let b = base, let baseBlocks = b.blocks {
                    let keep = (b.headline ?? "").contains("Nothing stood out") || (b.headline ?? "").contains("need a bit more") ? [] : baseBlocks
                    blocks.append(contentsOf: keep)
                }
                if blocks.isEmpty && !html.text.isEmpty {
                    self.text = html.text; self.check()
                    self.note = "Read " + url.lastPathComponent + " as plain text on this Mac. Nothing was opened or run."
                } else {
                    self.showingFile = true; self.text = ""; self.showSetup = false; self.showAfter = false; self.showPrivacy = false; self.showHelp = false
                    let headline: String
                    if extraFlags > 0 {
                        let baseHasFlags = base != nil && !((base?.headline ?? "").contains("Nothing stood out") || (base?.headline ?? "").contains("need a bit more"))
                        headline = (extraFlags + (baseHasFlags ? 1 : 0)) == 1 ? "One thing worth a second look" : "\(extraFlags + (baseHasFlags ? 1 : 0)) things worth a second look"
                    } else { headline = base?.headline ?? "Nothing stood out. That doesn’t mean it’s genuine." }
                    let limits = "Heed read this " + kind + " file as plain text without opening it or running scripts. Finding nothing does not mean it is safe to open."
                    let summary = "Heed looked at " + FileInspector.clean(url.lastPathComponent) + ":\n" + blocks.map { "- " + $0.title + ": " + $0.body }.joined(separator: "\n") + "\n(" + headline + " " + limits + ")"
                    self.outcome = Outcome(empty: false, mode: "file", headline: headline, blocks: blocks, limits: limits, summary: summary)
                    self.note = "Read " + url.lastPathComponent + " as plain text on this Mac. Nothing was opened or run."
                }
                self.announce(self.outcome?.headline ?? self.note)
            }
        }
    }

    /// Reads SUMMARY, DESCRIPTION, LOCATION, URL and ORGANIZER from a .ics calendar invite without adding it to Calendar.
    static func readCalendarFile(url: URL) -> String? {
        guard let raw = readTextFile(url: url, limit: 200_000) else { return nil }
        let unfolded = raw.replacingOccurrences(of: "\r\n", with: "\n").replacingOccurrences(of: #"\n[ \t]"#, with: "", options: .regularExpression)
        var parts: [String] = []
        let keys = ["SUMMARY", "DESCRIPTION", "LOCATION", "URL", "ORGANIZER"]
        for line in unfolded.split(separator: "\n") {
            guard let colon = line.firstIndex(of: ":") else { continue }
            let rawKey = String(line[..<colon]).uppercased()
            let key = rawKey.split(separator: ";").first.map(String.init) ?? rawKey
            guard keys.contains(key) else { continue }
            var val = String(line[line.index(after: colon)...]).trimmingCharacters(in: .whitespacesAndNewlines)
            val = val.replacingOccurrences(of: "\\n", with: "\n").replacingOccurrences(of: "\\,", with: ",").replacingOccurrences(of: "\\;", with: ";").replacingOccurrences(of: "\\\\", with: "\\")
            if key == "ORGANIZER" { val = val.replacingOccurrences(of: "mailto:", with: "", options: .caseInsensitive) }
            if !val.isEmpty { parts.append(val) }
        }
        let joined = parts.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
        return joined.isEmpty ? nil : String(joined.prefix(5000))
    }

    func checkCalendarFile(url: URL) {
        let op = nextOperation(busy: true)
        showingFile = false; text = ""; outcome = nil
        note = "Reading calendar invite " + url.lastPathComponent + " on this Mac…"
        DispatchQueue.global(qos: .userInitiated).async {
            let content = Self.readCalendarFile(url: url)
            DispatchQueue.main.async {
                guard self.operationToken == op else { return }
                self.busy = false
                guard let content = content else { self.note = "Heed could not find readable details in " + url.lastPathComponent + "."; return }
                self.text = content; self.check()
                self.note = "Read calendar invite " + url.lastPathComponent + " on this Mac. Nothing was added to your calendar."
                self.announce(self.outcome?.headline ?? self.note)
            }
        }
    }

    func checkPDF(url: URL) {
        let op = nextOperation(busy: true)
        showingFile = false; text = ""; outcome = nil
        note = "Reading " + url.lastPathComponent + " on this Mac…"
        DispatchQueue.global(qos: .userInitiated).async {
            let reading = PictureReader.readPDF(url: url)
            DispatchQueue.main.async {
                guard self.operationToken == op else { return }
                self.busy = false
                guard let reading = reading else { self.note = "Heed could not read " + url.lastPathComponent + ". It may be damaged."; return }
                if reading.isLocked {
                    self.showingFile = true; self.lastCheckedText = nil; self.text = ""
                    self.showSetup = false; self.showAfter = false; self.showPrivacy = false; self.showHelp = false
                    let b = Block(title: "Locked with a password", body: "This PDF is password-protected, so Heed cannot read inside it before you open it. A password sent along with an unexpected invoice or document is a known way to slip past security checks.")
                    let limits = "Heed did not open this PDF or try any password."
                    self.outcome = Outcome(empty: false, mode: "file", headline: "One thing worth a second look", blocks: [b], limits: limits, summary: "Heed looked at \(FileInspector.clean(url.lastPathComponent)):\n- \(b.title): \(b.body)\n(One thing worth a second look \(limits))")
                    self.note = "Checked " + url.lastPathComponent + " on this Mac. Nothing was opened or run."
                    self.announce("One thing worth a second look")
                    return
                }
                guard reading.text.filter({ $0.isLetter || $0.isNumber }).count >= 3 else {
                    self.note = "Heed could not find readable words or links in " + url.lastPathComponent + "."
                    return
                }
                self.text = reading.text; self.check()
                var detail = "Read " + url.lastPathComponent
                if reading.totalPages > reading.pagesRead { detail += " (first \(reading.pagesRead) of \(reading.totalPages) pages)" }
                detail += " on this Mac"
                if reading.hasQR { detail += ", including a QR code" }
                else if reading.usedOCR { detail += " using on-device text reading" }
                self.note = detail + ". Nothing was opened or run."
                self.announce(self.outcome?.headline ?? self.note)
            }
        }
    }

    /// Reads up to 200 KB of a plain text or .eml file on this Mac so you can drop an email straight from Mail.
    static func readTextFile(url: URL, limit: Int = 200_000) -> String? {
        guard let data = FileInspector.safeReadData(url: url, limit: limit), !data.isEmpty else { return nil }
        let s = String(data: data, encoding: .utf8) ?? String(data: data, encoding: .isoLatin1)
        let trimmed = s?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return trimmed.isEmpty ? nil : trimmed
    }

    func checkTextFile(url: URL) {
        let op = nextOperation(busy: true)
        showingFile = false; text = ""; outcome = nil
        note = "Reading " + url.lastPathComponent + " on this Mac…"
        DispatchQueue.global(qos: .userInitiated).async {
            let content = Self.readTextFile(url: url)
            DispatchQueue.main.async {
                guard self.operationToken == op else { return }
                self.busy = false
                guard let content = content else { self.note = "Heed could not find readable text in " + url.lastPathComponent + "."; return }
                self.text = content; self.check()
                self.note = "Read " + url.lastPathComponent + " on this Mac. Nothing was opened or run."
                self.announce(self.outcome?.headline ?? self.note)
            }
        }
    }

    /// Writes down what is said in a voice note or recording you choose, on this Mac, then checks the words. Nothing is saved or sent.
    func transcribeFile(url: URL) {
        guard FileInspector.entryKind(at: url.path) == .regular else {
            note = "Heed could not read that recording."
            return
        }
        guard SpeechEngine.supportsOnDevice else {
            note = "On-device speech recognition isn’t available on this Mac, so Heed cannot write down voice notes here. The rest of Heed still works."
            return
        }
        let op = nextOperation(busy: true)
        showingFile = false; text = ""; outcome = nil
        note = "Writing down " + url.lastPathComponent + " on this Mac… this can take a little while."
        Task {
            do {
                let words = try await SpeechEngine.make(localeId: speechLocaleId).transcribe(file: url)
                await MainActor.run {
                    guard self.operationToken == op else { return }
                    self.busy = false
                    if words.filter({ $0.isLetter }).count >= 3 {
                        self.text = words; self.check()
                        self.note = "These words were written from the recording on this Mac and may contain mistakes. Heed checks what is said, not whether a voice is real."
                    } else { self.note = "Heed could not hear words in that recording." }
                    self.announce(self.outcome?.headline ?? self.note)
                }
            } catch {
                await MainActor.run {
                    guard self.operationToken == op else { return }
                    self.busy = false
                    if case SpeechError.permissionDenied = error {
                        self.note = "Heed needs Speech Recognition permission to write down voice notes on this Mac. You can allow it in System Settings, Privacy and Security, Speech Recognition."
                    } else if case SpeechError.onDeviceUnavailable = error {
                        self.note = "On-device speech recognition isn’t available on this Mac. You can enable Dictation in System Settings, Keyboard."
                    } else {
                        self.note = "Heed could not read that recording. It may be damaged or in a format macOS cannot open."
                    }
                }
            }
        }
    }

    /// The magnifier: you drag a box around any part of the screen with the Mac's own crosshair, and Heed reads what is inside.
    /// It looks once, only at the box you draw, and keeps nothing. macOS asks for Screen Recording permission the first time.
    enum LookTarget { case part, window, whole }
    func lookAtScreen(_ target: LookTarget = .part) {
        if !Access.screen { note = ""; showSetup = true; return }
        let op = nextOperation(busy: true)
        let path = NSTemporaryDirectory() + "heed-look-" + UUID().uuidString + ".png"
        switch target {
        case .part: note = "Drag a box around what you want Heed to look at. Press Esc to cancel."
        case .window: note = "Click the window you want Heed to look at (for a browser tab, click the window showing that tab). Press Esc to cancel."
        case .whole: note = "Looking at the whole screen in a moment…"
        }
        NotificationCenter.default.post(name: .heedWillCapture, object: nil)
        DispatchQueue.global(qos: .userInitiated).async {
            let task = Process()
            task.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture")
            switch target {
            case .part: task.arguments = ["-i", "-s", "-x", path]
            case .window: task.arguments = ["-i", "-w", "-o", "-x", path]
            case .whole: task.arguments = ["-x", "-T", "1", path]
            }
            try? task.run(); task.waitUntilExit()
            let image = NSImage(contentsOfFile: path)
            try? FileManager.default.removeItem(atPath: path)
            DispatchQueue.main.async {
                NotificationCenter.default.post(name: .heedPickerDone, object: nil)
                guard self.operationToken == op else { return }
                self.busy = false
                if let image = image, image.isValid { self.checkPicture(image) }
                else { self.note = "Nothing was captured. If you drew a box, allow Heed in System Settings, Privacy and Security, Screen Recording, then try again." }
            }
        }
    }

    /// Looks at a downloaded app, installer or disk image with Apple's own tools. Nothing is opened or run.
    func checkFile(url: URL) {
        let op = nextOperation(busy: true)
        copied = false; showingFile = true; text = ""; outcome = nil
        note = "Looking at " + url.lastPathComponent + " on this Mac…"
        let checker = self.engine
        DispatchQueue.global(qos: .userInitiated).async {
            let result = FileInspector.inspect(url, addressCheck: { checker?.run($0) }, zipCheck: { checker?.zip(tail: $0, size: $1) })
            DispatchQueue.main.async {
                guard self.operationToken == op else { return }
                self.busy = false; self.showSetup = false; self.showAfter = false; self.showPrivacy = false; self.showHelp = false; self.outcome = result
                self.note = "Checked " + url.lastPathComponent + ". Nothing was opened or run."
                self.announce(result.headline ?? self.note)
            }
        }
    }

    func chooseFile() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        panel.message = "Choose a picture (such as a screenshot), a PDF, an email (.eml) or text file, a voice note, or a downloaded zip, app, disk image or installer. Heed looks at it on this Mac and never opens or runs it."
        pickerOpen = true
        let picked = panel.runModal()
        pickerOpen = false
        NotificationCenter.default.post(name: .heedPickerDone, object: nil)
        if picked == .OK, let url = panel.url { checkAnything(url: url) }
    }

    @Published var planCopied = false
    @Published var showAfter = false
    @Published var showPrivacy = false
    @Published var easyOn = UserDefaults.standard.bool(forKey: "heed-easy") { didSet { UserDefaults.standard.set(easyOn, forKey: "heed-easy") } }
    @Published var showSetup = false
    @Published var dockOn = UserDefaults.standard.bool(forKey: "heed-dock") { didSet {
        UserDefaults.standard.set(dockOn, forKey: "heed-dock")
        NSApp.setActivationPolicy(dockOn ? .regular : .accessory)
        if dockOn { NSApp.activate(ignoringOtherApps: true) }
    } }
    private var syncingLogin = false
    @Published var loginOn: Bool = SMAppService.mainApp.status == .enabled { didSet {
        guard !syncingLogin else { return }
        do { if loginOn { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() } }
        catch { DispatchQueue.main.async { self.syncingLogin = true; self.loginOn = SMAppService.mainApp.status == .enabled; self.syncingLogin = false; self.note = "Heed could not change this. You can also do it in System Settings, General, Login Items." } }
    } }
    /// How big the panel under the menu bar icon is. Picked in Settings, or dragged by its corner.
    @Published var panelSize: NSSize = UserDefaults.standard.string(forKey: "heed-panel-size").map(NSSizeFromString).flatMap { $0.width >= 400 ? $0 : nil } ?? Model.panelSizes[1].size {
        didSet { UserDefaults.standard.set(NSStringFromSize(panelSize), forKey: "heed-panel-size") }
    }
    static let panelSizes: [(name: String, size: NSSize)] = [("Compact", NSSize(width: 400, height: 560)), ("Comfortable", NSSize(width: 460, height: 660)), ("Large", NSSize(width: 560, height: 780))]
    /// The panel hangs from its middle, so it grows both ways: the width moves twice as far as the mouse.
    static func dragged(_ start: NSSize, from a: NSPoint, to b: NSPoint, tallest: CGFloat) -> NSSize {
        NSSize(width: min(max(start.width + 2 * (b.x - a.x), 400), 760), height: min(max(start.height + (a.y - b.y), 560), max(tallest, 560)))
    }
    @Published var redirectsOn = UserDefaults.standard.bool(forKey: "heed-redirects-on") { didSet { UserDefaults.standard.set(redirectsOn, forKey: "heed-redirects-on") } }
    @Published var tracing = false
    @Published var domainAgeOn = UserDefaults.standard.bool(forKey: "heed-domain-age-on") { didSet { UserDefaults.standard.set(domainAgeOn, forKey: "heed-domain-age-on") } }
    @Published var checkingAge = false
    @Published var speechLocaleId = UserDefaults.standard.string(forKey: "heed-speech-locale") ?? "en-US" { didSet { UserDefaults.standard.set(speechLocaleId, forKey: "heed-speech-locale") } }

    /// Only when you press "How old is this site?" and have switched on RDAP domain-age lookup in Settings -> Extras.
    func checkDomainAge() {
        guard let url = firstLink, !checkingAge else { return }
        let op = nextOperation()
        checkingAge = true; note = "Checking public registration age (RDAP)…"
        Task {
            let summary = await DomainAgeChecker().lookup(url: url)
            await MainActor.run {
                guard self.operationToken == op else { return }
                self.checkingAge = false
                self.note = summary
                self.announce(summary)
            }
        }
    }

    func saveFamilyCardPDF() {
        pickerOpen = true
        FamilyCardPDF.saveWithPanel { [weak self] msg in
            guard let self = self else { return }
            self.pickerOpen = false
            NotificationCenter.default.post(name: .heedPickerDone, object: nil)
            if let msg = msg { self.note = msg; self.announce(msg) }
        }
    }

    /// Normalizes literal WHATWG http(s) backslashes in the authority to forward slashes
    /// so `https://evil.example\@paypal.com/login` resolves host `evil.example` (while preserving
    /// already-encoded `%5c` in userinfo so `https://paypal.com%5c@evil.example/login` keeps `evil.example`).
    static func normalizeWebURLString(_ raw: String) -> String {
        let low = raw.lowercased()
        guard low.hasPrefix("http://") || low.hasPrefix("https://") else { return raw }
        let schemeEnd = low.hasPrefix("https://") ? raw.index(raw.startIndex, offsetBy: 8) : raw.index(raw.startIndex, offsetBy: 7)
        let tail = raw[schemeEnd...]
        let endIdx = tail.firstIndex(where: { $0 == "/" || $0 == "?" || $0 == "#" }) ?? tail.endIndex
        let auth = String(tail[..<endIdx]).replacingOccurrences(of: "\\", with: "/")
        return String(raw[..<schemeEnd]) + auth + String(tail[endIdx...])
    }

    static func normalizedWebURL(_ url: URL) -> URL {
        let raw = url.absoluteString
        let fixed = normalizeWebURLString(raw)
        return fixed == raw ? url : (URL(string: fixed) ?? url)
    }

    /// The first web link in what you gave Heed, if any (handles user@host, backslashes, bracketed IPv6, and pasted defanged hxxps://...[.]... links).
    var firstLink: URL? {
        // Explicit http(s):// regex first so `NSDataDetector` neither mangles literal `\` nor drops `brand.com@evil.example` links.
        if let re = try? NSRegularExpression(pattern: #"\bhttps?://(?:\[[0-9a-fA-F:]+\]|[^\s"'<>)]+)[^\s"'<>)]*"#, options: [.caseInsensitive]),
           let m = re.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
           let r = Range(m.range, in: text) {
            let trimmed = String(text[r]).trimmingCharacters(in: CharacterSet(charactersIn: ".,;:!?"))
            if let u = URL(string: Self.normalizeWebURLString(trimmed)),
               let h = u.host, !RedirectTracer.hasUnsafeHostChars(h) {
                return u
            }
        }
        if let det = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue) {
            let r = NSRange(text.startIndex..., in: text)
            for m in det.matches(in: text, options: [], range: r) {
                if let u = m.url, ["http", "https"].contains(u.scheme?.lowercased() ?? "") {
                    let candidate: URL
                    if let sr = Range(m.range, in: text) {
                        let rawMatch = String(text[sr])
                        if (rawMatch.lowercased().hasPrefix("http://") || rawMatch.lowercased().hasPrefix("https://")),
                           let fixed = URL(string: Self.normalizeWebURLString(rawMatch)) {
                            candidate = fixed
                        } else {
                            candidate = Self.normalizedWebURL(u)
                        }
                    } else {
                        candidate = Self.normalizedWebURL(u)
                    }
                    if let h = candidate.host, !RedirectTracer.hasUnsafeHostChars(h) { return candidate }
                }
            }
        }
        if let re = try? NSRegularExpression(pattern: #"\bhxxps?://[^\s"'<>)\]]+"#, options: [.caseInsensitive]),
           let m = re.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
           let r = Range(m.range, in: text) {
            var raw = String(text[r])
            if raw.lowercased().hasPrefix("hxxps://") { raw = "https://" + raw.dropFirst(8) }
            else if raw.lowercased().hasPrefix("hxxp://") { raw = "http://" + raw.dropFirst(7) }
            raw = raw.replacingOccurrences(of: "[.]", with: ".").replacingOccurrences(of: "(.)", with: ".")
            if let u = URL(string: Self.normalizeWebURLString(raw)),
               let h = u.host, !RedirectTracer.hasUnsafeHostChars(h) { return u }
        }
        return nil
    }

    /// Defangs ALL http(s):// schemes and authority segments (including user@host and wrapped inner URLs)
    /// so messaging apps (iMessage, Mail, Slack) won't turn any part of it into a clickable link.
    static func defang(_ url: URL) -> String {
        var s = normalizedWebURL(url).absoluteString
        if let re = try? NSRegularExpression(pattern: #"https?://([^/?#&\s]+)"#, options: [.caseInsensitive]) {
            let matches = re.matches(in: s, range: NSRange(s.startIndex..., in: s))
            for m in matches.reversed() {
                guard let fullR = Range(m.range, in: s), let authR = Range(m.range(at: 1), in: s) else { continue }
                let full = String(s[fullR])
                let scheme = full.lowercased().hasPrefix("https://") ? "hxxps://" : "hxxp://"
                let auth = String(s[authR]).replacingOccurrences(of: ".", with: "[.]")
                s.replaceSubrange(fullR, with: scheme + auth)
            }
        }
        return s
    }

    private static func classifyHost(_ rawHost: String) -> (isIP: Bool, prefix: String, site: String) {
        if rawHost.contains(":") || rawHost.range(of: #"^\d{1,3}(\.\d{1,3}){3}$"#, options: .regularExpression) != nil {
            return (true, "", rawHost)
        }
        let parts = rawHost.split(separator: ".")
        guard parts.count >= 2 else { return (false, "", rawHost) }
        let last2 = parts.suffix(2).joined(separator: ".")
        let twoPart = Set(["co.uk", "org.uk", "ac.uk", "gov.uk", "com.au", "net.au", "org.au", "co.nz", "co.jp", "com.br", "com.mx", "co.in", "co.za", "co.kr", "com.tw", "com.sg", "com.hk"])
        let sharedHosts = Set(["pages.dev", "vercel.app", "netlify.app", "web.app", "firebaseapp.com", "github.io", "gitlab.io", "trycloudflare.com", "ngrok-free.app", "ngrok.io", "duckdns.org", "weebly.com", "wixsite.com", "blogspot.com", "notion.site", "canva.site", "carrd.co", "herokuapp.com", "azurewebsites.net", "workers.dev"])
        let site = (parts.count >= 3 && (twoPart.contains(last2) || sharedHosts.contains(last2))) ? parts.suffix(3).joined(separator: ".") : last2
        let prefix = rawHost == site ? "" : String(rawHost.dropLast(site.count))
        return (false, prefix, site)
    }

    private static let redirectParamNames = Set(["url", "u", "q", "redirect", "redirect_url", "redirect_uri", "target", "dest", "destination", "next", "to", "r", "link", "goto", "out"])

    /// Extracts the real owning site (unwrapping redirect query params and recognizing IP addresses & multi-tenant hosts).
    static func siteBreakdown(for url: URL) -> (label: String, prefix: String, site: String, via: String?)? {
        let normalized = normalizedWebURL(url)
        guard let rawHost = normalized.host?.lowercased().trimmingCharacters(in: CharacterSet(charactersIn: ".")),
              !rawHost.isEmpty, !RedirectTracer.hasUnsafeHostChars(rawHost) else { return nil }
        let outer = classifyHost(rawHost)
        if let items = URLComponents(url: normalized, resolvingAgainstBaseURL: false)?.queryItems {
            for item in items.prefix(20) {
                guard redirectParamNames.contains(item.name.lowercased()), let rawVal = item.value?.trimmingCharacters(in: .whitespacesAndNewlines), !rawVal.isEmpty else { continue }
                let candidate = rawVal.lowercased().hasPrefix("http://") || rawVal.lowercased().hasPrefix("https://")
                    ? rawVal : (rawVal.removingPercentEncoding ?? rawVal)
                guard candidate.lowercased().hasPrefix("http://") || candidate.lowercased().hasPrefix("https://"),
                      let innerURL = URL(string: normalizeWebURLString(candidate)),
                      let innerRaw = innerURL.host?.lowercased().trimmingCharacters(in: CharacterSet(charactersIn: ".")),
                      !innerRaw.isEmpty, !RedirectTracer.hasUnsafeHostChars(innerRaw) else { continue }
                let inner = classifyHost(innerRaw)
                if inner.site != outer.site {
                    let label = inner.isIP ? "REDIRECTS TO NUMBER" : "REDIRECTS TO"
                    return (label, inner.prefix, inner.site, outer.site)
                }
            }
        }
        if outer.isIP { return ("BARE NUMBER ADDRESS", "", outer.site, nil) }
        return ("REAL WEBSITE", outer.prefix, outer.site, nil)
    }

    private var defangGen = 0
    func copyDefangedLink() {
        guard let url = firstLink else { return }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(Self.defang(url), forType: .string)
        defangCopied = true
        defangGen += 1; let gen = defangGen
        DispatchQueue.main.asyncAfter(deadline: .now() + 3) { if self.defangGen == gen { self.defangCopied = false } }
        announce("Copied non-clickable link.")
    }

    /// Reads the current plain-words clues aloud calmly on this Mac using Apple's on-device voice.
    func toggleReadAloud() {
        if speaking { stopReadAloud(); return }
        guard let out = outcome, !out.empty else { return }
        var parts: [String] = []
        if let h = out.headline, !h.isEmpty { parts.append(h) }
        let blocks = easyOn ? Array((out.blocks ?? []).prefix(3)) : (out.blocks ?? [])
        for b in blocks.prefix(6) {
            parts.append(b.title + ". " + b.body)
        }
        let script = parts.joined(separator: " ")
        guard !script.isEmpty else { return }
        let del = SpeechDoneDelegate { [weak self] in
            DispatchQueue.main.async { self?.speaking = false }
        }
        speakerDelegate = del
        speaker.delegate = del
        let u = AVSpeechUtterance(string: script)
        u.rate = 0.48
        u.voice = AVSpeechSynthesisVoice(language: speechLocaleId) ?? AVSpeechSynthesisVoice(language: "en-US")
        speaking = true
        speaker.speak(u)
    }

    func stopReadAloud() {
        if speaker.isSpeaking { speaker.stopSpeaking(at: .immediate) }
        speaking = false
    }

    /// Only when you press the button and have switched this on in Setup.
    func traceLink() {
        guard let url = firstLink, !tracing else { return }
        let op = nextOperation()
        tracing = true; note = "Following the link's redirects…"
        Task {
            let stops = await RedirectTracer().trace(url)
            await MainActor.run {
                guard self.operationToken == op else { return }
                self.tracing = false
                let hops = stops.joined(separator: "  →  ")
                self.note = "Where it goes: " + hops + ". Heed only followed the redirects and opened nothing. Sites can show different things to different people, so this does not tell you whether the end is genuine."
                self.announce(self.note)
            }
        }
    }

    @Published var callAudioOn = UserDefaults.standard.bool(forKey: "heed-call-audio-on") { didSet { UserDefaults.standard.set(callAudioOn, forKey: "heed-call-audio-on") } }
    @Published var nudgeOn = UserDefaults.standard.bool(forKey: "heed-nudge-on") { didSet { UserDefaults.standard.set(nudgeOn, forKey: "heed-nudge-on") } }
    @Published var watchDownloadsOn = UserDefaults.standard.bool(forKey: "heed-watch-downloads") { didSet { UserDefaults.standard.set(watchDownloadsOn, forKey: "heed-watch-downloads") } }
    @Published var autoClearMinutes: Int = {
        if UserDefaults.standard.object(forKey: "heed-auto-clear-mins") != nil {
            return UserDefaults.standard.integer(forKey: "heed-auto-clear-mins")
        }
        return UserDefaults.standard.bool(forKey: "heed-auto-clear") ? 10 : 0
    }() { didSet { UserDefaults.standard.set(autoClearMinutes, forKey: "heed-auto-clear-mins"); UserDefaults.standard.set(autoClearMinutes > 0, forKey: "heed-auto-clear") } }
    @Published var startQuietly = UserDefaults.standard.bool(forKey: "heed-start-quietly") { didSet { UserDefaults.standard.set(startQuietly, forKey: "heed-start-quietly") } }
    @Published var keepOnTop = UserDefaults.standard.bool(forKey: "heed-keep-on-top") { didSet { UserDefaults.standard.set(keepOnTop, forKey: "heed-keep-on-top") } }
    @Published var screenOK = Access.screen
    @Published var micOK = Access.microphone
    func refreshAccess() {
        screenOK = Access.screen
        micOK = Access.microphone
        let curLogin = SMAppService.mainApp.status == .enabled
        if curLogin != loginOn { syncingLogin = true; loginOn = curLogin; syncingLogin = false }
    }

    private var copiedGen = 0
    func copySummary() {
        guard let summary = outcome?.summary else { return }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(summary, forType: .string)
        copied = true
        copiedGen += 1; let gen = copiedGen
        DispatchQueue.main.asyncAfter(deadline: .now() + 3) { if self.copiedGen == gen { self.copied = false } }
    }

    @Published var askCopied = false
    private var askGen = 0
    func copyAskNote() {
        guard let note = engine?.askNote(summary: outcome?.summary) else { return }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(note, forType: .string)
        askCopied = true
        if self.note.isEmpty { self.note = "Copied a note for someone you trust — paste it into Messages, Mail, or chat." }
        askGen += 1; let gen = askGen
        DispatchQueue.main.asyncAfter(deadline: .now() + 3) { if self.askGen == gen { self.askCopied = false } }
        announce("Note copied. Send it to someone you trust.")
    }

    private var planGen = 0
    func copyFamilyPlan() {
        guard let plan = engine?.familyPlan() else { return }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(plan, forType: .string)
        planCopied = true
        planGen += 1; let gen = planGen
        DispatchQueue.main.asyncAfter(deadline: .now() + 3) { if self.planGen == gen { self.planCopied = false } }
    }

    @Published var afterCopied = false
    private var afterGen = 0
    func copyAfterSteps() {
        guard let h = engine?.afterHelp() else { return }
        let body = h.groups.map { g in
            g.when + "\n" + g.steps.enumerated().map { "  \($0.offset + 1). \($0.element)" }.joined(separator: "\n")
        }.joined(separator: "\n\n")
        let full = "\(h.title)\n\n\(h.intro)\n\n\(body)\n\n\(h.report.text)\n\(h.elsewhere)"
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(full, forType: .string)
        afterCopied = true
        afterGen += 1; let gen = afterGen
        DispatchQueue.main.asyncAfter(deadline: .now() + 3) { if self.afterGen == gen { self.afterCopied = false } }
        announce("Recovery steps copied.")
    }

    @Published var answer: HeedAnswer?  // a built-in reply about Heed; Clear and New Check drop it too
    @Published var showHelp = false     // quick-tour help card; Clear and New Check drop it too
    @Published var clearToken = 0
    func clear() { operationToken += 1; if listening { stopListening(quiet: true) }; stopReadAloud(); busy = false; tracing = false; checkingAge = false; showAfter = false; showPrivacy = false; showSetup = false; showHelp = false; showingFile = false; lastCheckedText = nil; text = ""; outcome = nil; copied = false; defangCopied = false; planCopied = false; note = ""; answer = nil; clearToken += 1 }
}

private final class SpeechDoneDelegate: NSObject, AVSpeechSynthesizerDelegate {
    private let onDone: () -> Void
    init(_ onDone: @escaping () -> Void) { self.onDone = onDone }
    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) { onDone() }
    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) { onDone() }
}
