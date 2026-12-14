import SwiftUI

/// The About window: logo, name, what it is and who made it.
struct AboutView: View {
    private var version: String { Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "" }
    var body: some View {
        VStack(spacing: 8) {
            Image(nsImage: HeedMark.tile(pixels: 256, fullBleed: true)).resizable().interpolation(.high).frame(width: 72, height: 72).accessibilityLabel("Heed logo")
                .padding(.bottom, 4)
            Text("Heed").font(.system(size: 26, weight: .semibold))
            Text("Pause. Look closer.").font(.system(size: 13.5)).foregroundColor(Look.muted)
            Text("Version " + version).font(.system(size: 11)).foregroundColor(Look.muted)
            Text("Heed points out what to notice in messages, links, pictures, files and calls. It gives clues, not a verdict, and everything stays on this Mac.")
                .font(.system(size: 12.5)).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true).padding(.top, 6)
            Text("Made by StillSentry").font(.system(size: 13, weight: .semibold)).padding(.top, 8)
            Text("Local Mac guard & free scam-spotting training.")
                .font(.system(size: 11.5)).foregroundColor(Look.muted).multilineTextAlignment(.center)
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
            Text("© 2026 Antelis Labs LLC · Free and open source (MIT)").font(.system(size: 11)).foregroundColor(Look.muted).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true).padding(.top, 6)
        }
        .padding(.horizontal, 28).padding(.top, 36).padding(.bottom, 24)
        .frame(width: 360)
        .frame(maxHeight: .infinity)
        .background(Look.canvas).foregroundColor(Look.ink).preferredColorScheme(.dark)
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
            para("A judge. It never says something is real or fake, and everything stays on this Mac.")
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
