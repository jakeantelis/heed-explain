import SwiftUI
import AppKit
import AVFoundation
import ServiceManagement

// Near-black with a green cast and a fine grain. Light sea-green and a dark green for fills, a warm gold only for small accents.
/// Palette options for comparing looks. Chosen with the HEED_PALETTE environment variable (blue, forest, teal); blue is the default.
enum Palette {
    static let name = ProcessInfo.processInfo.environment["HEED_PALETTE"] ?? "teal"
    static func c(_ r: Double, _ g: Double, _ b: Double) -> Color { Color(red: r, green: g, blue: b) }
}

enum Look {
    // One flat system: near-black neutrals and a single accent. No gradients, no grain.
    static let canvas = Palette.name == "forest" ? Palette.c(0.039, 0.063, 0.051) : Palette.name == "teal" ? Palette.c(0.035, 0.067, 0.063) : Color(red: 0.043, green: 0.051, blue: 0.067)
    static let surface = Palette.name == "forest" ? Palette.c(0.067, 0.098, 0.082) : Palette.name == "teal" ? Palette.c(0.059, 0.102, 0.098) : Color(red: 0.071, green: 0.082, blue: 0.106)
    static let fill = Palette.name == "forest" ? Palette.c(0.090, 0.129, 0.110) : Palette.name == "teal" ? Palette.c(0.078, 0.137, 0.133) : Color(red: 0.094, green: 0.110, blue: 0.141)
    static let notice = Palette.name == "forest" ? Palette.c(0.067, 0.098, 0.082) : Palette.name == "teal" ? Palette.c(0.059, 0.102, 0.098) : Color(red: 0.075, green: 0.087, blue: 0.114)
    static let line = Color.white.opacity(0.08)
    static let ink = Color(red: 0.933, green: 0.945, blue: 0.945)
    static let muted = Palette.name == "forest" ? Palette.c(0.54, 0.60, 0.57) : Palette.name == "teal" ? Palette.c(0.54, 0.61, 0.60) : Color(red: 0.553, green: 0.584, blue: 0.647)
    /// Text and highlights.
    static let accent = Palette.name == "forest" ? Palette.c(0.247, 0.682, 0.494) : Palette.name == "teal" ? Palette.c(0.204, 0.702, 0.651) : Color(red: 0.271, green: 0.455, blue: 0.961)
    /// Solid fills behind white text (buttons).
    static let accentFill = Palette.name == "forest" ? Palette.c(0.122, 0.541, 0.369) : Palette.name == "teal" ? Palette.c(0.075, 0.541, 0.502) : Color(red: 0.271, green: 0.455, blue: 0.961)
    /// The logo tile.
    static let tile = Palette.name == "forest" ? Palette.c(0.090, 0.420, 0.290) : Palette.name == "teal" ? Palette.c(0.059, 0.420, 0.388) : Color(red: 0.169, green: 0.341, blue: 0.863)
    static let deepGreen = Color.clear
    static let gold = accent
}

/// A fine film grain, made once and tiled over the background.
enum Grain {
    static let tile: NSImage = {
        let n = 160
        let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: n, pixelsHigh: n, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        var g = SystemRandomNumberGenerator()
        for y in 0..<n { for x in 0..<n {
            let v = Int.random(in: 0...255, using: &g)
            rep.setColor(NSColor(calibratedWhite: CGFloat(v) / 255, alpha: 1), atX: x, y: y)
        } }
        let img = NSImage(size: NSSize(width: n, height: n)); img.addRepresentation(rep); return img
    }()
}

struct HeedButton: ButtonStyle {
    var prominent = false
    var compact = false
    @Environment(\.isEnabled) private var enabled
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: compact ? 12 : 13, weight: .medium))
            .lineLimit(1).minimumScaleFactor(0.7)
            .padding(.vertical, compact ? 6 : 10).padding(.horizontal, compact ? 12 : 10).frame(maxWidth: compact ? nil : .infinity)
            .foregroundColor(prominent ? Color.white : Look.ink)
            .background(Capsule().fill(prominent ? Look.accentFill : Color.white.opacity(0.03)))
            .overlay(Capsule().stroke(prominent ? Color.clear : Color.white.opacity(0.12), lineWidth: 1))
            .opacity(enabled ? (configuration.isPressed ? 0.78 : 1) : 0.45)
    }
}

extension Notification.Name {
    static let heedPickerDone = Notification.Name("heedPickerDone")
    static let heedWillCapture = Notification.Name("heedWillCapture")
}

/// The Heed mark: two tall pause bars with a small lens between them, which also reads as an H.
/// One drawing is used for the app icon, the window header and the menu bar, so they always match.
enum HeedMark {
    private static func ring(_ c: NSPoint, _ r: CGFloat, _ w: CGFloat) -> NSBezierPath {
        let p = NSBezierPath(ovalIn: NSRect(x: c.x - r - w / 2, y: c.y - r - w / 2, width: (r + w / 2) * 2, height: (r + w / 2) * 2))
        p.append(NSBezierPath(ovalIn: NSRect(x: c.x - r + w / 2, y: c.y - r + w / 2, width: (r - w / 2) * 2, height: (r - w / 2) * 2)))
        p.windingRule = .evenOdd; return p
    }
    /// A magnifying glass with two pause bars inside the lens: pause, then look closer.
    /// `main` colors the lens ring and handle, `bars` the pause bars; nil means the current fill color (menu bar template).
    static func glyph(in rect: NSRect, scale k: CGFloat = 1, main: NSColor? = nil, bars: NSColor? = nil) {
        let u = rect.width / 100 * k, c = NSPoint(x: rect.midX, y: rect.midY)
        let lens = NSPoint(x: c.x - 6 * u, y: c.y + 6 * u)
        (main ?? NSColor.black).setFill(); (main ?? NSColor.black).setStroke()
        if main == nil { NSGraphicsContext.current?.cgContext.saveGState() }
        let h = NSBezierPath(); h.move(to: NSPoint(x: lens.x + 17.7 * u, y: lens.y - 17.7 * u)); h.line(to: NSPoint(x: c.x + 26 * u, y: c.y - 26 * u))
        h.lineWidth = 9 * u; h.lineCapStyle = .round; h.stroke()
        ring(lens, 22 * u, 7 * u).fill()
        if main == nil { NSGraphicsContext.current?.cgContext.restoreGState() }
        (bars ?? main ?? NSColor.black).setFill()
        for dx in [-6.5, 6.5] {
            NSBezierPath(roundedRect: NSRect(x: lens.x + dx * u - 2.75 * u, y: lens.y - 11 * u, width: 5.5 * u, height: 22 * u), xRadius: 2.75 * u, yRadius: 2.75 * u).fill()
        }
    }
    /// The full-color tile (used for the app icon and the window header).
    static func tile(pixels: Int) -> NSImage {
        let n = CGFloat(pixels)
        let image = NSImage(size: NSSize(width: n, height: n), flipped: false) { rect in
            let inset = n * 0.098
            let t = rect.insetBy(dx: inset, dy: inset)
            let shape = NSBezierPath(roundedRect: t, xRadius: t.width * 0.225, yRadius: t.width * 0.225)
            NSColor(Look.tile).setFill(); shape.fill()
            glyph(in: t, scale: 1, main: NSColor.white, bars: NSColor.white)
            return true
        }
        return image
    }
    static func writePNG(_ image: NSImage, pixels: Int, to path: String) {
        guard let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0) else { return }
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
        image.draw(in: NSRect(x: 0, y: 0, width: pixels, height: pixels))
        NSGraphicsContext.restoreGraphicsState()
        try? rep.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: path))
    }
}

/// Made-up practice messages (example numbers and addresses only), so people can see how Heed works safely.
enum HeedExamples {
    struct Example { let title: String; let text: String }
    static let all = [
        Example(title: "A text from \"the bank\"", text: "URGENT: Your account has been suspended. Act now to avoid closure. Call 555-0100 immediately and verify your card number. Do not tell anyone."),
        Example(title: "A delivery notice", text: "Delivery notice: Your package is on hold. Pay the redelivery fee within 12 hours at https://parcel.redelivery-fee.example/pay or it will be returned."),
        Example(title: "\"Grandma, it's me\"", text: "Grandma it's me, I'm in trouble and need money right now. Please don't tell mom or dad. Buy gift cards and send me the codes.")
    ]
}

/// What Heed may use on this Mac. Every one is optional and Heed works without them.
enum Access {
    static var screen: Bool { CGPreflightScreenCaptureAccess() }
    static var microphone: Bool { AVCaptureDevice.authorizationStatus(for: .audio) == .authorized }
    static var microphoneAsked: Bool { AVCaptureDevice.authorizationStatus(for: .audio) != .notDetermined }
    static func openScreenSettings() { DragHelper.show(pane: "Privacy_ScreenCapture", label: "Screen Recording") }
    static func openMicrophoneSettings() { DragHelper.show(pane: "Privacy_Microphone", label: "Microphone") }
    /// Starts a fresh copy of Heed so a new Screen Recording permission takes effect, then quits this one.
    static func restart() {
        let task = Process(); task.executableURL = URL(fileURLWithPath: "/bin/sh")
        task.arguments = ["-c", "sleep 1; open \"\(Bundle.main.bundlePath)\""]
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
    private var listener: AnyObject?
    var pickerOpen = false
    let engine = Engine()

    /// Tells VoiceOver what just happened, in plain words. Used only after a button press, never while typing.
    func announce(_ message: String) {
        guard !message.isEmpty else { return }
        NSAccessibility.post(element: NSApp as Any, notification: .announcementRequested, userInfo: [.announcement: message, .priority: NSAccessibilityPriorityLevel.high.rawValue])
    }

    func check() {
        copied = false; showSetup = false; showAfter = false; showPrivacy = false
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { outcome = nil; return }
        outcome = engine?.run(text)
    }

    /// Reads the clipboard only when you press the button. Words first, then a copied picture such as a screenshot.
    func checkClipboard() {
        note = ""
        if let s = NSPasteboard.general.string(forType: .string), !s.isEmpty { text = s; check(); announce(outcome?.headline ?? "Checked. Nothing it knows to point out."); return }
        if let image = NSImage(pasteboard: NSPasteboard.general) { checkPicture(image); return }
        text = ""; check()
        note = "There is nothing copied that Heed can read."
    }

    /// Reads a picture you choose or drop. Everything happens on this Mac.
    func checkPicture(url: URL) {
        guard let image = NSImage(contentsOf: url) else { note = "Heed could not open that file as a picture."; return }
        checkPicture(image)
    }

    func checkPicture(_ image: NSImage) {
        busy = true; note = "Reading the picture on this Mac…"
        DispatchQueue.global(qos: .userInitiated).async {
            let reading = PictureReader.read(image)
            DispatchQueue.main.async {
                self.busy = false
                guard let reading = reading else { self.note = "Heed could not read that picture."; return }
                if let qr = reading.qr {
                    self.text = qr; self.check()
                    self.note = "This text was read from a QR code in your picture. A QR code is only a shortcut, and whoever made it chose where it leads."
                } else if reading.words.filter({ $0.isLetter || $0.isNumber }).count >= 3 {
                    self.text = reading.words; self.check()
                    self.note = "These words were read from your picture on this Mac and may contain mistakes."
                } else {
                    self.text = ""; self.check()
                    self.note = "Heed could not find a QR code or readable words in that picture."
                }
                self.announce(self.outcome?.headline ?? self.note)
            }
        }
    }


    /// Listen live: only when you press the button and macOS has allowed the microphone. Nothing is saved or sent.
    func toggleListening() {
        if listening { stopListening(); return }
        guard #available(macOS 26.0, *) else {
            note = "Listening live needs macOS 26 or newer (it uses Apple's on-device speech engine). The rest of Heed works on this Mac."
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
        guard #available(macOS 26.0, *) else { note = "Listening to a call needs macOS 26 or newer (it uses Apple's on-device speech engine)."; return }
        guard Access.screen else { note = ""; showSetup = true; return }
        beginListening(call: true)
    }

    private func beginListening(call: Bool = false) {
        guard #available(macOS 26.0, *) else { return }
        let live = LiveListener()
        live.onText = { [weak self] words in
            guard let self = self, self.listening else { return }
            self.showingFile = false; self.text = words; self.check()
        }
        listener = live; listening = true; showSetup = false; showAfter = false; showPrivacy = false; showingFile = false; outcome = nil; text = ""
        note = call ? "● Listening to the sound playing on this Mac. The words are written here and nothing is saved or sent. Tell anyone on the call that you are listening." : "● Listening… the words are written on this Mac and nothing is saved or sent. Tell anyone on the call that you are listening."
        Task {
            do { if call { try await live.startCallAudio() } else { try await live.start() } } catch {
                await MainActor.run { self.listening = false; self.listener = nil; self.note = call ? "Heed could not listen to this Mac's sound. Check that Screen Recording is allowed for Heed in System Settings, Privacy and Security, then try again." : "Heed could not start listening. Check that the microphone is allowed in System Settings, Privacy and Security, and that no other app is using it, then try again." }
            }
        }
    }

    func stopListening() {
        guard #available(macOS 26.0, *), let live = listener as? LiveListener else { listening = false; listener = nil; return }
        listener = nil
        Task {
            await live.stop()
            await MainActor.run { self.listening = false; self.note = "Stopped listening. These words were written on this Mac and may contain mistakes, and Heed checks what is said, not whether a voice is real." }
        }
    }

    /// Pictures are read for words or a QR code. Apps, disk images and installers are checked for who signed them.
    func checkAnything(url: URL) {
        let ext = url.pathExtension.lowercased()
        if ["png", "jpg", "jpeg", "heic", "gif", "tiff", "tif", "bmp", "webp"].contains(ext) { checkPicture(url: url) }
        else if ["m4a", "mp3", "wav", "aif", "aiff", "caf", "aac", "flac", "mp4", "mov", "m4v"].contains(ext) { transcribeFile(url: url) }
        else { checkFile(url: url) }
    }

    /// Writes down what is said in a voice note or recording you choose, on this Mac, then checks the words. Nothing is saved or sent.
    func transcribeFile(url: URL) {
        guard #available(macOS 26.0, *) else {
            note = "Reading voice notes needs macOS 26 or newer (it uses Apple's on-device speech engine). The rest of Heed works on this Mac."
            return
        }
        busy = true; showingFile = false; text = ""; outcome = nil
        note = "Writing down " + url.lastPathComponent + " on this Mac… this can take a little while."
        Task {
            do {
                let words = try await LiveListener().transcribe(file: url)
                await MainActor.run {
                    self.busy = false
                    if words.filter({ $0.isLetter }).count >= 3 {
                        self.text = words; self.check()
                        self.note = "These words were written from the recording on this Mac and may contain mistakes. Heed checks what is said, not whether a voice is real."
                    } else { self.note = "Heed could not hear words in that recording." }
                    self.announce(self.outcome?.headline ?? self.note)
                }
            } catch {
                await MainActor.run { self.busy = false; self.note = "Heed could not read that recording. It may be damaged or in a format macOS cannot open." }
            }
        }
    }

    /// The magnifier: you drag a box around any part of the screen with the Mac's own crosshair, and Heed reads what is inside.
    /// It looks once, only at the box you draw, and keeps nothing. macOS asks for Screen Recording permission the first time.
    enum LookTarget { case part, window, whole }
    func lookAtScreen(_ target: LookTarget = .part) {
        if !Access.screen { note = ""; showSetup = true; return }
        let path = NSTemporaryDirectory() + "heed-look-" + UUID().uuidString + ".png"
        busy = true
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
                self.busy = false
                if let image = image, image.isValid { self.checkPicture(image) }
                else { self.note = "Nothing was captured. If you drew a box, allow Heed in System Settings, Privacy and Security, Screen Recording, then try again." }
            }
        }
    }

    /// Looks at a downloaded app, installer or disk image with Apple's own tools. Nothing is opened or run.
    func checkFile(url: URL) {
        busy = true; copied = false; showingFile = true; text = ""; outcome = nil
        note = "Looking at " + url.lastPathComponent + " on this Mac…"
        let checker = self.engine
        DispatchQueue.global(qos: .userInitiated).async {
            let result = FileInspector.inspect(url) { address in checker?.run(address) }
            DispatchQueue.main.async {
                self.busy = false; self.showSetup = false; self.showAfter = false; self.showPrivacy = false; self.outcome = result
                self.note = "Checked " + url.lastPathComponent + ". Nothing was opened or run."
                self.announce(result.headline ?? self.note)
            }
        }
    }

    func chooseFile() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        panel.message = "Choose a picture (such as a screenshot of a message), a voice note or recording, or a downloaded app, disk image or installer. Heed looks at it on this Mac and never opens or runs it."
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
    @Published var loginOn: Bool = SMAppService.mainApp.status == .enabled { didSet {
        do { if loginOn { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() } }
        catch { DispatchQueue.main.async { self.loginOn = SMAppService.mainApp.status == .enabled; self.note = "Heed could not change this. You can also do it in System Settings, General, Login Items." } }
    } }
    @Published var redirectsOn = UserDefaults.standard.bool(forKey: "heed-redirects-on") { didSet { UserDefaults.standard.set(redirectsOn, forKey: "heed-redirects-on") } }
    @Published var tracing = false

    /// The first web link in what you gave Heed, if any.
    var firstLink: URL? {
        guard let det = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue) else { return nil }
        let r = NSRange(text.startIndex..., in: text)
        for m in det.matches(in: text, options: [], range: r) { if let u = m.url, ["http", "https"].contains(u.scheme?.lowercased() ?? "") { return u } }
        return nil
    }

    /// Only when you press the button and have switched this on in Setup.
    func traceLink() {
        guard let url = firstLink, !tracing else { return }
        tracing = true; note = "Following the link's redirects…"
        Task {
            let stops = await RedirectTracer().trace(url)
            await MainActor.run {
                self.tracing = false
                let hops = stops.joined(separator: "  →  ")
                self.note = "Where it goes: " + hops + ". Heed only followed the redirects and opened nothing. Sites can show different things to different people, so this does not tell you whether the end is genuine."
                self.announce(self.note)
            }
        }
    }

    @Published var callAudioOn = UserDefaults.standard.bool(forKey: "heed-call-audio-on") { didSet { UserDefaults.standard.set(callAudioOn, forKey: "heed-call-audio-on") } }
    @Published var screenOK = Access.screen
    @Published var micOK = Access.microphone
    func refreshAccess() { screenOK = Access.screen; micOK = Access.microphone }

    func copySummary() {
        guard let summary = outcome?.summary else { return }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(summary, forType: .string)
        copied = true
    }

    @Published var askCopied = false
    func copyAskNote() {
        guard let note = engine?.askNote(summary: outcome?.summary) else { return }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(note, forType: .string)
        askCopied = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 3) { self.askCopied = false }
        announce("Note copied. Send it to someone you trust.")
    }

    func copyFamilyPlan() {
        guard let plan = engine?.familyPlan() else { return }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(plan, forType: .string)
        planCopied = true
    }

    func clear() { if listening { stopListening() }; showAfter = false; showPrivacy = false; showSetup = false; showingFile = false; text = ""; outcome = nil; copied = false; note = "" }
}

struct ContentView: View {
    @State private var dropping = false
    @State private var showExtras = false
    @ObservedObject var model: Model

    private var hasResults: Bool { if let o = model.outcome, !o.empty { return true }; return false }

    var body: some View {
        ZStack {
            Look.canvas
            VStack(alignment: .leading, spacing: 14) {
                header
                if panelOpen {
                    Button(action: { model.showSetup = false; model.showAfter = false; model.showPrivacy = false }) { Label("Back", systemImage: "chevron.left") }
                        .buttonStyle(.plain).foregroundColor(Look.accent).font(.system(size: 13, weight: .medium)).keyboardShortcut(.escape, modifiers: [])
                    if model.showSetup { setupView } else if model.showAfter { afterView } else { privacyView }
                } else {
                    input
                    dropZone
                    actions
                    if !model.note.isEmpty {
                        Text(model.note).font(.system(size: 12)).foregroundColor(Look.muted).fixedSize(horizontal: false, vertical: true).accessibilityLabel(model.note)
                    }
                    if hasResults, let out = model.outcome { results(out) } else { emptyState }
                    disclaimer
                }
                footer
            }
            .padding(24)
        }
        .frame(minWidth: 440, idealWidth: 500, maxWidth: .infinity, minHeight: 560, idealHeight: 760, maxHeight: .infinity)
        .foregroundColor(Look.ink)
        .preferredColorScheme(.dark)
        .onDrop(of: [.fileURL], isTargeted: $dropping) { providers in
            guard let provider = providers.first else { return false }
            _ = provider.loadObject(ofClass: URL.self) { url, _ in
                if let url = url { DispatchQueue.main.async { model.checkAnything(url: url) } }
            }
            return true
        }
    }

    private var header: some View {
        HStack(alignment: .center, spacing: 12) {
            Image(nsImage: HeedMark.tile(pixels: 160)).resizable().interpolation(.high)
            .frame(width: 38, height: 38).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 1) {
                Text("HEED").font(.system(size: 19, weight: .bold)).tracking(5).foregroundColor(Look.ink)
                Text("Pause. Look closer.").font(.system(size: 12)).foregroundColor(Look.muted)
            }
            Spacer()
            Button("Clear") { model.clear() }.buttonStyle(.plain).foregroundColor(Look.muted).font(.system(size: 13))
                .accessibilityLabel("Clear everything").keyboardShortcut("k", modifiers: .command)
        }
    }

    private var panelOpen: Bool { model.showSetup || model.showAfter || model.showPrivacy }

    private var dropZone: some View {
        VStack(spacing: 6) {
            ZStack {
                Circle().fill(Look.accent.opacity(dropping ? 0.30 : 0.10)).frame(width: 34, height: 34)
                Image(systemName: dropping ? "arrow.down.circle.fill" : "arrow.down.doc").font(.system(size: 15, weight: .regular)).foregroundColor(Look.accent)
            }
            Text(dropping ? "Let go to check it" : "Drop a picture, recording or download here").font(.system(size: 13, weight: .medium)).foregroundColor(Look.ink)
            if !hasResults { Text(dropping ? " " : "Heed reads it on this Mac and never opens or runs it").font(.system(size: 11.5)).foregroundColor(Look.muted) }
        }
        .frame(maxWidth: .infinity).padding(.vertical, hasResults ? 9 : 14)
        .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(dropping ? Look.accent.opacity(0.14) : Color.white.opacity(0.02)))
        .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).stroke(dropping ? Look.accent : Color.white.opacity(0.10), style: StrokeStyle(lineWidth: dropping ? 1.5 : 1)))
        .scaleEffect(dropping ? 1.015 : 1)
        .animation(.spring(response: 0.25, dampingFraction: 0.8), value: dropping)
        .accessibilityElement(children: .ignore).accessibilityLabel("Drop zone").accessibilityHint("Drag a picture, recording or download here to check it. You can also use Choose file.")
    }

    private var input: some View {
        ZStack(alignment: .topLeading) {
            TextEditor(text: $model.text)
                .font(.system(size: 14))
                .scrollContentBackground(.hidden)
                .padding(10)
                .frame(minHeight: 78, maxHeight: 110)
                .accessibilityLabel("Text to check")
                .accessibilityHint("Paste a message, link, phone number or Terminal command. Heed describes what to notice and never says whether it is real or fake.")
                .onChange(of: model.text) { _ in if model.showingFile && model.text.isEmpty { return }; model.showingFile = false; model.check() }
            if model.text.isEmpty {
                Text("Paste a message, link, number or command here…")
                    .font(.system(size: 13.5)).foregroundColor(Look.muted).padding(.horizontal, 16).padding(.vertical, 18).allowsHitTesting(false)
            }
        }
        .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(Look.surface))
        .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).stroke(Look.line, lineWidth: 1))
    }

    private var actions: some View {
        VStack(spacing: 10) { HStack(spacing: 10) {
            Button(action: { model.checkClipboard() }) { Label("Paste and check", systemImage: "doc.on.clipboard") }
                .buttonStyle(HeedButton(prominent: true)).keyboardShortcut("v", modifiers: [.command, .shift]).help("Check what I copied (Shift-Command-V)")
            Button(action: { model.chooseFile() }) { Label("Choose file…", systemImage: "folder") }
                .buttonStyle(HeedButton()).disabled(model.busy).keyboardShortcut("o", modifiers: .command).help("Choose a picture, app or download (Command-O)")
            Button(action: { model.toggleListening() }) { Label(model.listening ? "Stop listening" : "Listen live", systemImage: model.listening ? "stop.circle.fill" : "mic") }
                .buttonStyle(HeedButton()).keyboardShortcut("l", modifiers: .command).help("Listen live with the microphone (Command-L)")
        }
        if model.callAudioOn {
            Button(action: { model.toggleCallListening() }) { Label(model.listening ? "Stop listening" : "Listen to a call (the other side)", systemImage: model.listening ? "stop.circle.fill" : "phone.arrow.down.left") }
                .buttonStyle(HeedButton(compact: true)).help("Writes down the sound playing on this Mac, such as the other person on a call. Nothing is saved or sent.")
        }
        HStack(spacing: 10) {
            Button(action: { model.lookAtScreen(.part) }) { Label("Screen area", systemImage: "viewfinder") }
                .buttonStyle(HeedButton(compact: true)).disabled(model.busy).keyboardShortcut("s", modifiers: [.command, .shift]).help("Drag a box around something on screen for Heed to read (Shift-Command-S)")
            Button(action: { model.lookAtScreen(.window) }) { Label("A window", systemImage: "macwindow") }
                .buttonStyle(HeedButton(compact: true)).disabled(model.busy).help("Click an app or browser window for Heed to read. For a browser tab, click the window showing it.")
            Button(action: { model.lookAtScreen(.whole) }) { Label("Whole screen", systemImage: "display") }
                .buttonStyle(HeedButton(compact: true)).disabled(model.busy).help("Heed reads everything on your screen once")
        } }
    }

    private var emptyState: some View {
        ScrollView { VStack(alignment: .leading, spacing: 14) {
            Text("What Heed does").font(.system(size: 12, weight: .semibold)).foregroundColor(Look.accent).tracking(1.2).textCase(.uppercase)
            ForEach([("text.alignleft", "Paste something you were sent", "A message, link, phone number or Terminal command."),
                     ("photo.on.rectangle", "Drop a picture or a download", "Heed reads it on this Mac and never opens or runs it."),
                     ("mic", "Listen to a call or a voice note", "It writes down what is said, on this Mac, so you can see what to notice. Drop in a recording, or press Listen live.")], id: \.1) { icon, title, detail in
                HStack(alignment: .top, spacing: 12) {
                    Image(systemName: icon).font(.system(size: 15)).foregroundColor(Look.accent).frame(width: 26, height: 26)
                        .background(Circle().fill(Look.fill))
                    VStack(alignment: .leading, spacing: 2) {
                        Text(title).font(.system(size: 13.5, weight: .semibold))
                        Text(detail).font(.system(size: 12.5)).foregroundColor(Look.muted).fixedSize(horizontal: false, vertical: true)
                    }
                }
                .accessibilityElement(children: .combine)
            }
            VStack(alignment: .leading, spacing: 8) {
                Text("TRY AN EXAMPLE").font(.system(size: 11, weight: .semibold)).tracking(1.4).foregroundColor(Look.accent)
                HStack(spacing: 8) {
                    ForEach(Array(HeedExamples.all.enumerated()), id: \.offset) { _, ex in
                        Button(ex.title) { model.note = ""; model.text = ex.text; model.check() }.buttonStyle(HeedButton(compact: true))
                    }
                }
                Text("These are made-up messages, so it is safe to practice. Nothing is opened or sent.").font(.system(size: 12)).foregroundColor(Look.muted)
                Link("Want more practice? StillSentry has free training", destination: URL(string: "https://stillsentry.com/training")!).font(.system(size: 12, weight: .medium)).foregroundColor(Look.gold)
            }.padding(.top, 2)
            Text("Nothing leaves your Mac and nothing is saved.").font(.system(size: 12)).foregroundColor(Look.muted).padding(.top, 2)
            HStack(alignment: .top, spacing: 8) {
                Image(systemName: "keyboard").font(.system(size: 12)).foregroundColor(Look.accent).padding(.top, 1)
                Text("Tip: Heed lives in your menu bar, top right. If you can’t see its icon, your Mac may be hiding it behind the « arrow. Press Control-Option-H anywhere to check what you just copied.")
                    .font(.system(size: 12)).foregroundColor(Look.muted).fixedSize(horizontal: false, vertical: true)
            }
            .padding(.top, 4).accessibilityElement(children: .combine)
        }
        .padding(.top, 4).frame(maxWidth: .infinity, alignment: .topLeading) }.frame(maxHeight: .infinity)
    }

    private func results(_ out: Outcome) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            let big: CGFloat = model.easyOn ? 4 : 0
            Text(out.headline ?? "").font(.system(size: 14 + big, weight: .semibold)).foregroundColor(Look.accent).accessibilityAddTraits(.isHeader)
            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    let shown = model.easyOn ? Array((out.blocks ?? []).prefix(3)) : (out.blocks ?? [])
                    VStack(spacing: 0) {
                        ForEach(Array(shown.enumerated()), id: \.element.id) { idx, block in
                            if idx > 0 { Rectangle().fill(Look.line).frame(height: 1).padding(.horizontal, 18) }
                            VStack(alignment: .leading, spacing: 5) {
                                Text(block.title).font(.system(size: 13.5 + big, weight: .semibold))
                                if let ph = block.phrases, !ph.isEmpty {
                                    Text("Your words: " + ph.map { "“" + $0 + "”" }.joined(separator: ", ")).font(.system(size: 12.5 + big, weight: .medium)).foregroundColor(Look.gold).fixedSize(horizontal: false, vertical: true)
                                }
                                Text(block.body).font(.system(size: 12.5 + big)).foregroundColor(Look.ink.opacity(0.82)).fixedSize(horizontal: false, vertical: true)
                                if let learn = block.learn, let url = URL(string: "https://stillsentry.com/learn/#" + learn) {
                                    Link("Learn more", destination: url).font(.system(size: 12, weight: .semibold)).foregroundColor(Look.gold)
                                        .accessibilityLabel("Learn more about " + block.title)
                                }
                            }
                            .padding(18).frame(maxWidth: .infinity, alignment: .leading)
                            .accessibilityElement(children: .combine)
                        }
                    }
                    .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(Look.notice))
                    .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).stroke(Look.line, lineWidth: 1))
                    if model.easyOn && (out.blocks ?? []).count > 3 {
                        Text("Showing the first 3 things. Turn off Easy reading in Set up to see all \((out.blocks ?? []).count).").font(.system(size: 12 + big)).foregroundColor(Look.muted)
                    }
                }
            }
            .frame(maxHeight: .infinity)
        }
        .frame(maxHeight: .infinity, alignment: .top)
    }

    private func sectionLabel(_ t: String) -> some View {
        Text(t.uppercased()).font(.system(size: 11, weight: .semibold)).tracking(1.2).foregroundColor(Look.muted).padding(.top, 6).accessibilityAddTraits(.isHeader)
    }

    private func toggleRow(_ icon: String, _ title: String, _ detail: String, _ on: Binding<Bool>) -> some View {
        HStack(alignment: .center, spacing: 12) {
            Image(systemName: icon).font(.system(size: 16)).foregroundColor(Look.accent).frame(width: 26)
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.system(size: 13.5, weight: .semibold))
                Text(detail).font(.system(size: 12.5)).foregroundColor(Look.muted).fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 8)
            Toggle("", isOn: on).labelsHidden().toggleStyle(.switch).tint(Look.accent).accessibilityLabel(title)
        }
        .padding(13).frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(Look.notice))
        .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).stroke(Look.line, lineWidth: 1))
    }

    private func setupRow(_ icon: String, _ title: String, _ why: String, ok: Bool, action: String, run: @escaping () -> Void) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: icon).font(.system(size: 16)).foregroundColor(Look.accent).frame(width: 26).padding(.top, 2)
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(.system(size: 13.5, weight: .semibold))
                Text(why).font(.system(size: 12.5)).foregroundColor(Look.muted).fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 8)
            if ok { Label("On", systemImage: "checkmark.circle.fill").font(.system(size: 12, weight: .semibold)).foregroundColor(Look.accent) }
            else { Button(action, action: run).buttonStyle(HeedButton(compact: true)) }
        }
        .padding(13).frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(Look.notice))
        .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).stroke(Look.line, lineWidth: 1))
        .accessibilityElement(children: .combine)
    }

    private var setupView: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Text("Optional setup").font(.system(size: 15, weight: .semibold)).foregroundColor(Look.accent).accessibilityAddTraits(.isHeader)
                Text("Heed works without any of these. Turn on only what you want. Everything stays on this Mac, and you can switch each one off again in System Settings.")
                    .font(.system(size: 12.5)).foregroundColor(Look.muted).fixedSize(horizontal: false, vertical: true)
                sectionLabel("Needs your OK")
                setupRow("magnifyingglass", "Look at part of my screen", "Lets Heed read a box you draw on the screen, once, and keep nothing.", ok: model.screenOK, action: "Turn on") {
                    if !CGRequestScreenCaptureAccess() { Access.openScreenSettings() }
                }
                if !model.screenOK {
                    Text("After you switch Heed on in System Settings, come back here. macOS needs Heed to restart once.").font(.system(size: 12)).foregroundColor(Look.muted).fixedSize(horizontal: false, vertical: true)
                    Button("Restart Heed") { Access.restart() }.buttonStyle(HeedButton(compact: true))
                }
                setupRow("mic", "Listen live", "Lets Heed hear a call or voicemail through the microphone and write it down. Nothing is saved.", ok: model.micOK, action: Access.microphoneAsked ? "Open Settings" : "Turn on") {
                    if Access.microphoneAsked { Access.openMicrophoneSettings() }
                    else { AVCaptureDevice.requestAccess(for: .audio) { _ in DispatchQueue.main.async { self.model.refreshAccess() } } }
                }
                sectionLabel("Easier to use")
                toggleRow("textformat.size", "Easy reading", "Bigger words, and only the first three things.", $model.easyOn)
                toggleRow("dock.rectangle", "Show Heed in the Dock", "Easier to find than the menu bar icon.", $model.dockOn)
                toggleRow("power", "Open Heed when I log in", "So it is already there when something feels off.", $model.loginOn)
                setupRow("keyboard", "Check copied from anywhere", "Press Control-Option-H in any app to check what you just copied. No permission needed.", ok: true, action: "") {}
                DisclosureGroup(isExpanded: $showExtras) {
                    VStack(alignment: .leading, spacing: 12) {
                        toggleRow("phone.arrow.down.left", "Listen to a call (the other side)", "Writes down the sound playing on this Mac, like the other person on a call. Needs Screen Recording. Nothing is saved or sent. Some places have rules about recording calls, so tell the people you talk to.", $model.callAudioOn)
                        toggleRow("arrow.triangle.turn.up.right.diamond", "Show where a link goes", "A button that follows a link's redirects and shows each stop, without opening the page. It does contact the site, only when you press it.", $model.redirectsOn)
                    }.padding(.top, 10)
                } label: { Text("Extras (off unless you turn them on)").font(.system(size: 13, weight: .semibold)).foregroundColor(Look.accent) }
                .tint(Look.accent)
                Button("Done") { UserDefaults.standard.set(true, forKey: "heed-setup-seen"); model.showSetup = false }.buttonStyle(HeedButton(prominent: true, compact: true)).padding(.top, 4)
            }
        }
        .frame(maxHeight: .infinity)
        .onReceive(Timer.publish(every: 1, on: .main, in: .common).autoconnect()) { _ in model.refreshAccess() }
    }

    private static let privacyItems: [(icon: String, name: String, what: String, look: String, pane: String)] = [
        ("rectangle.dashed.badge.record", "Screen Recording", "Apps here can see everything on your screen, including passwords you type and messages you read.", "Keep only apps you use and trust, such as a meeting or screenshot tool. Switch off anything you do not recognize.", "Privacy_ScreenCapture"),
        ("mic", "Microphone", "Apps here can listen through your microphone.", "A calling or recording app makes sense. A game or a utility you never speak into does not.", "Privacy_Microphone"),
        ("camera", "Camera", "Apps here can use your camera.", "Keep only video-call or photo apps you trust.", "Privacy_Camera"),
        ("keyboard", "Input Monitoring", "Apps here can see what you type, even when you are in another app.", "Very few apps need this. Be careful with any you do not recognize.", "Privacy_ListenEvent"),
        ("hand.point.up.left", "Accessibility", "Apps here can control your Mac, click buttons and read what is on screen.", "Powerful. Keep only tools you chose to install and still use.", "Privacy_Accessibility"),
        ("externaldrive", "Full Disk Access", "Apps here can read almost every file on your Mac.", "Keep only backup, security or cleanup tools you trust.", "Privacy_AllFiles"),
    ]

    private var privacyView: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Text("Who can see or hear this Mac?").font(.system(size: 15, weight: .semibold)).foregroundColor(Look.accent).accessibilityAddTraits(.isHeader)
                Text("macOS keeps a list of which apps are allowed to watch your screen, listen, or control your Mac. Heed cannot read those lists for you, but each button below opens the right page in System Settings. Look for apps you do not recognize or no longer use, and switch them off. Nothing stops working if you turn an app off; it asks again.")
                    .font(.system(size: 12.5)).foregroundColor(Look.muted).fixedSize(horizontal: false, vertical: true)
                ForEach(Array(Self.privacyItems.enumerated()), id: \.offset) { _, item in
                    HStack(alignment: .top, spacing: 12) {
                        Image(systemName: item.icon).font(.system(size: 16)).foregroundColor(Look.accent).frame(width: 26).padding(.top, 2)
                        VStack(alignment: .leading, spacing: 4) {
                            Text(item.name).font(.system(size: 13.5, weight: .semibold))
                            Text(item.what).font(.system(size: 12.5)).foregroundColor(Look.ink.opacity(0.85)).fixedSize(horizontal: false, vertical: true)
                            Text(item.look).font(.system(size: 12.5)).foregroundColor(Look.muted).fixedSize(horizontal: false, vertical: true)
                            Button("Open this list") {
                                if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?" + item.pane) { NSWorkspace.shared.open(url) }
                            }.buttonStyle(HeedButton(compact: true)).padding(.top, 2).accessibilityLabel("Open the " + item.name + " list in System Settings")
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(13).frame(maxWidth: .infinity, alignment: .leading)
                    .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(Look.notice))
                    .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).stroke(Look.line, lineWidth: 1))
                }
                Text("An app being on a list does not mean it is doing anything wrong, and an empty list does not prove nothing is watching. This is a way to check for yourself.").font(.system(size: 12)).foregroundColor(Look.muted).fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxHeight: .infinity)
    }

    private var afterView: some View {
        let help = model.engine?.afterHelp()
        return ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Text(help?.title ?? "Already clicked, paid or shared something?").font(.system(size: 15, weight: .semibold)).foregroundColor(Look.accent).accessibilityAddTraits(.isHeader)
                Text(help?.intro ?? "").font(.system(size: 12.5)).foregroundColor(Look.muted).fixedSize(horizontal: false, vertical: true)
                ForEach(help?.groups ?? []) { g in
                    VStack(alignment: .leading, spacing: 5) {
                        Text(g.when).font(.system(size: 13.5, weight: .semibold))
                        ForEach(Array(g.steps.enumerated()), id: \.offset) { i, step in
                            Text("\(i + 1). " + step).font(.system(size: 12.5)).foregroundColor(Look.ink.opacity(0.85)).fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .padding(13).frame(maxWidth: .infinity, alignment: .leading)
                    .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(Look.notice))
                    .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).stroke(Look.line, lineWidth: 1))
                    .accessibilityElement(children: .combine)
                }
                if let r = help?.report, let url = URL(string: r.href) { Link(r.text, destination: url).font(.system(size: 12.5, weight: .semibold)).foregroundColor(Look.gold) }
                Text(help?.elsewhere ?? "").font(.system(size: 12)).foregroundColor(Look.muted).fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxHeight: .infinity)
    }

    private var disclaimer: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "info.circle").font(.system(size: 14)).foregroundColor(Look.gold).padding(.top, 1)
            VStack(alignment: .leading, spacing: 3) {
                Text("This is not a verdict.").font(.system(size: 12, weight: .semibold))
                Text(hasResults ? "Clues, not an answer. Check another way, using a number or website you already have." : "Heed can’t tell you whether something is real or fake, and it can’t promise either way. Finding nothing doesn’t mean it’s genuine, and finding something doesn’t prove it’s a scam. Check another way: contact the company or person using a number or website you already have.")
                    .font(.system(size: 11)).foregroundColor(Look.muted).fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(12).frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(Look.gold.opacity(0.07)))
        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(Look.gold.opacity(0.22), lineWidth: 1))
        .accessibilityElement(children: .combine)
    }

    private func quietLink(_ title: String, _ run: @escaping () -> Void) -> some View {
        Button(action: run) { Text(title).font(.system(size: 12, weight: .medium)).foregroundColor(Look.accent.opacity(0.9)) }
            .buttonStyle(.plain).onHover { inside in if inside { NSCursor.pointingHand.push() } else { NSCursor.pop() } }
    }

    private var footer: some View {
        HStack(spacing: 14) {
            if model.outcome != nil && !panelOpen { quietLink(model.copied ? "Copied" : "Copy summary") { model.copySummary() } }
            if model.redirectsOn && model.firstLink != nil { quietLink(model.tracing ? "Following…" : "Where does this link go?") { model.traceLink() } }
            quietLink(model.askCopied ? "Note copied" : "Ask someone I trust") { model.copyAskNote() }
            Menu {
                Button("Already clicked or paid?") { model.showAfter.toggle(); model.showPrivacy = false; model.showSetup = false }
                Button("Who can see this Mac?") { model.showPrivacy.toggle(); model.showAfter = false; model.showSetup = false }
                Button(model.planCopied ? "Family plan copied" : "Copy a family plan") { model.copyFamilyPlan() }
                Button("Set up") { model.showSetup.toggle(); model.showAfter = false; model.showPrivacy = false }
            } label: { Text("More").font(.system(size: 12, weight: .medium)).foregroundColor(Look.accent.opacity(0.9)) }
                .menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize()
            Spacer(minLength: 0)
            Link("StillSentry", destination: URL(string: "https://stillsentry.com")!).font(.system(size: 11)).foregroundColor(Look.muted).lineLimit(1).fixedSize()
        }
    }
}
