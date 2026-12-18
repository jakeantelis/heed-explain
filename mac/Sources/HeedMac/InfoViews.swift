import SwiftUI

/// The About window: logo, name, what it is and who made it.
struct AboutView: View {
    @State private var showNotices = false
    private var version: String { Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "" }
    /// How old the built-in lists are, read once from the lists themselves. They only change when Heed itself is updated.
    private static let dataNoteText: String = {
        let key = "Public Suffix List data, version "
        guard let url = Bundle.main.url(forResource: "engine", withExtension: "js"), let js = try? String(contentsOf: url, encoding: .utf8),
              let r = js.range(of: key) else { return "" }
        let date = String(js[r.upperBound...].prefix(10))
        return date.count == 10 ? "Built-in lists dated " + date + ". They update when Heed does." : ""
    }()
    private var dataNote: String { Self.dataNoteText }
    private static func bundledNoticesText() -> String {
        var parts: [String] = []
        if let u = Bundle.main.url(forResource: "LICENSE", withExtension: "txt"),
           let s = try? String(contentsOf: u, encoding: .utf8) {
            parts.append("HEED LICENSE\n\n" + s.trimmingCharacters(in: .whitespacesAndNewlines))
        }
        if let u = Bundle.main.url(forResource: "THIRD_PARTY_NOTICES", withExtension: "md"),
           let s = try? String(contentsOf: u, encoding: .utf8) {
            parts.append(s.trimmingCharacters(in: .whitespacesAndNewlines))
        }
        return parts.isEmpty
            ? "Heed is free and open-source software (MIT License, © 2026 Antelis Labs LLC). Full third-party notices ship in THIRD_PARTY_NOTICES.md."
            : parts.joined(separator: "\n\n---\n\n")
    }
    var body: some View {
        VStack(spacing: 8) {
            Image(nsImage: HeedMark.tile(pixels: 256, fullBleed: true)).resizable().interpolation(.high).frame(width: 72, height: 72).accessibilityLabel("Heed logo")
                .padding(.bottom, 4)
            Text("Heed").font(.system(size: 26, weight: .semibold))
            Text("Pause. Look closer — by StillSentry").font(.system(size: 13)).foregroundColor(Look.muted)
            Text("Version " + version).font(.system(size: 11)).foregroundColor(Look.muted.opacity(0.85))
            if !dataNote.isEmpty { Text(dataNote).font(.system(size: 10.5)).foregroundColor(Look.muted.opacity(0.7)) }
            Text("Heed points out what to notice in messages, links, pictures, files and calls. It gives clues, not a verdict, and what you check stays on this Mac unless you switch on an online lookup.")
                .font(.system(size: 12.5)).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true).padding(.top, 6)
            Text("Local Mac guard & free scam-spotting training.")
                .font(.system(size: 11.5)).foregroundColor(Look.muted).multilineTextAlignment(.center).padding(.top, 4)
            HStack(spacing: 8) {
                Link(destination: URL(string: "https://stillsentry.com")!) {
                    Label("stillsentry.com", systemImage: "arrow.up.right")
                        .font(.system(size: 12, weight: .medium)).foregroundColor(Look.ink)
                        .padding(.horizontal, 14).padding(.vertical, 7)
                        .background(Capsule().fill(Look.fill))
                        .overlay(Capsule().stroke(Look.line, lineWidth: 1))
                }.accessibilityLabel("Open stillsentry.com")
                Link(destination: URL(string: "https://stillsentry.com/training/")!) {
                    Label("Free training", systemImage: "graduationcap.fill")
                        .font(.system(size: 12, weight: .medium)).foregroundColor(Look.accent)
                        .padding(.horizontal, 14).padding(.vertical, 7)
                        .background(Capsule().fill(Color(red: 0.271, green: 0.455, blue: 0.961).opacity(0.14)))
                        .overlay(Capsule().stroke(Color(red: 0.271, green: 0.455, blue: 0.961).opacity(0.35), lineWidth: 1))
                }.accessibilityLabel("Open free scam-spotting training at stillsentry.com")
            }
            .padding(.top, 2)
            Rectangle().fill(Look.line).frame(height: 1).padding(.top, 8)
            Text("Informational clues only — not security, legal, or financial advice. Provided as-is without warranty.")
                .font(.system(size: 10.5)).foregroundColor(Look.muted.opacity(0.85))
                .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                .padding(.top, 4)
            HStack(spacing: 8) {
                Button("Open-Source Notices") { showNotices = true }
                    .buttonStyle(.plain)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(Look.accent)
                Text("·").foregroundColor(Look.muted.opacity(0.5))
                Link("Free Web Tools", destination: URL(string: "https://stillsentry.com/tools/")!)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(Look.accent)
                Text("·").foregroundColor(Look.muted.opacity(0.5))
                Link("Privacy", destination: URL(string: "https://stillsentry.com/privacy/")!)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(Look.accent)
            }
            .padding(.top, 2)
            Text("© 2026 Antelis Labs LLC · MIT License").font(.system(size: 10.5)).foregroundColor(Look.muted.opacity(0.75)).padding(.top, 2)
        }
        .padding(.horizontal, 28).padding(.top, 34).padding(.bottom, 22)
        .frame(width: 376)
        .frame(maxHeight: .infinity)
        .background(Look.canvas).foregroundColor(Look.ink).preferredColorScheme(.dark)
        .sheet(isPresented: $showNotices) {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("Open-Source Notices").font(.system(size: 15, weight: .semibold)).foregroundColor(Look.ink)
                    Spacer()
                    Button("Done") { showNotices = false }
                        .buttonStyle(HeedButton(compact: true, tight: true))
                        .keyboardShortcut(.escape, modifiers: [])
                }
                ScrollView {
                    Text(Self.bundledNoticesText())
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundColor(Look.ink.opacity(0.86))
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(10)
                }
                .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Look.notice))
                .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(Look.line, lineWidth: 1))
            }
            .padding(16)
            .frame(width: 520, height: 420)
            .background(Look.canvas).foregroundColor(Look.ink).preferredColorScheme(.dark)
        }
    }
}

/// Why Heed exists and what it is for, in plain words.
struct WhyView: View {
    private func para(_ t: String) -> some View { Text(t).font(.system(size: 12.5)).fixedSize(horizontal: false, vertical: true) }
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Why Heed?").font(.system(size: 16, weight: .semibold))
            para("Scams work by rushing you: a scary alarm, someone you know in trouble, money that has to move today. In that moment it is easy to act first and think later.")
            para("Heed is a second look. Give it the message, link or file, and it points out what to notice, in plain words, so you can slow down and check.")
            Text("What it’s for").font(.system(size: 13, weight: .semibold))
            para("• Before you click, pay, reply or share a code\n• Learning how the common tricks work\n• Helping someone you care about practice")
            Text("What it isn’t").font(.system(size: 13, weight: .semibold))
            para("A judge. It never says something is real or fake, and what you check stays on this Mac unless you switch on an online lookup.")
            Text("People who care about you won’t mind that you checked.").font(.system(size: 12.5, weight: .semibold)).foregroundColor(Look.accent).fixedSize(horizontal: false, vertical: true)
        }
        .padding(18).frame(width: 320, alignment: .leading)
        .foregroundColor(Look.ink).background(Look.canvas).preferredColorScheme(.dark)
    }
}

/// The reminder, as a calm footer button: slow down, this is not a verdict, check at the source.
struct PauseButton: View {
    @State private var open = false
    @State private var over = false
    var body: some View {
        Button { open.toggle() } label: {
            Label("Slow down. Go to the source.", systemImage: "pause.circle.fill")
                .font(.system(size: 11, weight: .medium)).lineLimit(1).minimumScaleFactor(0.85)
                .foregroundColor(over ? Look.ink : Look.muted)
                .padding(.horizontal, 8).padding(.vertical, 3)
                .background(Capsule().fill(Color.white.opacity(over ? 0.08 : 0)))
        }
        .buttonStyle(.plain).onHover { over = $0 }.help("Not a verdict. How to check before you act")
        .popover(isPresented: $open, arrowEdge: .top) { PauseView() }
    }
}

/// Always in sight: the free StillSentry training.
struct TrainingPill: View {
    @State private var over = false
    var body: some View {
        Link(destination: URL(string: "https://stillsentry.com/training/")!) {
            Label("Free training", systemImage: "graduationcap.fill")
                .font(.system(size: 11, weight: .medium)).lineLimit(1)
                .foregroundColor(over ? Look.ink : Look.accent)
                .padding(.horizontal, 8).padding(.vertical, 3)
                .background(Capsule().fill(Color(red: 0.271, green: 0.455, blue: 0.961).opacity(over ? 0.18 : 0.08)))
        }
        .onHover { over = $0 }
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
