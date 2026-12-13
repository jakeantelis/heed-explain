import SwiftUI
import AppKit
import AVFoundation
import ServiceManagement

// Near-black with a green cast and a fine grain. Light sea-green and a dark green for fills, a warm gold only for small accents.
/// The look follows stillsentry.com: neutral graphite, white text and a pale primary button; the only color is the logo tile. One flat system, no gradients.
enum Look {
    static let canvas = Color(red: 0.055, green: 0.059, blue: 0.067)
    static let surface = Color(red: 0.086, green: 0.094, blue: 0.106)
    static let fill = Color(red: 0.114, green: 0.125, blue: 0.141)
    static let notice = Color(red: 0.082, green: 0.090, blue: 0.102)
    static let line = Color(red: 0.169, green: 0.180, blue: 0.200)
    static let ink = Color(red: 0.945, green: 0.949, blue: 0.953)
    static let muted = Color(red: 0.604, green: 0.624, blue: 0.651)
    /// Text and highlights.
    static let accent = Color(red: 0.945, green: 0.949, blue: 0.953)
    /// Primary button fill (dark text on top).
    static let accentFill = Color(red: 0.945, green: 0.949, blue: 0.953)
    /// The logo tile.
    static let tile = Color(red: 0.169, green: 0.341, blue: 0.863)
    /// Only for quotes from the user's own message ("Your words").
    static let words = Color(red: 0.765, green: 0.784, blue: 0.816)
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
    func makeBody(configuration: Configuration) -> some View { Face(configuration: configuration, prominent: prominent, compact: compact) }

    private struct Face: View {
        let configuration: Configuration; let prominent: Bool; let compact: Bool
        @Environment(\.isEnabled) private var enabled
        @State private var over = false
        var body: some View {
            configuration.label
                .font(.system(size: compact ? 12 : 13, weight: prominent ? .semibold : .medium))
                .lineLimit(1).minimumScaleFactor(0.7)
                .padding(.vertical, compact ? 6 : 10).padding(.horizontal, compact ? 12 : 10).frame(maxWidth: compact ? nil : .infinity)
                .foregroundColor(prominent ? Look.canvas : Look.ink)
                .background(Capsule().fill(prominent ? Look.accentFill : Color.white.opacity(over && enabled ? 0.10 : 0.03)))
                .overlay(Capsule().stroke(prominent ? Color.clear : Look.line, lineWidth: 1))
                .opacity(enabled ? (configuration.isPressed ? 0.78 : 1) : 0.45)
                .onHover { over = $0 }
                .animation(.easeOut(duration: 0.15), value: over)
        }
    }
}

/// Snapshots draw one still frame, so entrance animations are skipped there.
enum Motion { static var still = false }

/// One thing Heed noticed: its own card, with an icon and a colored edge, sliding in just after the one above.
struct ClueCard: View {
    let block: Block; let index: Int; let big: CGFloat; let reduceMotion: Bool
    @State private var shown = Motion.still
    private var style: (String, Color) {
        let t = block.title.lowercased()
        let blue = Color(red: 0.42, green: 0.58, blue: 1), amber = Color(red: 0.95, green: 0.72, blue: 0.32), rose = Color(red: 0.94, green: 0.50, blue: 0.55), teal = Color(red: 0.35, green: 0.78, blue: 0.74)
        if t.hasPrefix("looks like") { return ("lightbulb.fill", Look.gold) }
        if t.hasPrefix("pause") { return ("hand.raised.fill", teal) }
        if t.contains("alarm") || t.contains("scary") { return ("bell.badge.fill", rose) }
        if t.contains("hurry") { return ("clock.fill", amber) }
        if t.contains("pay") || t.contains("money") || t.contains("gift") { return ("creditcard.fill", amber) }
        if t.contains("secret") { return ("lock.fill", rose) }
        if t.contains("code") || t.contains("password") { return ("key.fill", rose) }
        if t.contains("trouble") || t.contains("someone") { return ("person.fill.questionmark", amber) }
        if t.contains("conversation") || t.contains("call") || t.contains("number") { return ("phone.fill", blue) }
        if t.contains(".") && !t.contains(" ") || t.hasPrefix("http") { return ("link", blue) }
        return ("magnifyingglass", blue)
    }
    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: style.0).font(.system(size: 13)).foregroundColor(style.1).frame(width: 30, height: 30).background(Circle().fill(style.1.opacity(0.16))).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 5) {
                Text(block.title).font(.system(size: 13.5 + big, weight: .semibold))
                if let ph = block.phrases, !ph.isEmpty {
                    Text("Your words: " + ph.map { "“" + $0 + "”" }.joined(separator: ", ")).font(.system(size: 12.5 + big, weight: .medium)).foregroundColor(Look.words).fixedSize(horizontal: false, vertical: true)
                }
                Text(block.body).font(.system(size: 12.5 + big)).foregroundColor(Look.ink.opacity(0.82)).fixedSize(horizontal: false, vertical: true)
                if let learn = block.learn, let url = URL(string: "https://stillsentry.com/learn/#" + learn) {
                    Link("Learn more", destination: url).font(.system(size: 12, weight: .semibold)).underline().foregroundColor(Look.gold).accessibilityLabel("Learn more about " + block.title)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Look.notice))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(style.1.opacity(0.28), lineWidth: 1))
        .opacity(shown ? 1 : 0).offset(y: shown ? 0 : 10)
        .onAppear { if reduceMotion { shown = true } else { withAnimation(.spring(response: 0.4, dampingFraction: 0.82).delay(Double(min(index, 6)) * 0.08)) { shown = true } } }
        .accessibilityElement(children: .combine)
    }
}

struct ExampleCard: View {
    let icon: String; let title: String; let detail: String; let run: () -> Void
    @State private var over = false
    var body: some View {
        Button(action: run) {
            VStack(alignment: .leading, spacing: 6) {
                Image(systemName: icon).font(.system(size: 14)).foregroundColor(Look.accent)
                Text(title).font(.system(size: 12.5, weight: .semibold)).multilineTextAlignment(.leading).lineLimit(2)
                Text(detail).font(.system(size: 11)).foregroundColor(Look.muted)
            }
            .padding(12).frame(maxWidth: .infinity, minHeight: 82, alignment: .topLeading).contentShape(Rectangle())
            .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Color.white.opacity(over ? 0.08 : 0.03)))
            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(Look.line, lineWidth: 1))
        }
        .buttonStyle(.plain).onHover { over = $0 }.animation(.easeOut(duration: 0.15), value: over)
    }
}

struct FootButton: View {
    let icon: String; let title: String; let help: String; let run: () -> Void
    @State private var over = false
    var body: some View {
        Button(action: run) {
            VStack(spacing: 2) {
                Image(systemName: icon).font(.system(size: 13)).frame(height: 15)
                Text(title).font(.system(size: 9.5, weight: .medium)).lineLimit(1).minimumScaleFactor(0.8)
            }
            .foregroundColor(over ? Look.ink : Look.muted).frame(maxWidth: .infinity).padding(.vertical, 3).contentShape(Rectangle())
            .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Color.white.opacity(over ? 0.07 : 0)))
        }
        .buttonStyle(.plain).onHover { over = $0 }.help(help).accessibilityLabel(help)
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
    /// Viewfinder corners around two pause bars: look closer, and pause first.
    /// `main` colors the corners, `bars` the pause bars; nil means the current fill color (menu bar template).
    static func glyph(in rect: NSRect, scale k: CGFloat = 1, main: NSColor? = nil, bars: NSColor? = nil) {
        let w = rect.width * k, ox = rect.midX - w / 2, oy = rect.midY - w / 2
        func P(_ x: CGFloat, _ y: CGFloat) -> NSPoint { NSPoint(x: ox + (x - 9.8) / 80.4 * w, y: oy + w - (y - 9.8) / 80.4 * w) }
        (main ?? NSColor.black).setStroke()
        // Each corner: along one side, round the corner (radius 4), along the other side.
        let corners: [[(CGFloat, CGFloat)]] = [
            [(26, 40), (26, 30), (30, 26), (40, 26)],
            [(60, 26), (70, 26), (74, 30), (74, 40)],
            [(74, 60), (74, 70), (70, 74), (60, 74)],
            [(40, 74), (30, 74), (26, 70), (26, 60)],
        ]
        for c in corners {
            let path = NSBezierPath()
            path.move(to: P(c[0].0, c[0].1)); path.line(to: P(c[1].0, c[1].1))
            let v: (CGFloat, CGFloat) = c[0].0 == c[1].0 ? (c[0].0, c[3].1) : (c[3].0, c[0].1)
            func toward(_ a: (CGFloat, CGFloat)) -> NSPoint { P(a.0 + (v.0 - a.0) * 0.55, a.1 + (v.1 - a.1) * 0.55) }
            path.curve(to: P(c[2].0, c[2].1), controlPoint1: toward(c[1]), controlPoint2: toward(c[2]))
            path.line(to: P(c[3].0, c[3].1))
            path.lineWidth = 6 / 80.4 * w; path.lineCapStyle = .round; path.lineJoinStyle = .round; path.stroke()
        }
        (bars ?? main ?? NSColor.black).setFill()
        for x in [44.0, 56.0] {
            let a = P(CGFloat(x) - 3.5, 59), b = P(CGFloat(x) + 3.5, 41)
            NSBezierPath(roundedRect: NSRect(x: a.x, y: a.y, width: b.x - a.x, height: b.y - a.y), xRadius: 3.5 / 80.4 * w, yRadius: 3.5 / 80.4 * w).fill()
        }
    }
    /// The full-color tile (used for the app icon and the window header).
    static func tile(pixels: Int) -> NSImage {
        let n = CGFloat(pixels)
        let image = NSImage(size: NSSize(width: n, height: n), flipped: false) { rect in
            let inset = n * 0.098
            let t = rect.insetBy(dx: inset, dy: inset)
            let shape = NSBezierPath(roundedRect: t, xRadius: t.width * 0.225, yRadius: t.width * 0.225)
            NSColor(red: 0.082, green: 0.094, blue: 0.114, alpha: 1).setFill(); shape.fill()
            NSColor(white: 1, alpha: 0.14).setStroke(); shape.lineWidth = n * 0.012; shape.stroke()
            glyph(in: t, scale: 1, main: NSColor.white, bars: NSColor(red: 0.302, green: 0.486, blue: 1, alpha: 1))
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
    /// Starts a fresh copy of Heed so a new Screen Recording permission takes effect, then quits this one.
    static func restart() {
        let task = Process(); task.executableURL = URL(fileURLWithPath: "/bin/sh")
        task.arguments = ["-c", "sleep 1; open \"$0\"", Bundle.main.bundlePath]   // the path is an argument, never part of the command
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
    func worthANudge(_ text: String) -> Bool { engine?.nudge(text) ?? false }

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
        if let s = NSPasteboard.general.string(forType: .string), !s.isEmpty { text = s; check(); announce(outcome?.headline ?? "Checked. Nothing stood out."); return }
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
        live.onStopped = { [weak self, weak live] in
            DispatchQueue.main.async {
                guard let self = self, let live = live, self.listening, (self.listener as? LiveListener) === live else { return }
                self.listening = false; self.listener = nil
                self.note = "macOS stopped the sound capture, so Heed is no longer listening. Press Listen to start again."
                Task { await live.stop() }
            }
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
            let result = FileInspector.inspect(url, addressCheck: { checker?.run($0) }, zipCheck: { checker?.zip(tail: $0, size: $1) })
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
    @Published var nudgeOn = UserDefaults.standard.bool(forKey: "heed-nudge-on") { didSet { UserDefaults.standard.set(nudgeOn, forKey: "heed-nudge-on") } }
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

    @Published var answer: HeedAnswer?  // a built-in reply about Heed; Clear and New Check drop it too
    func clear() { if listening { stopListening() }; showAfter = false; showPrivacy = false; showSetup = false; showingFile = false; text = ""; outcome = nil; copied = false; note = ""; answer = nil }
}

extension Notification.Name {
    static let heedOpenSettings = Notification.Name("heedOpenSettings")
    static let heedCloseSettings = Notification.Name("heedCloseSettings")
    static let heedClosePanel = Notification.Name("heedClosePanel")
    static let heedPopOut = Notification.Name("heedPopOut")
    static let heedAbout = Notification.Name("heedAbout")
}

/// A small icon that gently floats, to invite a drop. Holds still when Reduce Motion is on.
struct BobbingIcon: View {
    let name: String; let size: CGFloat; let reduceMotion: Bool
    @State private var up = false
    var body: some View {
        Image(systemName: name).font(.system(size: size)).foregroundColor(.white)
            .frame(width: size * 2.2, height: size * 2.2)
            .background(Circle().fill(Color(red: 0.271, green: 0.455, blue: 0.961).opacity(0.35)))
            .offset(y: up ? -3 : 3)
            .animation(reduceMotion ? nil : .easeInOut(duration: 1.1).repeatForever(autoreverses: true), value: up)
            .onAppear { if !reduceMotion { up = true } }
            .accessibilityHidden(true)
    }
}

/// Covers the window while a file is held over it, so there is no missing the drop.
struct DropOverlay: View {
    let reduceMotion: Bool
    var body: some View {
        ZStack {
            Color.black.opacity(0.72)
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .stroke(Color(red: 0.271, green: 0.455, blue: 0.961), style: StrokeStyle(lineWidth: 2, dash: [10, 7])).padding(18)
            VStack(spacing: 14) {
                BobbingIcon(name: "arrow.down", size: 34, reduceMotion: reduceMotion)
                Text("Let go and I’ll take a look").font(.system(size: 17, weight: .semibold)).foregroundColor(.white)
                Text("It stays on this Mac and is never opened or run.").font(.system(size: 12)).foregroundColor(Color(white: 0.75))
            }
        }
        .allowsHitTesting(false).transition(.opacity)
    }
}

/// The About window: logo, name, what it is and who made it.
struct AboutView: View {
    private var version: String { Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "" }
    var body: some View {
        VStack(spacing: 10) {
            Image(nsImage: HeedMark.tile(pixels: 256)).resizable().interpolation(.high).frame(width: 104, height: 104).accessibilityLabel("Heed logo")
            Text("Heed").font(.system(size: 30, weight: .semibold))
            Text("Pause. Look closer.").font(.system(size: 14)).foregroundColor(Look.muted)
            Text("Version " + version).font(.system(size: 11)).foregroundColor(Look.muted)
            Text("Heed points out what to notice in messages, links, pictures and calls. It gives clues, not a verdict, and everything stays on this Mac.")
                .font(.system(size: 12.5)).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true).padding(.top, 6)
            Text("Made by StillSentry").font(.system(size: 13, weight: .semibold)).padding(.top, 8)
            Link(destination: URL(string: "https://stillsentry.com")!) {
                Label("stillsentry.com", systemImage: "arrow.up.right")
                    .font(.system(size: 12.5, weight: .semibold)).foregroundColor(.white)
                    .padding(.horizontal, 18).padding(.vertical, 8)
                    .background(Capsule().fill(Color(red: 0.271, green: 0.455, blue: 0.961)))
            }.accessibilityLabel("Open stillsentry.com")
            Text("© 2026 Antelis Labs LLC · Free and open source (MIT)").font(.system(size: 11)).foregroundColor(Look.muted).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true).padding(.top, 8)
        }
        .padding(30).frame(width: 340)
        .background(Look.canvas).foregroundColor(Look.ink).preferredColorScheme(.dark)
    }
}

/// Why Heed exists and what it is for, in plain words.
struct WhyView: View {
    private func para(_ t: String) -> some View { Text(t).font(.system(size: 12.5)).fixedSize(horizontal: false, vertical: true) }
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Why Heed?").font(.system(size: 16, weight: .semibold))
            para("Scams work by rushing you: a scary alarm, someone you love in trouble, money that has to move today. In that moment it is easy to act first and think later.")
            para("Heed is a second look. Give it the message, link or file, and it points out what to notice, in plain words, so you can slow down and check.")
            Text("What it’s for").font(.system(size: 13, weight: .semibold))
            para("• Before you click, pay, reply or share a code\n• Learning how the common tricks work\n• Helping someone you care about practice")
            Text("What it isn’t").font(.system(size: 13, weight: .semibold))
            para("A judge. It never says something is real or fake, and everything stays on this Mac.")
            Text("People who care about you won’t mind that you checked.").font(.system(size: 12.5, weight: .semibold)).foregroundColor(Look.accent).fixedSize(horizontal: false, vertical: true)
        }
        .padding(18).frame(width: 320, alignment: .leading)
        .foregroundColor(Look.ink).background(Look.canvas).preferredColorScheme(.dark)
    }
}

/// The reminder, as a button: slow down, this is not a verdict, check at the source.
struct PauseButton: View {
    @State private var open = false
    var body: some View {
        Button { open.toggle() } label: {
            Label("Slow down. Go to the source.", systemImage: "pause.circle.fill")
                .font(.system(size: 11.5, weight: .semibold)).lineLimit(1).minimumScaleFactor(0.8)
                .foregroundColor(Look.ink).padding(.horizontal, 14).padding(.vertical, 6)
                .background(Capsule().fill(Color(red: 0.271, green: 0.455, blue: 0.961).opacity(0.22)))
        }
        .buttonStyle(.plain).help("Not a verdict. How to check before you act")
        .popover(isPresented: $open, arrowEdge: .top) { PauseView() }
    }
}

/// Always in sight: the free StillSentry training.
struct TrainingPill: View {
    var body: some View {
        Link(destination: URL(string: "https://stillsentry.com/training/")!) {
            Label("Free training", systemImage: "graduationcap.fill")
                .font(.system(size: 11.5, weight: .semibold)).lineLimit(1).foregroundColor(.white)
                .padding(.horizontal, 14).padding(.vertical, 6)
                .background(Capsule().fill(Color(red: 0.271, green: 0.455, blue: 0.961)))
        }
        .help("Free scam-spotting training at stillsentry.com").accessibilityLabel("Free training at stillsentry.com")
    }
}

struct PauseView: View {
    private func step(_ icon: String, _ title: String, _ text: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: icon).font(.system(size: 13)).foregroundColor(Look.accent).frame(width: 20).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.system(size: 13, weight: .semibold))
                Text(text).font(.system(size: 12.5)).foregroundColor(Look.ink.opacity(0.85)).fixedSize(horizontal: false, vertical: true)
            }
        }.accessibilityElement(children: .combine)
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            step("pause.fill", "Slow down", "Nothing real is lost by taking a minute. Don’t pay, reply, click or share a code yet.")
            step("questionmark", "Not a verdict", "Heed shows clues. It can miss things, and real messages can look odd too.")
            step("arrow.up.right", "Go to the source", "Reach the person or company yourself: a saved number, the number on your card, their own app, or an address you type. Never the link or number in the message.")
            step("key", "Never share", "Passwords, or codes sent to your phone.")
            step("person.2", "Still unsure? Ask", "Ask someone you know. If nobody’s life is at risk, you can also call your local police non-emergency line. Someone in danger? Call emergency services now.")
            Text("General tips and opinions, not legal advice.").font(.system(size: 11)).foregroundColor(Look.muted)
        }
        .padding(18).frame(width: 320, alignment: .leading)
        .foregroundColor(Look.ink).background(Look.canvas).preferredColorScheme(.dark)
    }
}

private struct ContentEndKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = nextValue() }
}

/// A scroll view that says so when there is more underneath: macOS hides the scroll bar, so cut-off cards look like the end.
struct MoreBelow<Content: View>: View {
    @ViewBuilder var content: Content
    @State private var end: CGFloat = 0

    var body: some View {
        GeometryReader { box in
            ScrollViewReader { proxy in
                VStack(spacing: 0) {
                ScrollView {
                    VStack(spacing: 0) {
                        content
                        Color.clear.frame(height: 1).id("end")
                            .background(GeometryReader { g in Color.clear.preference(key: ContentEndKey.self, value: g.frame(in: .named("more")).maxY) })
                    }
                }
                .coordinateSpace(name: "more")
                .onPreferenceChange(ContentEndKey.self) { end = $0 }
                    if end > box.size.height + 12 {
                        Button { withAnimation { proxy.scrollTo("end", anchor: .bottom) } } label: {
                            Label("More below", systemImage: "chevron.down").font(.system(size: 11.5, weight: .semibold)).foregroundColor(.white)
                                .padding(.horizontal, 12).padding(.vertical, 5)
                                .background(Capsule().fill(Color(red: 0.271, green: 0.455, blue: 0.961)))
                        }
                        .buttonStyle(.plain).padding(.top, 6).padding(.bottom, 2).accessibilityLabel("More below. Scroll down")
                    }
                }
            }
        }
    }
}

struct ContentView: View {
    @AppStorage("screenAsked") private var screenAsked = false
    @State private var dropping = false
    @State private var showExtras = false
    @ObservedObject var model: Model
    /// True in the Settings window, which shows only the setup rows.
    var settingsOnly = false
    /// True in the small panel under the menu bar icon, which gets an "open in a window" button.
    var inPopover = false
    @State private var draft = ""
    @State private var pending = ""      // just sent, while the three dots show
    @State private var showHelp = false
    @State private var showWhy = false
    @State private var showPick = false
    @State private var showIntro = false
    @FocusState private var typing: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var hasResults: Bool { if let o = model.outcome, !o.empty { return true }; return false }

    var body: some View {
        if settingsOnly { settingsBody } else { mainBody }
    }

    private var settingsBody: some View {
        ZStack {
            Look.canvas
            setupView.padding(24)
        }
        .frame(minWidth: 440, idealWidth: 460, minHeight: 520, idealHeight: 640)
        .foregroundColor(Look.ink)
        .preferredColorScheme(.dark)
        .onAppear { model.refreshAccess() }
    }

    private var mainBody: some View {
        ZStack {
            Look.canvas
            VStack(alignment: .leading, spacing: 10) {
                header
                footer
                Rectangle().fill(Look.line).frame(height: 1)
                if panelOpen {
                    Button(action: { model.showSetup = false; model.showAfter = false; model.showPrivacy = false }) { Label("Back", systemImage: "chevron.left") }
                        .buttonStyle(.plain).foregroundColor(Look.accent).font(.system(size: 13, weight: .medium)).keyboardShortcut(.escape, modifiers: [])
                    if model.showSetup { setupView } else if model.showAfter { afterView } else { privacyView }
                } else {
                    conversation
                    HStack(spacing: 8) { PauseButton(); TrainingPill() }.frame(maxWidth: .infinity)
                    chips
                    composer
                }
            }
            .padding(.horizontal, 16).padding(.top, 14).padding(.bottom, 16)
        }
        .frame(minWidth: 400, idealWidth: 500, maxWidth: .infinity, minHeight: 560, idealHeight: 760, maxHeight: .infinity)
        .overlay(alignment: .bottomTrailing) { if inPopover { resizeGrip } }
        .foregroundColor(Look.ink)
        .preferredColorScheme(.dark)
        .overlay { if dropping { DropOverlay(reduceMotion: reduceMotion) } }
        .overlay { if showIntro { PauseIntro { showIntro = false } } }
        .animation(.easeOut(duration: 0.18), value: dropping)
        .onChange(of: model.text) { _ in if model.showingFile && model.text.isEmpty { return }; model.showingFile = false; model.check() }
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
            .frame(width: 32, height: 32).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 1) {
                Text("HEED").font(.system(size: 17, weight: .semibold)).tracking(4).foregroundColor(Look.ink)
                Text("Pause. Look closer. · by StillSentry").font(.system(size: 12)).foregroundColor(Look.muted)
            }
            Spacer()
            if inPopover {
                Button { NotificationCenter.default.post(name: .heedPopOut, object: nil) } label: { Image(systemName: "macwindow.on.rectangle") }
                    .buttonStyle(.plain).foregroundColor(Look.muted).padding(.trailing, 8).help("Open in a window you can move and resize").accessibilityLabel("Open in a window")
            }
            Button("Clear") { model.clear() }.buttonStyle(.plain).foregroundColor(Look.muted).font(.system(size: 13))
                .accessibilityLabel("Clear everything").keyboardShortcut("k", modifiers: .command)
            if inPopover {
                Button(action: { NotificationCenter.default.post(name: .heedClosePanel, object: nil) }) {
                    Image(systemName: "xmark").font(.system(size: 11, weight: .bold)).foregroundColor(Look.muted).frame(width: 24, height: 24).background(Circle().fill(Look.fill))
                }.buttonStyle(.plain).help("Close (Command-W)").accessibilityLabel("Close Heed").keyboardShortcut("w", modifiers: .command)
            }
        }
    }

    private var panelOpen: Bool { model.showSetup || model.showAfter || model.showPrivacy }

    private static let helpWords: Set<String> = ["help", "?", "what can you do", "what can you do?", "what can heed do", "what can heed do?", "how do i use this", "how do i use this?"]

    private func send() {
        let t = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty else { return }
        model.note = ""; draft = ""; showHelp = false; model.answer = nil
        if let a = HeedHelp.answer(t) { model.clear(); model.answer = a; return }
        if Self.helpWords.contains(t.lowercased()) { model.clear(); showHelp = true; return }
        let go = { pending = ""; if t == model.text { model.showingFile = false; model.check() } else { model.text = t } }
        if reduceMotion { go(); return }
        model.clear(); pending = t
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) { if pending == t { go() } }
    }

    private func answerBubble(_ a: HeedAnswer) -> some View {
        bubble {
            VStack(alignment: .leading, spacing: 7) {
                Text(a.title).font(.system(size: 14, weight: .semibold))
                Text(a.body).font(.system(size: 12.5)).fixedSize(horizontal: false, vertical: true)
                if let url = URL(string: a.link) { Link(a.linkTitle, destination: url).font(.system(size: 12.5, weight: .semibold)).foregroundColor(Look.accent) }
                Button("Back") { model.answer = nil }.buttonStyle(HeedButton(compact: true))
            }
        }
    }

    private var helpBubble: some View {
        bubble {
            VStack(alignment: .leading, spacing: 7) {
                Text("Here’s what I can look at").font(.system(size: 14, weight: .semibold))
                ForEach([("text.bubble", "A message, link, phone number or Terminal command: type or paste it below."),
                         ("paperclip", "A picture, voice note, zip, app or download: drop it on the window."),
                         ("viewfinder", "Something on your screen: use Screen area, Window or Screen."),
                         ("mic", "A call or voicemail: press the microphone."),
                         ("keyboard", "From any app: copy it, then press Control-Option-H.")], id: \.1) { icon, text in
                    HStack(alignment: .top, spacing: 8) {
                        Image(systemName: icon).font(.system(size: 12)).foregroundColor(Look.accent).frame(width: 18)
                        Text(text).font(.system(size: 12.5)).fixedSize(horizontal: false, vertical: true)
                    }.accessibilityElement(children: .combine)
                }
                Text("I give clues, never a verdict, and everything stays on this Mac.").font(.system(size: 11.5)).foregroundColor(Look.muted)
            }
        }
    }

    /// The conversation: what you gave Heed on the right, what it noticed underneath.
    private var conversation: some View {
        VStack(alignment: .leading, spacing: 10) {
            if !model.text.isEmpty || !pending.isEmpty {
                HStack { Spacer(minLength: 60)
                    Text(pending.isEmpty ? model.text : pending).font(.system(size: 13)).lineLimit(3).truncationMode(.tail).textSelection(.enabled)
                        .padding(.horizontal, 14).padding(.vertical, 10)
                        .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Color(red: 0.271, green: 0.455, blue: 0.961).opacity(0.28)))
                        .accessibilityLabel("What you gave Heed: " + (pending.isEmpty ? model.text : pending))
                }
            }
            if !pending.isEmpty {
                bubble { BreathRing(reduceMotion: reduceMotion) }
            } else if model.busy {
                bubble {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(model.note.isEmpty ? "Looking at it on this Mac…" : model.note).font(.system(size: 13)).fixedSize(horizontal: false, vertical: true)
                        BreathRing(reduceMotion: reduceMotion)
                    }
                }
            } else {
                if !model.note.isEmpty {
                    bubble { Text(model.note).font(.system(size: 12.5)).foregroundColor(Look.muted).fixedSize(horizontal: false, vertical: true) }.accessibilityLabel(model.note)
                }
                if hasResults, let out = model.outcome { results(out).transition(.opacity.combined(with: .move(edge: .bottom))) }
                else if model.text.isEmpty { MoreBelow { VStack(alignment: .leading, spacing: 10) { if let a = model.answer { answerBubble(a) } else if showHelp { helpBubble } else { welcome } } } }
            }
            Spacer(minLength: 0)
        }
        .frame(maxHeight: .infinity, alignment: .top)
        .animation(reduceMotion ? nil : .spring(response: 0.35, dampingFraction: 0.85), value: hasResults)
    }

    private func bubble<C: View>(@ViewBuilder _ content: () -> C) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Image(nsImage: HeedMark.tile(pixels: 80)).resizable().interpolation(.high).frame(width: 24, height: 24).accessibilityHidden(true)
            content().padding(.horizontal, 14).padding(.vertical, 10)
                .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Look.surface))
            Spacer(minLength: 24)
        }
    }

    private var dropCard: some View {
        Button(action: { showPick = true }) {
            HStack(spacing: 14) {
                BobbingIcon(name: "arrow.down.doc.fill", size: 20, reduceMotion: reduceMotion)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Drop a picture, voice note or download").font(.system(size: 13, weight: .semibold))
                    Text("Or click for more ways. It is never opened or run.").font(.system(size: 11.5)).foregroundColor(Look.muted)
                }
                Spacer(minLength: 0)
            }
            .padding(14).contentShape(Rectangle())
            .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Color.white.opacity(0.02)))
            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(Color.white.opacity(0.2), style: StrokeStyle(lineWidth: 1, dash: [6, 5])))
        }
        .buttonStyle(.plain).disabled(model.busy).accessibilityLabel("Drop a file here, or click for ways to add one")
        .popover(isPresented: $showPick, arrowEdge: .bottom) { pickView }
    }

    private var pickView: some View {
        func row(_ icon: String, _ title: String, _ detail: String, _ run: @escaping () -> Void) -> some View {
            Button {
                showPick = false
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { run() }
            } label: {
                HStack(spacing: 12) {
                    Image(systemName: icon).font(.system(size: 17)).foregroundColor(Look.accent).frame(width: 24).accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(title).font(.system(size: 13, weight: .semibold))
                        Text(detail).font(.system(size: 11.5)).foregroundColor(Look.muted)
                    }
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 12).padding(.vertical, 9).contentShape(Rectangle())
                .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Look.surface))
            }
            .buttonStyle(.plain)
        }
        return VStack(alignment: .leading, spacing: 6) {
            Text("Add something to check").font(.system(size: 13, weight: .semibold)).padding(.bottom, 2)
            row("folder", "Choose a file", "Picture, voice note or download") { model.chooseFile() }
            row("doc.on.clipboard", "Paste what I copied", "Text, a link or a picture") { model.checkClipboard() }
            row("viewfinder", "Grab part of the screen", "Drag a box around it") { model.lookAtScreen(.part) }
            row("macwindow", "Read a window", "Pick the window") { model.lookAtScreen(.window) }
        }
        .padding(14).frame(width: 290).foregroundColor(Look.ink).background(Look.canvas).preferredColorScheme(.dark)
    }

    @State private var dragStart: (size: NSSize, mouse: NSPoint)?

    private var resizeGrip: some View {
        Image(systemName: "arrow.up.left.and.arrow.down.right").font(.system(size: 9, weight: .bold)).foregroundColor(Look.muted)
            .frame(width: 16, height: 16).contentShape(Rectangle()).help("Drag to resize")
            .accessibilityLabel("Resize the panel. Sizes are also in Settings.")
            .gesture(DragGesture(minimumDistance: 1, coordinateSpace: .global)
                .onChanged { _ in
                    let start = dragStart ?? (model.panelSize, NSEvent.mouseLocation)
                    dragStart = start
                    let tallest = (NSApp.keyWindow?.screen ?? NSScreen.main)?.visibleFrame.height ?? 800
                    model.panelSize = Model.dragged(start.size, from: start.mouse, to: NSEvent.mouseLocation, tallest: tallest - 24)
                }
                .onEnded { _ in dragStart = nil })
    }

    private var panelChoice: Binding<String> {
        Binding(get: { Model.panelSizes.first { $0.size == model.panelSize }?.name ?? "" },
                set: { name in if let p = Model.panelSizes.first(where: { $0.name == name }) { model.panelSize = p.size } })
    }

    private var sizePicker: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Size of the menu bar panel").font(.system(size: 13, weight: .semibold))
            Picker("Size of the menu bar panel", selection: panelChoice) {
                ForEach(Model.panelSizes, id: \.name) { Text($0.name).tag($0.name) }
            }.pickerStyle(.segmented).labelsHidden()
            Text("Or drag the grip in the bottom corner of the panel to any size you like.").font(.system(size: 12)).foregroundColor(Look.muted).fixedSize(horizontal: false, vertical: true)
        }
    }

    private var chips: some View {
        VStack(spacing: 8) {
            HStack(spacing: 8) {
                Button(action: { model.checkClipboard() }) { Label("Paste", systemImage: "doc.on.clipboard") }
                    .buttonStyle(HeedButton(compact: true)).keyboardShortcut("v", modifiers: [.command, .shift]).help("Check what I copied (Shift-Command-V)")
                Button(action: { model.lookAtScreen(.part) }) { Label("Area", systemImage: "viewfinder") }
                    .buttonStyle(HeedButton(compact: true)).disabled(model.busy).keyboardShortcut("s", modifiers: [.command, .shift]).help("Drag a box around something on screen for Heed to read")
                Button(action: { model.lookAtScreen(.window) }) { Label("Window", systemImage: "macwindow") }
                    .buttonStyle(HeedButton(compact: true)).disabled(model.busy).help("Click an app or browser window for Heed to read")
                Button(action: { model.lookAtScreen(.whole) }) { Label("Screen", systemImage: "display") }
                    .buttonStyle(HeedButton(compact: true)).disabled(model.busy).help("Heed reads everything on your screen once")
            }
            if model.callAudioOn {
                Button(action: { model.toggleCallListening() }) { Label(model.listening ? "Stop listening" : "Listen to a call (the other side)", systemImage: model.listening ? "stop.circle.fill" : "phone.arrow.down.left") }
                    .buttonStyle(HeedButton(compact: true)).help("Writes down the sound playing on this Mac, such as the other person on a call. Nothing is saved or sent.")
            }
        }
        .frame(maxWidth: .infinity)
    }

    /// The message box at the bottom, like a chat. Return sends.
    private var composer: some View {
        HStack(alignment: .bottom, spacing: 10) {
            roundIcon("paperclip", "Choose a file (Command-O)") { model.chooseFile() }.keyboardShortcut("o", modifiers: .command)
            TextField("Ask Heed: paste or type it here…", text: $draft, axis: .vertical)
                .textFieldStyle(.plain).font(.system(size: 15)).lineLimit(1...6).padding(.vertical, 8)
                .focused($typing).onSubmit(send).onAppear { DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { typing = true } }
                .accessibilityLabel("Text to check").accessibilityHint("Type or paste a message, link, phone number or command, then press Return.")
            roundIcon(model.listening ? "stop.fill" : "mic.fill", "Listen live (Command-L)") { model.toggleListening() }.keyboardShortcut("l", modifiers: .command)
            Button(action: send) {
                Image(systemName: "arrow.up").font(.system(size: 14, weight: .bold))
                    .foregroundColor(.white).frame(width: 36, height: 36)
                    .background(Circle().fill(Color(red: 0.271, green: 0.455, blue: 0.961).opacity(draft.isEmpty ? 0.55 : 1)))
            }.buttonStyle(.plain).disabled(draft.isEmpty).help("Check it").accessibilityLabel("Check it")
                .scaleEffect(draft.isEmpty ? 0.9 : 1).animation(reduceMotion ? nil : .spring(response: 0.3, dampingFraction: 0.55), value: draft.isEmpty)
        }
        .padding(10)
        .background(RoundedRectangle(cornerRadius: 28, style: .continuous).fill(Color.white.opacity(0.09)))
        .overlay(RoundedRectangle(cornerRadius: 28, style: .continuous).stroke(Color(red: 0.271, green: 0.455, blue: 0.961).opacity(typing || !draft.isEmpty ? 0.9 : 0.45), lineWidth: 1.5))
        .shadow(color: Color(red: 0.271, green: 0.455, blue: 0.961).opacity(typing ? 0.28 : 0), radius: 10)
        .animation(reduceMotion ? nil : .easeOut(duration: 0.25), value: typing)
    }

    private func roundIcon(_ name: String, _ label: String, _ run: @escaping () -> Void) -> some View {
        Button(action: run) { Image(systemName: name).font(.system(size: 14)).foregroundColor(Look.ink).frame(width: 30, height: 30).background(Circle().fill(Look.fill)) }
            .buttonStyle(.plain).help(label).accessibilityLabel(label)
    }

    @ViewBuilder private var welcome: some View {
        bubble {
            VStack(alignment: .leading, spacing: 3) {
                Text("Got something that feels off?").font(.system(size: 14, weight: .semibold))
                Text("Type or paste it below, or drop a file anywhere. I’ll point out what to notice.").font(.system(size: 12.5)).foregroundColor(Look.muted).fixedSize(horizontal: false, vertical: true)
            }
        }
        dropCard
        Text("TRY ONE").font(.system(size: 11, weight: .semibold)).tracking(1.4).foregroundColor(Look.accent).padding(.top, 4)
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
            ForEach(Array(HeedExamples.all.enumerated()), id: \.offset) { n, ex in
                ExampleCard(icon: ["building.columns", "shippingbox", "person.wave.2"][n % 3], title: ex.title, detail: "Made-up message") { model.note = ""; showHelp = false; model.text = ex.text; model.check() }
            }
            ExampleCard(icon: "questionmark.circle", title: "What can Heed do?", detail: "Quick tour") { showHelp = true }
        }
    }

    private func results(_ out: Outcome) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            let big: CGFloat = model.easyOn ? 4 : 0
            Text(out.headline ?? "").font(.system(size: 14 + big, weight: .semibold)).foregroundColor(Look.accent).accessibilityAddTraits(.isHeader)
            MoreBelow {
                VStack(alignment: .leading, spacing: 10) {
                    let shown = model.easyOn ? Array((out.blocks ?? []).prefix(3)) : (out.blocks ?? [])
                    VStack(spacing: 8) {
                        ForEach(Array(shown.enumerated()), id: \.element.id) { idx, block in
                            ClueCard(block: block, index: idx, big: big, reduceMotion: reduceMotion)
                        }
                    }
                    if model.easyOn && (out.blocks ?? []).count > 3 {
                        Text("Showing the first 3 things. Turn off Easy reading in Settings to see all \((out.blocks ?? []).count).").font(.system(size: 12 + big)).foregroundColor(Look.muted)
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
        MoreBelow {
            VStack(alignment: .leading, spacing: 12) {
                Text(settingsOnly ? "Settings" : "Optional setup").font(.system(size: 15, weight: .semibold)).foregroundColor(Look.accent).accessibilityAddTraits(.isHeader)
                Text("Heed works without any of these. Turn on only what you want. Everything stays on this Mac, and you can switch each one off again in System Settings.")
                    .font(.system(size: 12.5)).foregroundColor(Look.muted).fixedSize(horizontal: false, vertical: true)
                sectionLabel("Needs your OK")
                setupRow("magnifyingglass", "Look at part of my screen", "Lets Heed read a box you draw on the screen, once, and keep nothing.", ok: model.screenOK, action: "Turn on") {
                    screenAsked = true
                    if !CGRequestScreenCaptureAccess() { Access.openScreenSettings() }
                }
                if !model.screenOK && screenAsked {
                    HStack(spacing: 10) {
                        Text("Switched it on in System Settings? Heed needs to restart once.").font(.system(size: 12)).foregroundColor(Look.muted).fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 8)
                        Button("Restart Heed") { Access.restart() }.buttonStyle(HeedButton(compact: true))
                    }
                    .padding(.horizontal, 13).padding(.top, -4)
                }
                setupRow("mic", "Listen live", "Lets Heed hear a call or voicemail through the microphone and write it down. Nothing is saved.", ok: model.micOK, action: Access.microphoneAsked ? "Open Settings" : "Turn on") {
                    if Access.microphoneAsked { Access.openMicrophoneSettings() }
                    else { AVCaptureDevice.requestAccess(for: .audio) { _ in DispatchQueue.main.async { self.model.refreshAccess() } } }
                }
                sectionLabel("Easier to use")
                sizePicker
                toggleRow("textformat.size", "Easy reading", "Bigger words, and only the first three things.", $model.easyOn)
                toggleRow("dock.rectangle", "Show Heed in the Dock", "Keep it in the Dock even when the window is closed.", $model.dockOn)
                toggleRow("power", "Open Heed when I log in", "So it is already there when something feels off.", $model.loginOn)
                setupRow("keyboard", "Check copied from anywhere", "Press Control-Option-H in any app to check what you just copied. No permission needed.", ok: true, action: "") {}
                DisclosureGroup(isExpanded: $showExtras) {
                    VStack(alignment: .leading, spacing: 12) {
                        toggleRow("phone.arrow.down.left", "Listen to a call (the other side)", "Writes down the sound playing on this Mac, like the other person on a call. Needs Screen Recording. Nothing is saved or sent. Some places have rules about recording calls, so tell the people you talk to.", $model.callAudioOn)
                        toggleRow("doc.on.clipboard", "Nudge me about copied text", "While this is on, Heed looks at text you copy, on this Mac, and tells you with a notification and a blue dot on its menu bar icon when it mentions money, codes or a look-alike link. Nothing is saved or sent. If macOS keeps asking about it, turn this off.", $model.nudgeOn)
                        toggleRow("arrow.triangle.turn.up.right.diamond", "Show where a link goes", "A button that follows a link's redirects and shows each stop, without opening the page. It does contact the site, only when you press it.", $model.redirectsOn)
                    }.padding(.top, 10)
                } label: { Text("Extras (off unless you turn them on)").font(.system(size: 13, weight: .semibold)).foregroundColor(Look.accent) }
                .tint(Look.accent)
                if settingsOnly {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Clear or remove").font(.system(size: 13, weight: .semibold)).foregroundColor(Look.accent).accessibilityAddTraits(.isHeader)
                        Text("Heed keeps no history of what you check. These clear its settings and cache.").font(.system(size: 12)).foregroundColor(Look.muted).fixedSize(horizontal: false, vertical: true)
                        HStack(spacing: 8) {
                            Button("Reset Heed…") { Cleanup.askReset() }.buttonStyle(HeedButton(compact: true))
                            Button("Uninstall Heed…") { Cleanup.askUninstall() }.buttonStyle(HeedButton(compact: true))
                        }
                    }
                }
                Button("Done") { UserDefaults.standard.set(true, forKey: "heed-setup-seen"); if settingsOnly { NotificationCenter.default.post(name: .heedCloseSettings, object: nil) } else { model.showSetup = false; showIntro = !reduceMotion } }.buttonStyle(HeedButton(prominent: true, compact: true)).padding(.top, 4)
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
                Text(hasResults ? "Clues, not an answer. Check another way, using a number or website you already have." : "Finding nothing doesn’t mean it’s genuine, and finding something doesn’t prove it’s a scam. Check another way.")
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

    /// Everything is in plain sight: one row of small labeled buttons, no menu to open.
    private var footer: some View {
        VStack(spacing: 6) {
            if model.redirectsOn && model.firstLink != nil { quietLink(model.tracing ? "Following…" : "Where does this link go?") { model.traceLink() } }
            HStack(spacing: 0) {
                FootButton(icon: model.askCopied ? "checkmark" : "person.2", title: model.askCopied ? "Copied" : "Ask a friend", help: "Copy a note for someone you trust") { model.copyAskNote() }
                if model.outcome != nil && !panelOpen { FootButton(icon: model.copied ? "checkmark" : "doc.on.doc", title: model.copied ? "Copied" : "Copy", help: "Copy a summary of what Heed noticed") { model.copySummary() } }
                FootButton(icon: "exclamationmark.circle", title: "I clicked", help: "Already clicked or paid? What to do now") { model.showAfter.toggle(); model.showPrivacy = false; model.showSetup = false }
                FootButton(icon: "eye", title: "Privacy", help: "Who can see or hear this Mac?") { model.showPrivacy.toggle(); model.showAfter = false; model.showSetup = false }
                FootButton(icon: model.planCopied ? "checkmark" : "key", title: model.planCopied ? "Copied" : "Code word", help: "Copy tips for agreeing a code word with your family") { model.copyFamilyPlan() }
                FootButton(icon: "questionmark.circle", title: "Why", help: "Why Heed, and what it is for") { showWhy.toggle() }
                    .popover(isPresented: $showWhy, arrowEdge: .bottom) { WhyView() }
                FootButton(icon: "gearshape", title: "Settings", help: "Settings (Command-comma)") { NotificationCenter.default.post(name: .heedOpenSettings, object: nil) }
                FootButton(icon: "info.circle", title: "About", help: "About Heed") { NotificationCenter.default.post(name: .heedAbout, object: nil) }
            }
        }
    }
}
