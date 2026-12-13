import SwiftUI
import AppKit
import AVFoundation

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
            VStack(alignment: .leading, spacing: inPopover ? 8 : 10) {
                header
                footer
                Rectangle().fill(Look.line).frame(height: 1)
                if panelOpen {
                    Button(action: {
                        if model.showSetup { UserDefaults.standard.set(true, forKey: "heed-setup-seen") }
                        model.showSetup = false; model.showAfter = false; model.showPrivacy = false
                    }) { Label("Back", systemImage: "chevron.left") }
                        .buttonStyle(.plain).foregroundColor(Look.accent).font(.system(size: 13, weight: .medium)).keyboardShortcut(.escape, modifiers: [])
                    if model.showSetup { setupView } else if model.showAfter { afterView } else { privacyView }
                } else {
                    conversation
                    HStack(spacing: 8) { PauseButton(); TrainingPill() }.frame(maxWidth: .infinity)
                    chips
                    composer
                }
            }
            .padding(.horizontal, inPopover ? 14 : 16).padding(.top, inPopover ? 10 : 14).padding(.bottom, inPopover ? 12 : 16)
        }
        .frame(minWidth: 400, idealWidth: 500, maxWidth: .infinity, minHeight: 560, idealHeight: 760, maxHeight: .infinity)
        .overlay(alignment: .bottomTrailing) { if inPopover { resizeGrip } }
        .foregroundColor(Look.ink)
        .preferredColorScheme(.dark)
        .overlay { if dropping { DropOverlay(reduceMotion: reduceMotion) } }
        .overlay { if showIntro { PauseIntro { showIntro = false } } }
        .animation(.easeOut(duration: 0.18), value: dropping)
        .onChange(of: model.clearToken) { _ in pending = "" }
        .onChange(of: model.text) { _ in if model.showingFile && model.text.isEmpty { return }; model.showingFile = false; model.check() }
        .onDrop(of: [.fileURL], isTargeted: $dropping) { providers in
            guard let provider = providers.first else { return false }
            _ = provider.loadObject(ofClass: URL.self) { url, _ in
                if let url = url { DispatchQueue.main.async { model.checkAnything(url: url) } }
            }
            return true
        }
    }

    private var canClear: Bool {
        !model.text.isEmpty || !pending.isEmpty || model.outcome != nil || !model.note.isEmpty || model.answer != nil || model.showHelp || model.listening || panelOpen
    }

    private var header: some View {
        HStack(alignment: .center, spacing: 12) {
            Image(nsImage: HeedMark.tile(pixels: 160)).resizable().interpolation(.high)
            .frame(width: 32, height: 32).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 1) {
                Text("HEED").font(.system(size: 17, weight: .semibold)).tracking(4).foregroundColor(Look.ink)
                Text("Pause. Look closer. · by StillSentry").font(.system(size: 12)).foregroundColor(Look.muted).lineLimit(1).minimumScaleFactor(0.8)
            }
            Spacer(minLength: 6)
            if inPopover {
                Button { NotificationCenter.default.post(name: .heedPopOut, object: nil) } label: { Image(systemName: "macwindow.on.rectangle") }
                    .buttonStyle(.plain).foregroundColor(Look.muted).padding(.trailing, 8).help("Open in a window you can move and resize").accessibilityLabel("Open in a window")
            }
            Button("Clear") { pending = ""; model.clear() }.buttonStyle(.plain).foregroundColor(Look.muted).font(.system(size: 13))
                .opacity(canClear ? 1 : 0.3).disabled(!canClear)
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
        model.note = ""; draft = ""; model.showHelp = false; model.answer = nil
        if let a = HeedHelp.answer(t) { model.clear(); model.answer = a; return }
        if Self.helpWords.contains(t.lowercased()) { model.clear(); model.showHelp = true; return }
        let go = { pending = ""; if t == model.text { model.showingFile = false; model.check() } else { model.text = t } }
        if reduceMotion { go(); return }
        model.clear(); pending = t
        let token = model.clearToken
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) { if pending == t && model.clearToken == token { go() } }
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
                         ("viewfinder", "Something on your screen: use Area, Window or Screen."),
                         ("mic", "A call or voicemail: press the microphone."),
                         ("keyboard", "From any app: copy it, then press Control-Option-H.")], id: \.1) { icon, text in
                    HStack(alignment: .top, spacing: 8) {
                        Image(systemName: icon).font(.system(size: 12)).foregroundColor(Look.accent).frame(width: 18)
                        Text(text).font(.system(size: 12.5)).fixedSize(horizontal: false, vertical: true)
                    }.accessibilityElement(children: .combine)
                }
                Text("I give clues, never a verdict, and everything stays on this Mac.").font(.system(size: 11.5)).foregroundColor(Look.muted)
                Button("Back") { model.showHelp = false }.buttonStyle(HeedButton(compact: true))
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
                else if model.text.isEmpty { MoreBelow { VStack(alignment: .leading, spacing: 10) { if let a = model.answer { answerBubble(a) } else if model.showHelp { helpBubble } else { welcome } } } }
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

    private var canSend: Bool { !draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    /// The message box at the bottom, like a chat. Return sends.
    private var composer: some View {
        HStack(alignment: .bottom, spacing: 10) {
            roundIcon("paperclip", "Choose a file (Command-O)") { model.chooseFile() }.keyboardShortcut("o", modifiers: .command)
            TextField("Paste or type here…", text: $draft, axis: .vertical)
                .textFieldStyle(.plain).font(.system(size: 15)).lineLimit(1...6).padding(.vertical, 8)
                .focused($typing).onSubmit(send).onAppear { DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { typing = true } }
                .accessibilityLabel("Text to check").accessibilityHint("Type or paste a message, link, phone number or command, then press Return.")
            roundIcon(model.listening ? "stop.fill" : "mic.fill", "Listen live (Command-L)") { model.toggleListening() }.keyboardShortcut("l", modifiers: .command)
            Button(action: send) {
                Image(systemName: "arrow.up").font(.system(size: 14, weight: .bold))
                    .foregroundColor(.white).frame(width: 36, height: 36)
                    .background(Circle().fill(Color(red: 0.271, green: 0.455, blue: 0.961).opacity(canSend ? 1 : 0.55)))
            }.buttonStyle(.plain).disabled(!canSend).help("Check it").accessibilityLabel("Check it")
                .scaleEffect(canSend ? 1 : 0.9).animation(reduceMotion ? nil : .spring(response: 0.3, dampingFraction: 0.55), value: canSend)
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
            VStack(alignment: .leading, spacing: 4) {
                Text("Got something that feels off?").font(.system(size: 14, weight: .semibold))
                Text("Type or paste it below, or drop a file anywhere. I’ll point out what to notice.").font(.system(size: 12.5)).foregroundColor(Look.muted).fixedSize(horizontal: false, vertical: true)
                Text("Please don’t paste passwords, codes or card numbers — Heed never needs them.").font(.system(size: 11)).foregroundColor(Look.muted.opacity(0.85)).fixedSize(horizontal: false, vertical: true)
            }
        }
        dropCard
        Text("TRY ONE").font(.system(size: 11, weight: .semibold)).tracking(1.4).foregroundColor(Look.accent).padding(.top, 4)
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
            ForEach(Array(HeedExamples.all.enumerated()), id: \.offset) { n, ex in
                ExampleCard(icon: ["building.columns", "shippingbox", "person.wave.2"][n % 3], title: ex.title, detail: "Made-up message") { model.note = ""; model.showHelp = false; model.text = ex.text; model.check() }
            }
            ExampleCard(icon: "questionmark.circle", title: "What can Heed do?", detail: "Quick tour") { model.showHelp = true }
        }
    }

    private func results(_ out: Outcome) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            let big: CGFloat = model.easyOn ? 4 : 0
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(out.headline ?? "").font(.system(size: 14 + big, weight: .semibold)).foregroundColor(Look.accent).accessibilityAddTraits(.isHeader).fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 4)
                if out.summary != nil {
                    Button { model.copySummary() } label: {
                        Label(model.copied ? "Copied" : "Copy", systemImage: model.copied ? "checkmark" : "doc.on.doc")
                    }
                    .buttonStyle(HeedButton(compact: true))
                    .help("Copy a summary of what Heed noticed")
                    .accessibilityLabel("Copy a summary of what Heed noticed")
                }
            }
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
        VStack(alignment: .leading, spacing: 10) {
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
                    if #available(macOS 26.0, *) {
                        setupRow("mic", "Listen live", "Lets Heed hear a call or voicemail through the microphone and write it down. Nothing is saved.", ok: model.micOK, action: Access.microphoneAsked ? "Open Settings" : "Turn on") {
                            if Access.microphoneAsked { Access.openMicrophoneSettings() }
                            else { AVCaptureDevice.requestAccess(for: .audio) { _ in DispatchQueue.main.async { self.model.refreshAccess() } } }
                        }
                    } else {
                        setupRow("mic", "Listen live", "Needs macOS 26 or newer (uses Apple’s on-device speech engine). The rest of Heed works on this Mac.", ok: false, action: "macOS 26+") {}
                            .disabled(true)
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
                }
            }
            .frame(maxHeight: .infinity)
            Rectangle().fill(Look.line).frame(height: 1)
            HStack {
                Spacer()
                Button(settingsOnly ? "Done" : "Continue to Heed") {
                    UserDefaults.standard.set(true, forKey: "heed-setup-seen")
                    if settingsOnly { NotificationCenter.default.post(name: .heedCloseSettings, object: nil) }
                    else { model.showSetup = false; showIntro = !reduceMotion }
                }.buttonStyle(HeedButton(prominent: true, compact: true))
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
        MoreBelow {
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
        return MoreBelow {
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
                FootButton(icon: "exclamationmark.circle", title: "I clicked", help: "Already clicked or paid? What to do now") { model.showAfter.toggle(); model.showPrivacy = false; model.showSetup = false }
                FootButton(icon: "eye", title: "Privacy", help: "Who can see or hear this Mac?") { model.showPrivacy.toggle(); model.showAfter = false; model.showSetup = false }
                FootButton(icon: model.planCopied ? "checkmark" : "key", title: model.planCopied ? "Copied" : "Code word", help: "Copy tips for agreeing a code word with your family") { model.copyFamilyPlan() }
                FootButton(icon: "questionmark.circle", title: "Why", help: "Why Heed, and what it is for") { showWhy.toggle() }
                    .popover(isPresented: $showWhy, arrowEdge: .bottom) { WhyView() }
                FootButton(icon: "gearshape", title: "Settings", help: "Settings (Command-comma)") { NotificationCenter.default.post(name: .heedOpenSettings, object: nil) }
                    .disabled(model.showSetup)
                FootButton(icon: "info.circle", title: "About", help: "About Heed") { NotificationCenter.default.post(name: .heedAbout, object: nil) }
            }
        }
    }
}
