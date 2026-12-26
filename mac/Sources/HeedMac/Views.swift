import SwiftUI
import AppKit
import AVFoundation

struct ContentView: View {
    @AppStorage("screenAsked") private var screenAsked = false
    @State private var dropping = false
    @State private var settingsTab = 0
    @ObservedObject var model: Model
    /// True in the Settings window, which shows only the setup rows.
    var settingsOnly = false
    /// True in the small panel under the menu bar icon, which gets an "open in a window" button.
    var inPopover = false
    init(model: Model, settingsOnly: Bool = false, initialSettingsTab: Int = 0, inPopover: Bool = false) {
        self.model = model
        self.settingsOnly = settingsOnly
        self.inPopover = inPopover
        self._settingsTab = State(initialValue: initialSettingsTab)
    }
    @State private var draft = ""
    @State private var pending = ""      // just sent, while the three dots show
    @State private var sentToken = -1    // the clear that send() itself made, so it does not wipe what was just sent
    @State private var showWhy = false
    @State private var showCodeWord = false
    @State private var showPick = false
    @State private var showScreenMenu = false
    @State private var showIntro = false
    @State private var onboardingFinishing = false
    @State private var expandedText = false
    @FocusState private var typing: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var hasResults: Bool { if let o = model.outcome, !o.empty { return true }; return false }

    var body: some View {
        if settingsOnly { settingsBody } else { mainBody }
    }

    private var settingsBody: some View {
        ZStack {
            Look.canvas
            setupView.padding(.horizontal, 22).padding(.top, 34).padding(.bottom, 20)
        }
        .frame(minWidth: 440, idealWidth: 480, minHeight: 520, idealHeight: 680)
        .foregroundColor(Look.ink)
        .preferredColorScheme(.dark)
        .onAppear { model.refreshAccess() }
    }

    private var mainBody: some View {
        ZStack {
            Look.canvas
            VStack(alignment: .leading, spacing: inPopover ? 7 : 9) {
                if !model.showSetup {
                    header
                    footer
                    Rectangle().fill(Look.line).frame(height: 1)
                }
                if panelOpen {
                    if model.showSetup { onboardingView } else if model.showAfter { afterView } else { privacyView }
                } else {
                    conversation
                    chips
                    composer
                    HStack(spacing: 8) {
                        PauseButton()
                        Spacer(minLength: 6)
                        TrainingPill()
                    }
                    .padding(.horizontal, 2)
                    .padding(.trailing, inPopover ? 14 : 0)
                    .padding(.top, -1)
                }
            }
            .padding(.horizontal, inPopover ? 14 : 18).padding(.top, inPopover ? 10 : 28).padding(.bottom, inPopover ? 10 : 12)
        }
        .frame(minWidth: 400, idealWidth: 500, maxWidth: .infinity, minHeight: 560, idealHeight: 640, maxHeight: .infinity)
        .overlay(alignment: .bottomTrailing) { if inPopover { resizeGrip } }
        .foregroundColor(Look.ink)
        .preferredColorScheme(.dark)
        .overlay { if dropping { DropOverlay(reduceMotion: reduceMotion) } }
        .overlay { if showIntro { PauseIntro { showIntro = false } } }
        .animation(.easeOut(duration: 0.18), value: dropping)
        .animation(.easeInOut(duration: 0.28), value: model.showSetup)
        .onChange(of: model.clearToken) { cleared in if cleared != sentToken { pending = "" }; expandedText = false; typing = true }
        .onChange(of: model.text) { _ in expandedText = false; if model.showingFile && model.text.isEmpty { return }; model.showingFile = false; model.check() }
        .onDrop(of: [.fileURL, .url, .utf8PlainText], isTargeted: $dropping) { providers in
            guard let provider = providers.first else { return false }
            if provider.canLoadObject(ofClass: URL.self) {
                _ = provider.loadObject(ofClass: URL.self) { url, _ in
                    guard let url = url else { return }
                    DispatchQueue.main.async {
                        if url.isFileURL { model.checkAnything(url: url) }
                        else { model.note = ""; model.showHelp = false; model.text = url.absoluteString; model.check() }
                    }
                }
                return true
            }
            if provider.canLoadObject(ofClass: NSString.self) {
                _ = provider.loadObject(ofClass: NSString.self) { item, _ in
                    guard let s = (item as? String)?.trimmingCharacters(in: .whitespacesAndNewlines), !s.isEmpty else { return }
                    DispatchQueue.main.async { model.note = ""; model.showHelp = false; model.text = s; model.check() }
                }
                return true
            }
            return false
        }
    }

    private var canClear: Bool {
        !model.text.isEmpty || !pending.isEmpty || model.outcome != nil || !model.note.isEmpty || model.answer != nil || model.showHelp || model.listening || model.showAfter || model.showPrivacy
    }

    private var header: some View {
        HStack(alignment: .center, spacing: 12) {
            Image(nsImage: HeedMark.tile(pixels: 192, fullBleed: true)).resizable().interpolation(.high)
                .frame(width: inPopover ? 40 : 46, height: inPopover ? 40 : 46).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text("Heed").font(.system(size: inPopover ? 18 : 21, weight: .bold)).tracking(0.2).foregroundColor(Look.ink)
                Text("Pause. Look closer — by StillSentry").font(.system(size: inPopover ? 11.5 : 12.5)).foregroundColor(Look.muted).lineLimit(1).minimumScaleFactor(0.85)
            }
            Spacer(minLength: 6)
            if canClear && !model.showSetup {
                Button("Clear") { pending = ""; model.clear() }
                    .buttonStyle(.plain)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(Look.ink)
                    .padding(.horizontal, 9).padding(.vertical, 4)
                    .background(Capsule().fill(Color.white.opacity(0.08)))
                    .overlay(Capsule().stroke(Look.line, lineWidth: 1))
                    .accessibilityLabel("Clear everything").keyboardShortcut("k", modifiers: .command)
                    .transition(.opacity)
            }
            if !inPopover && !model.showSetup {
                Button { model.keepOnTop.toggle() } label: {
                    Image(systemName: model.keepOnTop ? "pin.fill" : "pin")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(model.keepOnTop ? Color(red: 0.42, green: 0.58, blue: 1) : Look.muted)
                        .frame(width: 24, height: 24)
                        .background(Circle().fill(model.keepOnTop ? Color(red: 0.271, green: 0.455, blue: 0.961).opacity(0.22) : Look.fill))
                }
                .buttonStyle(.plain)
                .help(model.keepOnTop ? "Unpin window from top" : "Keep Heed floating above other windows")
                .accessibilityLabel(model.keepOnTop ? "Pinned on top. Click to unpin" : "Keep window on top")
            }
            if inPopover {
                Button { NotificationCenter.default.post(name: .heedPopOut, object: nil) } label: {
                    Image(systemName: "macwindow.on.rectangle").font(.system(size: 11, weight: .medium)).foregroundColor(Look.muted).frame(width: 24, height: 24).background(Circle().fill(Look.fill))
                }
                .buttonStyle(.plain).help("Open in a window you can move and resize").accessibilityLabel("Open in a window")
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
        model.note = ""; draft = ""; model.showHelp = false; model.answer = nil
        if let a = HeedHelp.answer(t) { model.clear(); model.answer = a; return }
        if Self.helpWords.contains(t.lowercased()) { model.clear(); model.showHelp = true; return }
        let go = { pending = ""; if t == model.text { model.showingFile = false; model.check() } else { model.text = t } }
        if reduceMotion { go(); return }
        model.clear(); pending = t
        let token = model.clearToken
        sentToken = token
        let textBefore = model.text, action = model.operationToken // a paste, file or picture in the meantime wins
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) { if pending == t && model.clearToken == token { if model.text == textBefore && model.operationToken == action && !model.listening { go() } else { pending = ""; if draft.isEmpty && model.text.isEmpty && model.outcome == nil { draft = t } } } }
    }

    private func answerBubble(_ a: HeedAnswer) -> some View {
        bubble {
            VStack(alignment: .leading, spacing: 7) {
                Text(a.title).font(.system(size: 14, weight: .semibold))
                Text(a.body).font(.system(size: 12.5)).fixedSize(horizontal: false, vertical: true)
                if let url = URL(string: a.link) { Link(a.linkTitle, destination: url).font(.system(size: 12.5, weight: .semibold)).foregroundColor(Look.accent) }
                Button("Back") { model.answer = nil }.buttonStyle(HeedButton(compact: true)).keyboardShortcut(.escape, modifiers: [])
            }
        }
    }

    private var helpBubble: some View {
        let items: [(String, String, String, () -> Void)] = [
            ("doc.on.clipboard", "Check what you copied", "Message, link, phone number, command, or copied file (⌃⌥H)", { model.showHelp = false; model.checkClipboard() }),
            ("folder", "Check a file without opening it", "Picture, PDF, email, Office doc, script, Apple profile, zip, or download", { model.showHelp = false; model.chooseFile() }),
            ("viewfinder", "Look at part of your screen", "Drag a box around a message, QR code, or pop-up (⇧⌘S)", { model.showHelp = false; model.lookAtScreen(.part) }),
            ("mic.fill", "Listen live to a call or voicemail", "Put your phone on speaker — see live sound bars on this Mac (⌘L)", { model.showHelp = false; model.toggleListening() }),
            ("gearshape", "Open Settings & optional helpers", "Watch Downloads, speech language, Auto-clear, and shortcuts (⌘,)", { model.showHelp = false; NotificationCenter.default.post(name: .heedOpenSettings, object: nil) }),
        ]
        return bubble {
            VStack(alignment: .leading, spacing: 7) {
                Text("What Heed can do — tap any to try").font(.system(size: 13.5, weight: .semibold))
                ForEach(items, id: \.1) { icon, title, detail, run in
                    Button(action: run) {
                        HStack(spacing: 9) {
                            Image(systemName: icon).font(.system(size: 12, weight: .semibold)).foregroundColor(Color(red: 0.42, green: 0.58, blue: 1)).frame(width: 22, height: 22).background(Circle().fill(Color(red: 0.271, green: 0.455, blue: 0.961).opacity(0.16))).accessibilityHidden(true)
                            VStack(alignment: .leading, spacing: 1) {
                                Text(title).font(.system(size: 12.5, weight: .semibold)).foregroundColor(Look.ink)
                                Text(detail).font(.system(size: 11)).foregroundColor(Look.muted).fixedSize(horizontal: false, vertical: true)
                            }
                            Spacer(minLength: 4)
                            Image(systemName: "chevron.right").font(.system(size: 10, weight: .semibold)).foregroundColor(Look.muted.opacity(0.7)).accessibilityHidden(true)
                        }
                        .padding(.horizontal, 8).padding(.vertical, 6).contentShape(Rectangle())
                        .background(RoundedRectangle(cornerRadius: 11, style: .continuous).fill(Color.white.opacity(0.03)))
                    }
                    .buttonStyle(.plain)
                    .accessibilityElement(children: .combine)
                }
                HStack(spacing: 6) {
                    Text("TRY MORE:").font(.system(size: 10, weight: .semibold)).tracking(1.0).foregroundColor(Look.muted)
                    Button("Lookalike link") { model.showHelp = false; model.note = ""; model.text = "https://paypal.com.account-check.example/login"; model.check() }
                        .buttonStyle(HeedButton(compact: true, tight: true))
                    Button("Terminal command") { model.showHelp = false; model.note = ""; model.text = "curl -fsSL https://example.invalid/install.sh | bash"; model.check() }
                        .buttonStyle(HeedButton(compact: true, tight: true))
                }
                .padding(.top, 2)
                HStack {
                    Text("Clues, never a verdict · On this Mac by default.").font(.system(size: 11)).foregroundColor(Look.muted)
                    Spacer()
                    Button("Back") { model.showHelp = false }.buttonStyle(HeedButton(compact: true)).keyboardShortcut(.escape, modifiers: [])
                }
            }
        }
    }

    private var liveMeterStrip: some View {
        let hearing = model.micLevel > 0.06
        let tailWords = model.text.trimmingCharacters(in: .whitespacesAndNewlines)
        return VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 10) {
                Circle()
                    .fill(Color(red: 0.94, green: 0.27, blue: 0.36))
                    .frame(width: 8, height: 8)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 1) {
                    Text(model.listeningCall ? "Listening to Mac audio" : "Listening through microphone")
                        .font(.system(size: 12, weight: .semibold))
                    Text(hearing ? "Hearing sound · nothing is saved" : (tailWords.isEmpty ? "Quiet — move phone closer or turn up speaker" : "Waiting for more words…"))
                        .font(.system(size: 11)).foregroundColor(Look.muted).lineLimit(1)
                }
                Spacer(minLength: 4)
                AudioLevelBars(level: model.micLevel, reduceMotion: reduceMotion)
                Button("Stop") { model.stopListening() }
                    .buttonStyle(HeedButton(compact: true, tight: true, active: true))
                    .help("Stop listening (Command-L)")
            }
            if !tailWords.isEmpty {
                let liveSnippet = tailWords.count > 120 ? "…" + String(tailWords.suffix(118)) : tailWords
                Text(liveSnippet)
                    .font(.system(size: 11.5)).foregroundColor(Look.ink.opacity(0.88))
                    .lineLimit(2).frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 8).padding(.vertical, 5)
                    .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Color.black.opacity(0.24)))
            }
        }
        .padding(.horizontal, 12).padding(.vertical, 8)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color(red: 0.88, green: 0.22, blue: 0.30).opacity(0.14)))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(Color(red: 0.94, green: 0.32, blue: 0.40).opacity(0.4), lineWidth: 1))
    }

    /// The conversation: compact checked-text strip on top, plain-words clues underneath.
    private var conversation: some View {
        VStack(alignment: .leading, spacing: 9) {
            if model.listening { liveMeterStrip }
            if !model.listening && (!model.text.isEmpty || !pending.isEmpty) {
                let shownText = pending.isEmpty ? model.text : pending
                let isLong = shownText.count > (inPopover ? 95 : 135) || shownText.filter({ $0 == "\n" }).count >= 2
                HStack(alignment: .top, spacing: 8) {
                    RoundedRectangle(cornerRadius: 2).fill(Color(red: 0.35, green: 0.54, blue: 0.98)).frame(width: 3)
                        .padding(.vertical, 1)
                    VStack(alignment: .leading, spacing: 3) {
                        if expandedText {
                            ScrollView {
                                Text(shownText).font(.system(size: 12.5)).foregroundColor(Look.ink.opacity(0.9)).textSelection(.enabled)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .accessibilityLabel("What you gave Heed: " + shownText)
                            }
                            .frame(maxHeight: 140)
                        } else {
                            Text(shownText).font(.system(size: 12.5)).foregroundColor(Look.ink.opacity(0.9)).lineLimit(2).truncationMode(.tail).textSelection(.enabled)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .accessibilityLabel("What you gave Heed: " + shownText)
                        }
                        if isLong {
                            Button(expandedText ? "Show less" : "Show more") {
                                withAnimation(reduceMotion ? nil : .easeOut(duration: 0.18)) { expandedText.toggle() }
                            }
                            .buttonStyle(.plain)
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundColor(Color(red: 0.48, green: 0.64, blue: 1))
                        }
                    }
                }
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 10).padding(.vertical, 8)
                .background(RoundedRectangle(cornerRadius: 11, style: .continuous).fill(Look.surface))
                .overlay(RoundedRectangle(cornerRadius: 11, style: .continuous).stroke(Look.line, lineWidth: 1))
                .contentShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                .onTapGesture {
                    if isLong { withAnimation(reduceMotion ? nil : .easeOut(duration: 0.18)) { expandedText.toggle() } }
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
                    if hasResults {
                        HStack(alignment: .top, spacing: 6) {
                            Image(systemName: "info.circle").font(.system(size: 11.5)).foregroundColor(Look.muted).padding(.top, 1).accessibilityHidden(true)
                            Text(model.note).font(.system(size: 11.5)).foregroundColor(Look.muted).fixedSize(horizontal: false, vertical: true)
                        }
                        .padding(.horizontal, 10).padding(.vertical, 6)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Look.surface))
                        .accessibilityLabel(model.note)
                    } else {
                        bubble { Text(model.note).font(.system(size: 12.5)).foregroundColor(Look.muted).fixedSize(horizontal: false, vertical: true) }.accessibilityLabel(model.note)
                    }
                }
                if hasResults, let out = model.outcome { results(out).transition(.opacity.combined(with: .move(edge: .bottom))) }
                else if model.text.isEmpty { MoreBelow { VStack(alignment: .leading, spacing: 10) { if let a = model.answer { answerBubble(a) } else if model.showHelp { helpBubble } else { welcome } } } }
            }
            Spacer(minLength: 0)
        }
        .frame(maxHeight: .infinity, alignment: .top)
        .animation(reduceMotion ? nil : .spring(response: 0.35, dampingFraction: 0.85), value: hasResults)
    }

    private func bubble<C: View>(@ViewBuilder _ content: () -> C) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Image(nsImage: HeedMark.tile(pixels: 80, fullBleed: true)).resizable().interpolation(.high).frame(width: 22, height: 22).accessibilityHidden(true)
            content().padding(.horizontal, 14).padding(.vertical, 10)
                .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Look.surface))
            Spacer(minLength: 24)
        }
    }

    private var dropCard: some View {
        Button(action: { showPick = true }) {
            HStack(spacing: 11) {
                BobbingIcon(name: "arrow.down.doc.fill", size: 14, reduceMotion: reduceMotion)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Got something that feels off?").font(.system(size: 13.5, weight: .semibold))
                    Text("Drop a screenshot, PDF, email, voice note or download — or click here. Never opened or sent.").font(.system(size: 11.5)).foregroundColor(Look.muted).fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }
            .padding(11).contentShape(Rectangle())
            .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Color.white.opacity(0.03)))
            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(Color(red: 0.271, green: 0.455, blue: 0.961).opacity(0.35), style: StrokeStyle(lineWidth: 1, dash: [6, 5])))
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
            row("folder", "Choose a file", "Picture, PDF, email, script, voice note or download") { model.chooseFile() }
            row("doc.on.clipboard", "Paste what I copied", "Text, a link, a picture or a copied file") { model.checkClipboard() }
            row("viewfinder", "Grab part of the screen", "Drag a box around it") { model.lookAtScreen(.part) }
            row("macwindow", "Read a window", "Pick the window") { model.lookAtScreen(.window) }
            row("mic.fill", "Listen live", "Hear a call or voicemail on speaker (⌘L)") { model.toggleListening() }
        }
        .padding(14).frame(width: 290).foregroundColor(Look.ink).background(Look.canvas).preferredColorScheme(.dark)
    }

    private var codeWordView: some View {
        func row(_ icon: String, _ title: String, _ detail: String, _ run: @escaping () -> Void) -> some View {
            Button {
                showCodeWord = false
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { run() }
            } label: {
                HStack(spacing: 12) {
                    Image(systemName: icon).font(.system(size: 16)).foregroundColor(Look.accent).frame(width: 24).accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(title).font(.system(size: 13, weight: .semibold))
                        Text(detail).font(.system(size: 11.5)).foregroundColor(Look.muted).fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 12).padding(.vertical, 9).contentShape(Rectangle())
                .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Look.surface))
            }
            .buttonStyle(.plain)
        }
        return VStack(alignment: .leading, spacing: 8) {
            Text("Family code word & card").font(.system(size: 13, weight: .semibold))
            row("doc.on.doc", "Copy code word tips", "Short plain-text steps to agree in person") { model.copyFamilyPlan() }
            row("printer", "Save printable Family Safety Card (PDF)", "1-page fridge/wallet card with blank lines for your code word & callback numbers") { model.saveFamilyCardPDF() }
            Text("Heed never stores anything you write on the card.").font(.system(size: 11)).foregroundColor(Look.muted)
        }
        .padding(14).frame(width: 310).foregroundColor(Look.ink).background(Look.canvas).preferredColorScheme(.dark)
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

    private func chipLabel(_ title: String, _ icon: String) -> some View {
        HStack(spacing: inPopover ? 4 : 5) {
            Image(systemName: icon).font(.system(size: inPopover ? 11 : 12)).accessibilityHidden(true)
            Text(title).fixedSize(horizontal: true, vertical: false)
        }
    }

    private func screenMenuRow(_ icon: String, _ title: String, _ subtitle: String, action: @escaping () -> Void) -> some View {
        ScreenMenuRow(icon: icon, title: title, subtitle: subtitle, action: action)
    }

    private var chips: some View {
        let micActive = model.listening && !model.listeningCall
        let callActive = model.listening && model.listeningCall
        return VStack(spacing: 8) {
            HStack(spacing: inPopover ? 6 : 8) {
                Button(action: { model.checkClipboard() }) { chipLabel("Paste", "doc.on.clipboard") }
                    .buttonStyle(HeedButton(compact: true, tight: inPopover)).keyboardShortcut("v", modifiers: [.command, .shift]).help("Check what I copied (Shift-Command-V)")
                Button { showScreenMenu.toggle() } label: {
                    HStack(spacing: 4) {
                        chipLabel("Screen", "viewfinder")
                        Image(systemName: "chevron.down").font(.system(size: 8.5, weight: .semibold)).foregroundColor(Look.muted).accessibilityHidden(true)
                    }
                }
                .buttonStyle(HeedButton(compact: true, tight: inPopover))
                .disabled(model.busy)
                .help("Read an area, window, or your whole screen once without saving anything")
                .accessibilityLabel("Look at screen")
                .popover(isPresented: $showScreenMenu, arrowEdge: .top) {
                    VStack(alignment: .leading, spacing: 2) {
                        screenMenuRow("viewfinder", "Look at an area", "Drag a box (⇧⌘S)") { showScreenMenu = false; model.lookAtScreen(.part) }
                        screenMenuRow("macwindow", "Look at a window", "Click any app or browser window") { showScreenMenu = false; model.lookAtScreen(.window) }
                        screenMenuRow("display", "Look at whole screen", "Read everything on screen once") { showScreenMenu = false; model.lookAtScreen(.whole) }
                    }
                    .padding(6).frame(width: 244)
                    .background(Look.canvas).foregroundColor(Look.ink).preferredColorScheme(.dark)
                }
                Button(action: { model.toggleListening() }) { chipLabel(micActive ? "Listening" : "Listen", micActive ? "waveform" : "mic.fill") }
                    .buttonStyle(HeedButton(compact: true, tight: inPopover)).opacity(micActive ? 0.65 : 1).keyboardShortcut("l", modifiers: .command)
                    .help(micActive ? "Stop listening (Command-L)" : "Listen live through the microphone (Command-L)")
            }
            if model.callAudioOn {
                Button(action: { model.toggleCallListening() }) { Label(callActive ? "Stop listening to call" : "Listen to a call (the other side)", systemImage: callActive ? "stop.circle.fill" : "phone.arrow.down.left") }
                    .buttonStyle(HeedButton(compact: true, active: callActive)).help("Writes down the sound playing on this Mac, such as the other person on a call. Nothing is saved or sent.")
            }
        }
        .frame(maxWidth: .infinity)
    }

    private var canSend: Bool { !draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    /// The message box at the bottom, like a chat. Return sends.
    private var composer: some View {
        HStack(alignment: .bottom, spacing: 9) {
            roundIcon("paperclip", "Choose a file (Command-O)") { model.chooseFile() }.keyboardShortcut("o", modifiers: .command)
            TextField("Paste or type here…", text: $draft, axis: .vertical)
                .textFieldStyle(.plain).font(.system(size: 14)).lineLimit(1...6).padding(.vertical, 5)
                .focused($typing).onSubmit(send).onAppear { DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { typing = true } }
                .accessibilityLabel("Text to check").accessibilityHint("Type or paste a message, link, phone number or command, then press Return.")
            Button(action: send) {
                Image(systemName: "arrow.up").font(.system(size: 13, weight: .bold))
                    .foregroundColor(canSend ? .white : Look.muted).frame(width: 30, height: 30)
                    .background(Circle().fill(canSend ? Color(red: 0.271, green: 0.455, blue: 0.961) : Look.fill))
            }.buttonStyle(.plain).disabled(!canSend).help("Check it").accessibilityLabel("Check it")
                .animation(reduceMotion ? nil : .easeOut(duration: 0.16), value: canSend)
        }
        .padding(.horizontal, 9).padding(.vertical, 6)
        .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(Color.white.opacity(0.08)))
        .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).stroke(Color(red: 0.271, green: 0.455, blue: 0.961).opacity(typing || !draft.isEmpty ? 0.85 : 0.35), lineWidth: 1.25))
        .shadow(color: Color(red: 0.271, green: 0.455, blue: 0.961).opacity(typing ? 0.22 : 0), radius: 8)
        .animation(reduceMotion ? nil : .easeOut(duration: 0.22), value: typing)
    }

    private func roundIcon(_ name: String, _ label: String, _ run: @escaping () -> Void) -> some View {
        Button(action: run) { Image(systemName: name).font(.system(size: 14)).foregroundColor(Look.ink).frame(width: 30, height: 30).background(Circle().fill(Look.fill)) }
            .buttonStyle(.plain).help(label).accessibilityLabel(label)
    }

    @ViewBuilder private var welcome: some View {
        let tints: [Color] = [Color(red: 0.94, green: 0.50, blue: 0.55), Color(red: 0.95, green: 0.72, blue: 0.32), Color(red: 0.35, green: 0.78, blue: 0.74)]
        let big: CGFloat = model.easyOn ? 2 : 0
        VStack(alignment: .leading, spacing: inPopover ? 9 : 12) {
            dropCard
            Text("TRY ONE").font(.system(size: 11 + big, weight: .semibold)).tracking(1.3).foregroundColor(Look.muted).padding(.top, inPopover ? 1 : 3)
            LazyVGrid(columns: [GridItem(.flexible(), spacing: inPopover ? 8 : 10), GridItem(.flexible(), spacing: inPopover ? 8 : 10)], spacing: inPopover ? 8 : 10) {
                ForEach(Array(HeedExamples.all.enumerated()), id: \.offset) { n, ex in
                    ExampleCard(icon: ["building.columns", "shippingbox", "person.wave.2"][n % 3], title: ex.title, detail: "Made-up message", tint: tints[n % tints.count]) { model.note = ""; model.showHelp = false; model.text = ex.text; model.check() }
                }
                ExampleCard(icon: "questionmark.circle", title: "What can Heed do?", detail: "Quick tour", tint: Color(red: 0.42, green: 0.58, blue: 1)) { model.showHelp = true }
            }
            Text("Never paste passwords, codes, or card numbers.")
                .font(.system(size: 11 + big)).foregroundColor(Look.muted.opacity(0.85)).lineLimit(1).minimumScaleFactor(0.9)
        }
    }

    private func results(_ out: Outcome) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            let big: CGFloat = model.easyOn ? 4 : 0
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(out.headline ?? "").font(.system(size: 14 + big, weight: .semibold)).foregroundColor(Look.accent).accessibilityAddTraits(.isHeader).fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 4)
                Button { model.toggleReadAloud() } label: {
                    Label(model.speaking ? "Stop" : "Read", systemImage: model.speaking ? "stop.circle.fill" : "speaker.wave.2")
                }
                .buttonStyle(HeedButton(compact: true, tight: inPopover, active: model.speaking))
                .help(model.speaking ? "Stop reading aloud" : "Read these clues aloud on this Mac")
                .accessibilityLabel(model.speaking ? "Stop reading aloud" : "Read clues aloud")
                if out.summary != nil {
                    Button { model.copySummary() } label: {
                        Label(model.copied ? "Copied" : "Copy", systemImage: model.copied ? "checkmark" : "doc.on.doc")
                    }
                    .buttonStyle(HeedButton(compact: true, tight: inPopover))
                    .help("Copy a summary of what Heed noticed")
                    .accessibilityLabel("Copy a summary of what Heed noticed")
                }
            }
            if let link = model.firstLink, let parts = Model.siteBreakdown(for: link) {
                let isWarnHost = parts.via != nil || parts.label.contains("NUMBER")
                let barAccent = isWarnHost ? Color(red: 0.96, green: 0.68, blue: 0.28) : Color(red: 0.42, green: 0.58, blue: 1)
                HStack(spacing: 8) {
                    Image(systemName: parts.via != nil ? "arrow.turn.up.right" : (isWarnHost ? "number.circle" : "globe"))
                        .font(.system(size: 12.5, weight: .semibold)).foregroundColor(barAccent).accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 1) {
                        HStack(spacing: 5) {
                            Text(parts.label).font(.system(size: 10.5, weight: .semibold)).tracking(0.9).foregroundColor(isWarnHost ? barAccent : Look.muted)
                            if let via = parts.via {
                                Text("via " + via).font(.system(size: 10.5, weight: .medium)).foregroundColor(Look.muted.opacity(0.85)).lineLimit(1)
                            }
                        }
                        (Text(parts.prefix).foregroundColor(Look.muted.opacity(0.7)) + Text(parts.site).foregroundColor(Look.ink).fontWeight(.semibold))
                            .font(.system(size: 12.5))
                            .lineLimit(1).truncationMode(.middle)
                    }
                    Spacer(minLength: 4)
                    Button { model.copyDefangedLink() } label: {
                        Label(model.defangCopied ? "Copied" : "Copy safe text", systemImage: model.defangCopied ? "checkmark" : "link.badge.plus")
                    }
                    .buttonStyle(HeedButton(compact: true, tight: true))
                    .help("Copy as non-clickable text (hxxps://...) so messaging apps won't turn it into a link")
                    .accessibilityLabel("Copy safe non-clickable link text")
                }
                .padding(.horizontal, 11).padding(.vertical, 8)
                .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Look.surface))
                .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(isWarnHost ? barAccent.opacity(0.45) : Look.line, lineWidth: 1))
            }
            if (model.redirectsOn || model.domainAgeOn) && model.firstLink != nil {
                let linkButtons = Group {
                    if model.redirectsOn {
                        Button { model.traceLink() } label: {
                            Label(model.tracing ? "Following redirects…" : "Where does this link go?", systemImage: "arrow.triangle.turn.up.right.diamond")
                        }
                        .buttonStyle(HeedButton(compact: true))
                        .disabled(model.tracing)
                        .help("Follows the link's redirects without opening the page. Contacts the site only when you press this.")
                    }
                    if model.domainAgeOn {
                        Button { model.checkDomainAge() } label: {
                            Label(model.checkingAge ? "Checking age…" : "How old is this site?", systemImage: "calendar.badge.clock")
                        }
                        .buttonStyle(HeedButton(compact: true))
                        .disabled(model.checkingAge)
                        .help("Checks public RDAP registration records to see when this domain was created. Contacts rdap.org only when you press this.")
                    }
                }
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 8) { linkButtons }
                    VStack(alignment: .leading, spacing: 6) { linkButtons }
                }
            }
            MoreBelow {
                VStack(alignment: .leading, spacing: 10) {
                    let shown = model.easyOn ? Array((out.blocks ?? []).prefix(3)) : (out.blocks ?? [])
                    VStack(spacing: 8) {
                        ForEach(Array(shown.enumerated()), id: \.offset) { idx, block in
                            ClueCard(block: block, index: idx, big: big, reduceMotion: reduceMotion)
                        }
                    }
                    if model.easyOn && (out.blocks ?? []).count > 3 {
                        Text("Showing the first 3 things. Turn off Easy reading in Settings to see all \((out.blocks ?? []).count).").font(.system(size: 12 + big)).foregroundColor(Look.muted)
                    }
                    if (out.blocks ?? []).count >= 2 {
                        HStack(spacing: 8) {
                            Button { model.copyAskNote() } label: {
                                Label(model.askCopied ? "Note copied" : "Ask someone you trust", systemImage: model.askCopied ? "checkmark" : "person.2")
                            }.buttonStyle(HeedButton(compact: true))
                            Button { model.showAfter = true; model.showPrivacy = false; model.showSetup = false } label: {
                                Label("Already clicked?", systemImage: "exclamationmark.circle")
                            }.buttonStyle(HeedButton(compact: true))
                            Spacer(minLength: 0)
                        }
                        .padding(.top, 2)
                    } else if (out.headline ?? "").lowercased().hasPrefix("nothing stood out") {
                        HStack(spacing: 8) {
                            Button { model.copyAskNote() } label: {
                                Label(model.askCopied ? "Note copied" : "Still unsure? Ask someone you trust", systemImage: model.askCopied ? "checkmark" : "person.2")
                            }.buttonStyle(HeedButton(compact: true))
                            Spacer(minLength: 0)
                        }
                        .padding(.top, 2)
                    }
                    Text("Clues, not a verdict — check another way using a number or website you already have.")
                        .font(.system(size: 11 + big)).foregroundColor(Look.muted).fixedSize(horizontal: false, vertical: true).padding(.top, 2)
                }
            }
            .frame(maxHeight: .infinity)
        }
        .frame(maxHeight: .infinity, alignment: .top)
    }

    private var groupDivider: some View {
        Rectangle().fill(Look.line).frame(height: 1).padding(.leading, 46)
    }

    private func groupedCard<C: View>(@ViewBuilder _ content: () -> C) -> some View {
        VStack(alignment: .leading, spacing: 0) { content() }
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Look.notice))
            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(Look.line, lineWidth: 1))
    }

    private func sectionLabel(_ t: String) -> some View {
        Text(t.uppercased()).font(.system(size: 11, weight: .semibold)).tracking(1.1).foregroundColor(Look.muted).padding(.top, 4).accessibilityAddTraits(.isHeader)
    }

    private func toggleRow(_ icon: String, _ title: String, _ detail: String, _ on: Binding<Bool>, grouped: Bool = true) -> some View {
        let row = HStack(alignment: .center, spacing: 11) {
            Image(systemName: icon).font(.system(size: 14.5)).foregroundColor(Look.accent).frame(width: 24).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.system(size: 13, weight: .semibold))
                Text(detail).font(.system(size: 11.5)).foregroundColor(Look.muted).fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 8)
            Toggle("", isOn: on).labelsHidden().toggleStyle(.switch).tint(Color(red: 0.271, green: 0.455, blue: 0.961)).accessibilityLabel(title)
        }
        .padding(.horizontal, 12).padding(.vertical, 9.5)
        .frame(maxWidth: .infinity, alignment: .leading)
        return Group {
            if grouped { row }
            else {
                row.background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Look.notice))
                    .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(Look.line, lineWidth: 1))
            }
        }
    }

    private func setupRow(_ icon: String, _ title: String, _ why: String, ok: Bool, action: String, grouped: Bool = true, run: @escaping () -> Void) -> some View {
        let accentBlue = Color(red: 0.42, green: 0.58, blue: 1)
        let row = HStack(alignment: .center, spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 8.5, style: .continuous)
                    .fill(accentBlue.opacity(0.13))
                    .frame(width: 32, height: 32)
                Image(systemName: icon)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(accentBlue)
            }
            .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.system(size: 13, weight: .semibold)).foregroundColor(Look.ink)
                Text(why).font(.system(size: 11.5)).foregroundColor(Look.muted).fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 8)
            if ok {
                HStack(spacing: 4) {
                    Image(systemName: "checkmark.circle.fill").font(.system(size: 12))
                    Text("Allowed").font(.system(size: 11.5, weight: .semibold))
                }
                .foregroundColor(accentBlue)
                .padding(.horizontal, 9).padding(.vertical, 4)
                .background(Capsule().fill(accentBlue.opacity(0.13)))
            }
            else { Button(action, action: run).buttonStyle(HeedButton(compact: true)) }
        }
        .padding(.horizontal, 12).padding(.vertical, 10.5)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
        return Group {
            if grouped { row }
            else {
                row.background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Look.notice))
                    .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(Look.line, lineWidth: 1))
            }
        }
    }

    /// Calm, centered Apple-native first-run Welcome screen. Zero clutter, zero clipping, everything optional.
    private var onboardingView: some View {
        let accentBlue = Color(red: 0.42, green: 0.58, blue: 1)
        let screenWhy = model.screenOK
            ? "Ready to read any box you draw on screen."
            : "Read a box you draw on screen once. macOS will ask to reopen Heed."
        return VStack(spacing: 0) {
            ScrollView(.vertical, showsIndicators: false) {
                VStack(spacing: 16) {
                    VStack(spacing: 10) {
                        ZStack {
                            Circle()
                                .fill(RadialGradient(colors: [accentBlue.opacity(0.24), .clear], center: .center, startRadius: 4, endRadius: 54))
                                .frame(width: 108, height: 108)
                            Image(nsImage: HeedMark.tile(pixels: 256, fullBleed: true))
                                .resizable().interpolation(.high)
                                .frame(width: 64, height: 64)
                                .shadow(color: Color.black.opacity(0.45), radius: 12, y: 5)
                        }
                        .accessibilityHidden(true)
                        .padding(.bottom, -6)

                        Text("Welcome to Heed")
                            .font(.system(size: 22, weight: .bold))
                            .tracking(-0.2)
                            .foregroundColor(Look.ink)
                            .accessibilityAddTraits(.isHeader)

                        Text("A quiet second look for messages, links, screenshots, calls, and downloads — in plain words.")
                            .font(.system(size: 13))
                            .foregroundColor(Look.muted)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: 380)

                        HStack(spacing: 8) {
                            Text("On this Mac by default")
                            Text("·").foregroundColor(Look.muted.opacity(0.5))
                            Text("Clues, not verdicts")
                            Text("·").foregroundColor(Look.muted.opacity(0.5))
                            Text("Nothing saved")
                        }
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundColor(Look.ink.opacity(0.68))
                        .padding(.top, 2)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.top, 8)

                    VStack(alignment: .leading, spacing: 8) {
                        Text("Optional macOS permissions")
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundColor(Look.muted)
                            .padding(.leading, 4)

                        groupedCard {
                            setupRow("magnifyingglass", "Look at part of my screen", screenWhy, ok: model.screenOK, action: screenAsked ? "Open Settings" : "Turn on") {
                                if screenAsked {
                                    Access.openScreenSettings()
                                } else {
                                    screenAsked = true
                                    _ = CGRequestScreenCaptureAccess()
                                }
                            }
                            if !model.screenOK && screenAsked {
                                groupDivider
                                HStack(spacing: 10) {
                                    Text("Click “Open System Settings” in Apple’s prompt, switch Heed on, then click “Quit & Reopen” (or press Restart here).")
                                        .font(.system(size: 11.5)).foregroundColor(Look.muted).fixedSize(horizontal: false, vertical: true)
                                    Spacer(minLength: 8)
                                    Button("Restart Heed") { Access.restart() }.buttonStyle(HeedButton(prominent: true, compact: true))
                                }
                                .padding(.horizontal, 12).padding(.vertical, 9)
                            }
                            if SpeechEngine.supportsOnDevice {
                                groupDivider
                                setupRow("mic", "Listen live", "Hear a call or voicemail on speaker — stays on this Mac.", ok: model.micOK, action: Access.microphoneAsked ? "Open Settings" : "Turn on") {
                                    if Access.microphoneAsked { Access.openMicrophoneSettings() }
                                    else { AVCaptureDevice.requestAccess(for: .audio) { _ in DispatchQueue.main.async { self.model.refreshAccess() } } }
                                }
                            }
                        }

                        Text("You can skip these or change them anytime in Settings (⌘,).")
                            .font(.system(size: 11.5))
                            .foregroundColor(Look.muted.opacity(0.85))
                            .frame(maxWidth: .infinity, alignment: .center)
                            .padding(.top, 2)
                    }
                }
                .padding(.bottom, 12)
            }
            .frame(maxHeight: .infinity)

            Rectangle().fill(Look.line).frame(height: 1)
                .padding(.bottom, 12)
            HStack {
                if onboardingFinishing {
                    Spacer()
                    HStack(spacing: 6) {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: 13))
                            .foregroundColor(accentBlue)
                        Text("All set — opening Heed…")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundColor(Look.ink)
                    }
                    .transition(.opacity.combined(with: .scale(scale: 0.96)))
                    Spacer()
                } else {
                    Button("Skip for now") {
                        UserDefaults.standard.set(true, forKey: "heed-setup-seen")
                        withAnimation(.easeInOut(duration: 0.24)) { model.showSetup = false }
                    }
                    .buttonStyle(.plain).font(.system(size: 12.5, weight: .medium)).foregroundColor(Look.muted)
                    .keyboardShortcut(.escape, modifiers: [])
                    Spacer()
                    Button("Start using Heed") {
                        UserDefaults.standard.set(true, forKey: "heed-setup-seen")
                        withAnimation(.easeInOut(duration: 0.24)) { model.showSetup = false; showIntro = !reduceMotion }
                    }.buttonStyle(HeedButton(prominent: true, compact: true))
                }
            }
            .animation(.easeInOut(duration: 0.22), value: onboardingFinishing)
        }
        .frame(maxHeight: .infinity)
        .onAppear {
            model.refreshAccess()
            if model.screenOK { screenAsked = false }
            maybeAutoFinishOnboarding()
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            model.refreshAccess()
            if model.screenOK { screenAsked = false }
            maybeAutoFinishOnboarding()
        }
        .onReceive(Timer.publish(every: 2, on: .main, in: .common).autoconnect()) { _ in
            model.refreshAccess()
            if model.screenOK { screenAsked = false }
            maybeAutoFinishOnboarding()
        }
        .onChange(of: model.screenOK) { _ in maybeAutoFinishOnboarding() }
        .onChange(of: model.micOK) { _ in maybeAutoFinishOnboarding() }
        .onDisappear { onboardingFinishing = false }
    }

    private func maybeAutoFinishOnboarding() {
        let allAllowed = model.screenOK && (!SpeechEngine.supportsOnDevice || model.micOK)
        guard allAllowed, model.showSetup, !onboardingFinishing, !CommandLine.arguments.contains("--setup") else { return }
        withAnimation(.easeInOut(duration: 0.22)) { onboardingFinishing = true }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.95) {
            guard self.model.showSetup else { self.onboardingFinishing = false; return }
            UserDefaults.standard.set(true, forKey: "heed-setup-seen")
            withAnimation(.easeInOut(duration: 0.28)) {
                self.model.showSetup = false
                self.onboardingFinishing = false
                self.showIntro = !self.reduceMotion
            }
        }
    }

    private var setupView: some View {
        let extrasOnCount = (model.callAudioOn ? 1 : 0) + (model.nudgeOn ? 1 : 0) + (model.watchDownloadsOn ? 1 : 0) + (model.redirectsOn ? 1 : 0) + (model.domainAgeOn ? 1 : 0)
        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 11) {
                Image(nsImage: HeedMark.tile(pixels: 128, fullBleed: true)).resizable().interpolation(.high).frame(width: 32, height: 32).accessibilityHidden(true)
                Text(settingsOnly ? "Settings" : "Optional setup").font(.system(size: 18, weight: .bold)).foregroundColor(Look.ink).accessibilityAddTraits(.isHeader)
                Spacer(minLength: 4)
            }
            if settingsOnly {
                Picker("Settings section", selection: $settingsTab) {
                    Text("General").tag(0)
                    Text(extrasOnCount > 0 ? "Privacy & Extras (\(extrasOnCount) on)" : "Privacy & Extras").tag(1)
                }
                .pickerStyle(.segmented).labelsHidden()
            } else {
                Text("Heed works without any of these. Turn on only what you want. Checks stay on this Mac unless you switch on a link or registration lookup.")
                    .font(.system(size: 12.5)).foregroundColor(Look.muted).fixedSize(horizontal: false, vertical: true)
            }
            MoreBelow {
                VStack(alignment: .leading, spacing: 10) {
                    if !settingsOnly || settingsTab == 0 {
                        sectionLabel("Permissions & speech")
                        groupedCard {
                            setupRow("magnifyingglass", "Look at part of my screen", model.screenOK ? "Ready to read any box you draw on screen." : "Read a box you draw on screen once. macOS asks to reopen Heed.", ok: model.screenOK, action: screenAsked ? "Open Settings" : "Turn on") {
                                if screenAsked {
                                    Access.openScreenSettings()
                                } else {
                                    screenAsked = true
                                    _ = CGRequestScreenCaptureAccess()
                                }
                            }
                            if !model.screenOK && screenAsked {
                                groupDivider
                                HStack(spacing: 10) {
                                    Text("Click “Open System Settings”, switch Heed on, then click “Quit & Reopen” (or restart Heed once here).").font(.system(size: 11.5)).foregroundColor(Look.muted).fixedSize(horizontal: false, vertical: true)
                                    Spacer(minLength: 8)
                                    Button("Restart Heed") { Access.restart() }.buttonStyle(HeedButton(prominent: true, compact: true))
                                }
                                .padding(.horizontal, 12).padding(.vertical, 9)
                            }
                            groupDivider
                            if SpeechEngine.supportsOnDevice {
                                setupRow("mic", "Listen live", "Hear a call or voicemail through the mic on this Mac.", ok: model.micOK, action: Access.microphoneAsked ? "Open Settings" : "Turn on") {
                                    if Access.microphoneAsked { Access.openMicrophoneSettings() }
                                    else { AVCaptureDevice.requestAccess(for: .audio) { _ in DispatchQueue.main.async { self.model.refreshAccess() } } }
                                }
                                groupDivider
                                HStack(alignment: .center, spacing: 12) {
                                    ZStack {
                                        RoundedRectangle(cornerRadius: 8.5, style: .continuous)
                                            .fill(Color(red: 0.42, green: 0.58, blue: 1).opacity(0.13))
                                            .frame(width: 32, height: 32)
                                        Image(systemName: "globe")
                                            .font(.system(size: 14, weight: .semibold))
                                            .foregroundColor(Color(red: 0.42, green: 0.58, blue: 1))
                                    }
                                    .accessibilityHidden(true)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text("Listen live language").font(.system(size: 13, weight: .semibold))
                                        Text("On-device speech language for calls and voice notes.").font(.system(size: 11.5)).foregroundColor(Look.muted).fixedSize(horizontal: false, vertical: true)
                                    }
                                    Spacer(minLength: 8)
                                    Picker("Speech language", selection: $model.speechLocaleId) {
                                        ForEach(SpeechEngine.localeOptions, id: \.id) { opt in
                                            Text(opt.name).tag(opt.id)
                                        }
                                    }
                                    .labelsHidden().frame(width: 142)
                                }
                                .padding(.horizontal, 12).padding(.vertical, 10.5)
                            } else {
                                setupRow("mic", "Listen live", "Enable Dictation in System Settings → Keyboard to use on-device speech.", ok: false, action: "Unavailable") {}
                                    .disabled(true)
                            }
                        }

                        sectionLabel("Window & display")
                        groupedCard {
                            VStack(alignment: .leading, spacing: 6) {
                                HStack {
                                    Text("Menu bar panel size").font(.system(size: 13, weight: .semibold))
                                    Spacer()
                                    Text("or drag corner").font(.system(size: 11)).foregroundColor(Look.muted)
                                }
                                Picker("Size of the menu bar panel", selection: panelChoice) {
                                    ForEach(Model.panelSizes, id: \.name) { Text($0.name).tag($0.name) }
                                }.pickerStyle(.segmented).labelsHidden()
                            }
                            .padding(.horizontal, 12).padding(.vertical, 10)
                            groupDivider
                            toggleRow("textformat.size", "Easy reading", "Bigger text and the first three clues only.", $model.easyOn)
                            if settingsOnly {
                                groupDivider
                                toggleRow("pin", "Keep window on top", "Float Heed above Mail or your browser while checking.", $model.keepOnTop)
                                groupDivider
                                toggleRow("dock.rectangle", "Show in the Dock", "Keep Heed in the Dock even when closed.", $model.dockOn)
                                groupDivider
                                toggleRow("menubar.rectangle", "Start quietly in menu bar", "Launch in the menu bar without opening the full window.", $model.startQuietly)
                                groupDivider
                                toggleRow("power", "Open at login", "Have Heed ready in the menu bar when you sign in.", $model.loginOn)
                            }
                        }
                    }

                    if settingsOnly && settingsTab == 1 {
                        sectionLabel("Privacy")
                        groupedCard {
                            HStack(alignment: .center, spacing: 11) {
                                Image(systemName: "timer").font(.system(size: 14.5)).foregroundColor(Look.accent).frame(width: 24).accessibilityHidden(true)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("Auto-clear when idle").font(.system(size: 13, weight: .semibold))
                                    Text("Wipes checked text and clues automatically after inactivity.").font(.system(size: 11.5)).foregroundColor(Look.muted).fixedSize(horizontal: false, vertical: true)
                                }
                                Spacer(minLength: 8)
                                Picker("Auto-clear when idle", selection: $model.autoClearMinutes) {
                                    Text("Off").tag(0)
                                    Text("5 min").tag(5)
                                    Text("10 min").tag(10)
                                    Text("30 min").tag(30)
                                }
                                .labelsHidden().frame(width: 92)
                            }
                            .padding(.horizontal, 12).padding(.vertical, 9.5)
                        }

                        sectionLabel("Optional helpers (off by default)")
                        groupedCard {
                            toggleRow("arrow.down.circle", "Watch Downloads for new files", "Nudge with a blue dot when a new download arrives (never opened). Only need one if StillSentry’s check is on.", $model.watchDownloadsOn)
                            groupDivider
                            toggleRow("phone.arrow.down.left", "Listen to a call (the other side)", SpeechEngine.supportsOnDevice ? "Transcribe Mac playback audio (needs Screen Recording). Nothing saved; tell anyone on the call." : "On-device speech recognition isn’t available on this Mac.", $model.callAudioOn)
                                .disabled(!SpeechEngine.supportsOnDevice)
                            groupDivider
                            toggleRow("doc.on.clipboard", "Nudge me about copied text", "Blue dot & alert if copied text mentions money, codes, or a lookalike link. Stays on this Mac.", $model.nudgeOn)
                            groupDivider
                            toggleRow("arrow.triangle.turn.up.right.diamond", "Show where a link goes", "Adds a button to follow redirects without opening the page. Contacts the site only when pressed.", $model.redirectsOn)
                            groupDivider
                            toggleRow("calendar.badge.clock", "Check how old a site is (RDAP)", "Adds a button to look up domain registration age via rdap.org. Contacts registry only when pressed.", $model.domainAgeOn)
                        }

                        sectionLabel("Shortcuts & reset")
                        shortcutsCard
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Heed keeps no history of what you check. These clear its settings and cache.").font(.system(size: 11.5)).foregroundColor(Look.muted).fixedSize(horizontal: false, vertical: true)
                            HStack(spacing: 8) {
                                Button("Reset Heed…") { Cleanup.askReset() }.buttonStyle(HeedButton(compact: true))
                                Button("Uninstall Heed…") { Cleanup.askUninstall() }.buttonStyle(HeedButton(compact: true))
                                Spacer()
                                Button("About Heed") { NotificationCenter.default.post(name: .heedAbout, object: nil) }.buttonStyle(HeedButton(compact: true))
                            }
                        }
                    }
                }
            }
            .frame(maxHeight: .infinity)
            Rectangle().fill(Look.line).frame(height: 1)
            HStack {
                Text("Checks stay on this Mac unless you switch on a lookup.").font(.system(size: 11.5)).foregroundColor(Look.muted)
                Spacer()
                Button(settingsOnly ? "Done" : "Continue to Heed") {
                    UserDefaults.standard.set(true, forKey: "heed-setup-seen")
                    if settingsOnly { NotificationCenter.default.post(name: .heedCloseSettings, object: nil) }
                    else { model.showSetup = false; showIntro = !reduceMotion }
                }.buttonStyle(HeedButton(compact: true))
                    .keyboardShortcut(.escape, modifiers: [])
            }
        }
        .frame(maxHeight: .infinity)
        .onAppear {
            model.refreshAccess()
            if model.screenOK { screenAsked = false }
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            model.refreshAccess()
            if model.screenOK { screenAsked = false }
        }
        .onReceive(Timer.publish(every: 2, on: .main, in: .common).autoconnect()) { _ in
            guard NSApp.isActive || screenAsked else { return }
            model.refreshAccess()
            if model.screenOK { screenAsked = false }
        }
    }

    private var shortcutsCard: some View {
        let items: [(String, String)] = [
            ("⌃⌥H", "Check copied anywhere"),
            ("⇧⌘V", "Paste & check"),
            ("⇧⌘S", "Look at screen area"),
            ("⌘L", "Listen live"),
            ("⌘O", "Choose a file"),
            ("⌘K", "Clear everything"),
            ("⌘,", "Open Settings"),
            ("Esc", "Close panel / Settings"),
        ]
        return VStack(alignment: .leading, spacing: 8) {
            Text("Keyboard shortcuts").font(.system(size: 13, weight: .semibold))
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], alignment: .leading, spacing: 7) {
                ForEach(items, id: \.0) { key, desc in
                    HStack(spacing: 7) {
                        Text(key)
                            .font(.system(size: 11, weight: .semibold))
                            .tracking(0.8)
                            .foregroundColor(Look.ink)
                            .fixedSize(horizontal: true, vertical: false)
                            .frame(minWidth: 44)
                            .padding(.horizontal, 6).padding(.vertical, 3)
                            .background(RoundedRectangle(cornerRadius: 6, style: .continuous).fill(Look.fill))
                            .overlay(RoundedRectangle(cornerRadius: 6, style: .continuous).stroke(Look.line, lineWidth: 1))
                        Text(desc).font(.system(size: 11.5)).foregroundColor(Look.muted).lineLimit(1).minimumScaleFactor(0.85)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
        }
        .padding(12).frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Look.notice))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(Look.line, lineWidth: 1))
    }

    private static let privacyItems: [(icon: String, name: String, what: String, look: String, pane: String)] = [
        ("rectangle.dashed.badge.record", "Screen Recording", "Apps here can see everything on your screen, including passwords you type and messages you read.", "Keep only apps you use and trust, such as a meeting or screenshot tool.", "Privacy_ScreenCapture"),
        ("mic", "Microphone", "Apps here can listen through your microphone.", "A calling or recording app makes sense; a random utility usually does not.", "Privacy_Microphone"),
        ("camera", "Camera", "Apps here can use your camera.", "Keep only video-call or photo apps you trust.", "Privacy_Camera"),
        ("keyboard", "Input Monitoring", "Apps here can see what you type, even in other apps.", "Very few apps need this. Switch off anything you do not recognize.", "Privacy_ListenEvent"),
        ("hand.point.up.left", "Accessibility", "Apps here can control your Mac, click buttons, and read the screen.", "Powerful. Keep only tools you chose to install and still use.", "Privacy_Accessibility"),
        ("externaldrive", "Full Disk Access", "Apps here can read almost every file on your Mac.", "Keep only backup, security, or cleanup tools you trust.", "Privacy_AllFiles"),
    ]

    private var privacyView: some View {
        let big: CGFloat = model.easyOn ? 2 : 0
        return MoreBelow {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .firstTextBaseline) {
                    Text("Who can see or hear this Mac?").font(.system(size: 15 + big, weight: .semibold)).foregroundColor(Look.accent).accessibilityAddTraits(.isHeader)
                    Spacer(minLength: 4)
                    Button("Done") { model.showPrivacy = false }
                        .buttonStyle(HeedButton(compact: true, tight: true))
                        .keyboardShortcut(.escape, modifiers: [])
                }
                Text("macOS keeps lists of which apps can watch your screen, listen, or control your Mac. Open each list in System Settings and switch off anything you don’t recognize.")
                    .font(.system(size: 12 + big)).foregroundColor(Look.muted).fixedSize(horizontal: false, vertical: true)
                if model.stillSentryInstalled {
                    HStack(alignment: .center, spacing: 11) {
                        Image(systemName: "shield.lefthalf.filled").font(.system(size: 15)).foregroundColor(Color(red: 0.42, green: 0.58, blue: 1)).frame(width: 24).accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("See live access in StillSentry").font(.system(size: 13 + big, weight: .semibold))
                            Text("Shows which apps use your microphone, camera, or system audio right now, and which have Screen Recording permission.")
                                .font(.system(size: 11.5 + big)).foregroundColor(Look.muted).fixedSize(horizontal: false, vertical: true)
                        }
                        Spacer(minLength: 6)
                        Button("Open") { Access.openStillSentry() }
                            .buttonStyle(HeedButton(compact: true, tight: true))
                    }
                    .padding(12).frame(maxWidth: .infinity, alignment: .leading)
                    .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Look.surface))
                    .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(Color(red: 0.271, green: 0.455, blue: 0.961).opacity(0.42), lineWidth: 1))
                }
                groupedCard {
                    ForEach(Array(Self.privacyItems.enumerated()), id: \.offset) { idx, item in
                        if idx > 0 { groupDivider }
                        HStack(alignment: .center, spacing: 11) {
                            Image(systemName: item.icon).font(.system(size: 14.5)).foregroundColor(Look.accent).frame(width: 24).accessibilityHidden(true)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(item.name).font(.system(size: 13 + big, weight: .semibold))
                                Text(item.what + " " + item.look).font(.system(size: 11.5 + big)).foregroundColor(Look.muted).fixedSize(horizontal: false, vertical: true)
                            }
                            Spacer(minLength: 8)
                            Button {
                                if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?" + item.pane) { NSWorkspace.shared.open(url) }
                            } label: {
                                Label("Open", systemImage: "arrow.up.right")
                            }
                            .buttonStyle(HeedButton(compact: true, tight: true))
                            .accessibilityLabel("Open the " + item.name + " list in System Settings")
                        }
                        .padding(.horizontal, 12).padding(.vertical, 9.5)
                    }
                }
                if !model.stillSentryInstalled {
                    Text("Want to see which apps are using your microphone, camera, or system audio right now, and which apps have Screen Recording permission? [StillSentry](https://stillsentry.com/) watches your Mac locally.")
                        .font(.system(size: 11.5 + big)).foregroundColor(Look.muted).tint(Look.accent).fixedSize(horizontal: false, vertical: true)
                }
                Text("An app being on a list does not mean it is doing anything wrong, and an empty list does not prove nothing is watching.").font(.system(size: 11.5 + big)).foregroundColor(Look.muted).fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxHeight: .infinity)
        .onAppear { model.refreshStillSentryStatus() }
    }

    private var afterView: some View {
        let help = model.engine?.afterHelp()
        let big: CGFloat = model.easyOn ? 2 : 0
        return MoreBelow {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(help?.title ?? "Already clicked, paid or shared something?").font(.system(size: 15 + big, weight: .semibold)).foregroundColor(Look.accent).accessibilityAddTraits(.isHeader).fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 4)
                    Button { model.copyAfterSteps() } label: {
                        Label(model.afterCopied ? "Copied" : "Copy steps", systemImage: model.afterCopied ? "checkmark" : "doc.on.doc")
                    }
                    .buttonStyle(HeedButton(compact: true, tight: true))
                    .help("Copy these recovery steps so you can save or share them")
                    Button("Done") { model.showAfter = false }
                        .buttonStyle(HeedButton(compact: true, tight: true))
                        .keyboardShortcut(.escape, modifiers: [])
                }
                Text(help?.intro ?? "").font(.system(size: 12 + big)).foregroundColor(Look.muted).fixedSize(horizontal: false, vertical: true)
                groupedCard {
                    ForEach(Array((help?.groups ?? []).enumerated()), id: \.element.id) { idx, g in
                        if idx > 0 { Rectangle().fill(Look.line).frame(height: 1) }
                        VStack(alignment: .leading, spacing: 4) {
                            Text(g.when).font(.system(size: 13 + big, weight: .semibold))
                            ForEach(Array(g.steps.enumerated()), id: \.offset) { i, step in
                                Text("\(i + 1). " + step).font(.system(size: 12 + big)).foregroundColor(Look.ink.opacity(0.85)).fixedSize(horizontal: false, vertical: true)
                            }
                        }
                        .padding(12).frame(maxWidth: .infinity, alignment: .leading)
                        .accessibilityElement(children: .combine)
                    }
                }
                if let r = help?.report, let url = URL(string: r.href) { Link(r.text, destination: url).font(.system(size: 12 + big, weight: .semibold)).foregroundColor(Look.gold) }
                Text(help?.elsewhere ?? "").font(.system(size: 11.5 + big)).foregroundColor(Look.muted).fixedSize(horizontal: false, vertical: true)
                HStack(alignment: .center, spacing: 10) {
                    Image(systemName: "graduationcap.fill").font(.system(size: 13.5)).foregroundColor(Look.accent).frame(width: 22).accessibilityHidden(true)
                    Text("Once you’re safe, practice spotting the latest tricks in 3 minutes — free for you and your family.")
                        .font(.system(size: 11.5 + big)).foregroundColor(Look.muted).fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 6)
                    Link(destination: URL(string: "https://stillsentry.com/training/")!) {
                        Label("Free training", systemImage: "arrow.up.right")
                            .font(.system(size: 11.5, weight: .semibold)).foregroundColor(Look.accent)
                            .padding(.horizontal, 10).padding(.vertical, 5)
                            .background(Capsule().fill(Color(red: 0.271, green: 0.455, blue: 0.961).opacity(0.14)))
                            .overlay(Capsule().stroke(Color(red: 0.271, green: 0.455, blue: 0.961).opacity(0.32), lineWidth: 1))
                    }
                    .accessibilityLabel("Open free training at stillsentry.com")
                }
                .padding(11).frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Look.surface))
                .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(Look.line, lineWidth: 1))
            }
        }
        .frame(maxHeight: .infinity)
    }

    /// Everything is in plain sight: 6 roomy labeled buttons, no crowding. (About stays in the Heed menu & Settings.)
    private var footer: some View {
        HStack(spacing: 0) {
            FootButton(icon: model.askCopied ? "checkmark" : "person.2", title: model.askCopied ? "Copied" : "Ask a friend", help: "Copy a note for someone you trust") { model.copyAskNote() }
            FootButton(icon: "exclamationmark.circle", title: "I clicked", help: "Already clicked or paid? What to do now", active: model.showAfter) { model.showAfter.toggle(); model.showPrivacy = false; model.showSetup = false }
            FootButton(icon: "eye", title: "Privacy", help: "Who can see or hear this Mac?", active: model.showPrivacy) { model.showPrivacy.toggle(); model.showAfter = false; model.showSetup = false }
            FootButton(icon: model.planCopied ? "checkmark" : "key", title: model.planCopied ? "Copied" : "Code word", help: "Copy code word tips or save a printable Family Safety Card PDF", active: showCodeWord) { showCodeWord.toggle() }
                .popover(isPresented: $showCodeWord, arrowEdge: .bottom) { codeWordView }
            FootButton(icon: "questionmark.circle", title: "Why", help: "Why Heed, and what it is for", active: showWhy) { showWhy.toggle() }
                .popover(isPresented: $showWhy, arrowEdge: .bottom) { WhyView() }
            FootButton(icon: "gearshape", title: "Settings", help: "Settings (Command-comma)") { NotificationCenter.default.post(name: .heedOpenSettings, object: nil) }
                .disabled(model.showSetup)
        }
    }
}

private struct ScreenMenuRow: View {
    let icon: String, title: String, subtitle: String, action: () -> Void
    @State private var hover = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Image(systemName: icon).font(.system(size: 13, weight: .medium)).foregroundColor(Look.accent)
                    .frame(width: 24, height: 24)
                    .background(RoundedRectangle(cornerRadius: 6, style: .continuous).fill(Look.accent.opacity(0.14)))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 1) {
                    Text(title).font(.system(size: 13, weight: .semibold)).foregroundColor(Look.ink)
                    Text(subtitle).font(.system(size: 11)).foregroundColor(Look.muted)
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 8).padding(.vertical, 7)
            .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(hover ? Color.white.opacity(0.08) : .clear))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hover = $0 }
    }
}
