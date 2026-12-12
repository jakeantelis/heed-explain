import SwiftUI
import AppKit
import AVFoundation

// Same family as the StillSentry app: graphite with a sea-green tint, Heed's gold underline as its own signature.
enum Look {
    static let canvas = Color(red: 0.059, green: 0.078, blue: 0.075)
    static let surface = Color(red: 0.090, green: 0.118, blue: 0.114)
    static let notice = Color(red: 0.110, green: 0.169, blue: 0.149)
    static let ink = Color(red: 0.929, green: 0.929, blue: 0.925)
    static let muted = Color(red: 0.62, green: 0.68, blue: 0.64)
    static let accent = Color(red: 0.663, green: 0.812, blue: 0.769)
    static let gold = Color(red: 0.835, green: 0.725, blue: 0.518)
}

extension Notification.Name { static let heedPickerDone = Notification.Name("heedPickerDone") }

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
        copied = false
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

    private func beginListening() {
        guard #available(macOS 26.0, *) else { return }
        let live = LiveListener()
        live.onText = { [weak self] words in
            guard let self = self, self.listening else { return }
            self.showingFile = false; self.text = words; self.check()
        }
        listener = live; listening = true; showingFile = false; outcome = nil; text = ""
        note = "Listening… the words are written on this Mac and nothing is saved or sent. Tell anyone on the call that you are listening."
        Task {
            do { try await live.start() } catch {
                await MainActor.run { self.listening = false; self.listener = nil; self.note = "Heed could not start listening. Check that the microphone is allowed in System Settings, Privacy and Security, and that no other app is using it, then try again." }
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
        if ["png", "jpg", "jpeg", "heic", "gif", "tiff", "tif", "bmp", "webp"].contains(ext) { checkPicture(url: url) } else { checkFile(url: url) }
    }

    /// Looks at a downloaded app, installer or disk image with Apple's own tools. Nothing is opened or run.
    func checkFile(url: URL) {
        busy = true; copied = false; showingFile = true; text = ""; outcome = nil
        note = "Looking at " + url.lastPathComponent + " on this Mac…"
        let checker = self.engine
        DispatchQueue.global(qos: .userInitiated).async {
            let result = FileInspector.inspect(url) { address in checker?.run(address) }
            DispatchQueue.main.async {
                self.busy = false; self.outcome = result
                self.note = "Checked " + url.lastPathComponent + ". Nothing was opened or run."
                self.announce(result.headline ?? self.note)
            }
        }
    }

    func chooseFile() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        panel.message = "Choose a picture (such as a screenshot of a message) or a downloaded app, disk image or installer. Heed looks at it on this Mac and never opens or runs it."
        pickerOpen = true
        let picked = panel.runModal()
        pickerOpen = false
        NotificationCenter.default.post(name: .heedPickerDone, object: nil)
        if picked == .OK, let url = panel.url { checkAnything(url: url) }
    }

    @Published var planCopied = false

    func copySummary() {
        guard let summary = outcome?.summary else { return }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(summary, forType: .string)
        copied = true
    }

    func copyFamilyPlan() {
        guard let plan = engine?.familyPlan() else { return }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(plan, forType: .string)
        planCopied = true
    }

    func clear() { if listening { stopListening() }; showingFile = false; text = ""; outcome = nil; copied = false; note = "" }
}

struct ContentView: View {
    @ObservedObject var model: Model

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Heed").font(.system(size: 17, weight: .semibold))
                Text("by StillSentry").font(.system(size: 12)).foregroundColor(Look.muted)
                Spacer()
                Button("Clear") { model.clear() }.buttonStyle(.plain).foregroundColor(Look.muted).font(.system(size: 13)).accessibilityLabel("Clear everything").keyboardShortcut("k", modifiers: .command)
            }

            ZStack(alignment: .topLeading) {
                TextEditor(text: $model.text)
                    .font(.system(size: 13, design: .monospaced))
                    .scrollContentBackground(.hidden)
                    .padding(6)
                    .frame(height: 96)
                    .accessibilityLabel("Text to check")
                    .accessibilityHint("Paste a message, link, phone number or Terminal command. Heed describes what to notice and never says whether it is real or fake.")
                    .background(Look.surface)
                    .cornerRadius(10)
                    .onChange(of: model.text) { _ in if model.showingFile && model.text.isEmpty { return }; model.showingFile = false; model.check() }
                if model.text.isEmpty {
                    Text("Paste a message, link, number or command, or drop a picture or download here…")
                        .font(.system(size: 13)).foregroundColor(Look.muted).padding(.horizontal, 12).padding(.vertical, 14).allowsHitTesting(false)
                }
            }

            HStack(spacing: 8) {
                Button(action: { model.checkClipboard() }) {
                    Text("Check what I copied").font(.system(size: 13, weight: .semibold)).frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent).tint(Look.accent).foregroundColor(Look.canvas).controlSize(.large).keyboardShortcut("v", modifiers: [.command, .shift]).help("Check what I copied (Shift-Command-V)")
                Button(action: { model.chooseFile() }) {
                    Text("Choose a file…").font(.system(size: 13, weight: .semibold)).frame(maxWidth: .infinity)
                }
                .controlSize(.large).disabled(model.busy).keyboardShortcut("o", modifiers: .command).help("Choose a file (Command-O)")
            }
            Button(action: { model.toggleListening() }) {
                Text(model.listening ? "Stop listening" : "Listen live (microphone)").font(.system(size: 13, weight: .semibold)).frame(maxWidth: .infinity)
            }
            .controlSize(.large).tint(model.listening ? Look.gold : nil).keyboardShortcut("l", modifiers: .command).help("Listen live (Command-L)")
            if !model.note.isEmpty {
                Text(model.note).font(.system(size: 12)).foregroundColor(Look.muted).fixedSize(horizontal: false, vertical: true).accessibilityLabel(model.note)
            }

            if let out = model.outcome, !out.empty {
                Text(out.headline ?? "").font(.system(size: 13, weight: .medium)).foregroundColor(Look.accent).accessibilityAddTraits(.isHeader)
                ScrollView {
                    VStack(alignment: .leading, spacing: 10) {
                        ForEach(out.blocks ?? []) { block in
                            VStack(alignment: .leading, spacing: 3) {
                                Text(block.title).font(.system(size: 13, weight: .semibold)).underline(true, color: Look.gold)
                                Text(block.body).font(.system(size: 12.5)).foregroundColor(Look.ink.opacity(0.85)).fixedSize(horizontal: false, vertical: true)
                                if let learn = block.learn, let url = URL(string: "https://stillsentry.com/learn/#" + learn) {
                                    Link("Learn more", destination: url).accessibilityLabel("Learn more about " + block.title).font(.system(size: 12, weight: .semibold)).foregroundColor(Look.gold)
                                }
                            }
                            .padding(10).frame(maxWidth: .infinity, alignment: .leading).background(Look.notice).cornerRadius(10)
                            .accessibilityElement(children: .combine)
                        }
                    }
                }.frame(height: min(340, max(70, CGFloat((out.blocks ?? []).count) * 100)))
            }

            VStack(alignment: .leading, spacing: 3) {
                Text("This is not a verdict.").font(.system(size: 12, weight: .semibold))
                Text("Heed can’t tell you whether something is real or fake, and it can’t promise either way. Finding nothing doesn’t mean it’s genuine, and finding something doesn’t prove it’s a scam. Check another way: contact the company or person using a number or website you already have.")
                    .font(.system(size: 11)).foregroundColor(Look.muted).fixedSize(horizontal: false, vertical: true)
            }
            .padding(10).frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
            .background(Look.gold.opacity(0.10)).overlay(Rectangle().fill(Look.gold).frame(width: 3), alignment: .leading).cornerRadius(8)

            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    if model.outcome != nil {
                        Button(model.copied ? "Copied" : "Copy summary") { model.copySummary() }.controlSize(.small)
                    }
                    Button(model.planCopied ? "Family plan copied" : "Copy a family plan") { model.copyFamilyPlan() }.controlSize(.small)
                }
                Link("StillSentry Mac app: coming soon", destination: URL(string: "https://stillsentry.com")!).font(.system(size: 11)).foregroundColor(Look.muted)
            }
        }
        .padding(16)
        .frame(width: 380)
        .background(Look.canvas)
        .foregroundColor(Look.ink)
        .preferredColorScheme(.dark)
        .onDrop(of: [.fileURL], isTargeted: nil) { providers in
            guard let provider = providers.first else { return false }
            _ = provider.loadObject(ofClass: URL.self) { url, _ in
                if let url = url { DispatchQueue.main.async { model.checkAnything(url: url) } }
            }
            return true
        }
    }
}
