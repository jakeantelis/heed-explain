import SwiftUI
import AppKit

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
    var tight = false
    var active = false
    func makeBody(configuration: Configuration) -> some View { Face(configuration: configuration, prominent: prominent, compact: compact, tight: tight, active: active) }

    private struct Face: View {
        let configuration: Configuration; let prominent: Bool; let compact: Bool; let tight: Bool; let active: Bool
        @Environment(\.isEnabled) private var enabled
        @State private var over = false
        var body: some View {
            configuration.label
                .font(.system(size: tight ? 11.5 : (compact ? 12 : 13), weight: (prominent || active) ? .semibold : .medium))
                .lineLimit(1).minimumScaleFactor(0.8)
                .padding(.vertical, compact ? 6 : 10).padding(.horizontal, tight ? 8 : 10).frame(maxWidth: compact ? nil : .infinity)
                .foregroundColor(prominent ? Look.canvas : (active ? .white : Look.ink))
                .background(Capsule().fill(active ? Color(red: 0.85, green: 0.25, blue: 0.30).opacity(over && enabled ? 0.96 : 0.86) : (prominent ? Look.accentFill : Color.white.opacity(over && enabled ? 0.10 : 0.03))))
                .overlay(Capsule().stroke(active ? Color(red: 0.98, green: 0.45, blue: 0.48).opacity(0.85) : (prominent ? Color.clear : Look.line), lineWidth: 1))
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
    private var isPattern: Bool { block.title.lowercased().hasPrefix("looks like") }
    private var style: (String, Color) {
        let t = block.title.lowercased()
        let blue = Color(red: 0.42, green: 0.58, blue: 1), amber = Color(red: 0.95, green: 0.72, blue: 0.32), rose = Color(red: 0.94, green: 0.50, blue: 0.55), teal = Color(red: 0.35, green: 0.78, blue: 0.74)
        if isPattern { return ("lightbulb.fill", blue) }
        if t.hasPrefix("pause") { return ("hand.raised.fill", teal) }
        if t.hasPrefix("http://") || t.hasPrefix("https://") || t.hasPrefix("hxxp://") || t.hasPrefix("hxxps://") || t.contains("download address") || (t.contains(".") && !t.contains(" ") && !t.hasPrefix("1.") && !t.hasPrefix("2.")) { return ("link", blue) }
        if t.contains("signed by apple") || t.contains("nothing changed") || t.contains("apple checked") || t.contains("app store") { return ("checkmark.shield.fill", teal) }
        if t.contains("location stored") { return ("location.fill", rose) }
        if t.contains("editing or creation") { return ("wand.and.stars", amber) }
        if t.contains("stored picture") { return ("camera.fill", blue) }
        if t.contains("password form") || t.contains("embedded script") || t.contains("double-clicking") || t.contains("trusted certificate") || t.contains("remote management") || t.contains("looks like a document") { return ("exclamationmark.shield.fill", rose) }
        if t.contains("configuration profile") || t.contains("changes your network") || t.contains("changes mac settings") { return ("gearshape.2.fill", amber) }
        if t.contains("hidden") { return ("eye.slash.fill", rose) }
        if t.contains("rejects") || t.contains("changed after") || t.contains("not signed") || t.contains("no one in particular") || t.contains("certificate") || t.contains("reach outside") || t.contains("disguised") || t.contains("look like something else") { return ("exclamationmark.shield.fill", rose) }
        if t.contains("not notarized") || t.contains("programs or scripts") || t.contains("apps inside") || t.contains("locked with a password") { return ("doc.badge.gearshape.fill", amber) }
        if t.contains("what the details say") { return ("envelope.open.fill", blue) }
        if t.contains("alarm") || t.contains("scary") || t.contains("threat") { return ("bell.badge.fill", rose) }
        if t.contains("hurry") { return ("clock.fill", amber) }
        if t.contains("pay") || t.contains("money") || t.contains("gift") || t.contains("charge") || t.contains("refund") || t.contains("toll") { return ("creditcard.fill", amber) }
        if t.contains("secret") { return ("lock.fill", rose) }
        if t.contains("code") || t.contains("password") || t.contains("sign-in") { return ("key.fill", rose) }
        if t.contains("trouble") || t.contains("someone") || t.contains("authority") || t.contains("stranger") { return ("person.fill.questionmark", amber) }
        if t.contains("conversation") || t.contains("call") || t.contains("number") { return ("phone.fill", blue) }
        return ("magnifyingglass", blue)
    }
    private var patternParts: (main: String, source: String?, note: String?) {
        guard isPattern else { return (block.body, nil, nil) }
        var body = block.body
        var note: String?
        if let r = body.range(of: " This is a best guess, not a verdict.") {
            note = "Best guess, not a verdict."
            body.removeSubrange(r)
        }
        if let r = body.range(of: " Go to the source: ") {
            let main = String(body[..<r.lowerBound]).trimmingCharacters(in: .whitespaces)
            let src = String(body[r.upperBound...]).trimmingCharacters(in: .whitespaces)
            return (main, src, note)
        }
        return (body, nil, note)
    }
    var body: some View {
        let pp = patternParts
        HStack(alignment: .top, spacing: 11) {
            Image(systemName: style.0).font(.system(size: 13)).foregroundColor(style.1).frame(width: 28, height: 28).background(Circle().fill(style.1.opacity(isPattern ? 0.22 : 0.15))).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 5) {
                Text(block.title).font(.system(size: 13.5 + big, weight: .semibold))
                if let ph = block.phrases, !ph.isEmpty {
                    (Text("Your words: ").foregroundColor(Look.muted) + Text(ph.map { "“" + $0 + "”" }.joined(separator: ", ")).foregroundColor(style.1))
                        .font(.system(size: 12 + big, weight: .medium))
                        .fixedSize(horizontal: false, vertical: true)
                }
                Text(pp.main).font(.system(size: 12.5 + big)).foregroundColor(Look.ink.opacity(0.86)).fixedSize(horizontal: false, vertical: true)
                if let src = pp.source {
                    (Text("Go to the source: ").fontWeight(.semibold).foregroundColor(Look.ink) + Text(src).foregroundColor(Look.ink.opacity(0.9)))
                        .font(.system(size: 12 + big))
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, 9).padding(.vertical, 5)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Color(red: 0.271, green: 0.455, blue: 0.961).opacity(0.12)))
                }
                if let n = pp.note {
                    Text(n).font(.system(size: 11 + big)).foregroundColor(Look.muted)
                }
                if isPattern, let url = URL(string: "https://stillsentry.com/training/swipe/") {
                    Link(destination: url) {
                        HStack(spacing: 5) {
                            Image(systemName: "graduationcap.fill").font(.system(size: 10.5))
                            Text("Practice spotting tricks like this")
                            Image(systemName: "arrow.up.right").font(.system(size: 9.5, weight: .semibold))
                        }
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundColor(Look.accent)
                        .padding(.horizontal, 10).padding(.vertical, 4)
                        .background(Capsule().fill(Color(red: 0.271, green: 0.455, blue: 0.961).opacity(0.13)))
                        .overlay(Capsule().stroke(Color(red: 0.271, green: 0.455, blue: 0.961).opacity(0.30), lineWidth: 1))
                    }
                    .padding(.top, 2)
                    .accessibilityLabel("Practice spotting tricks like this in free training at stillsentry.com")
                }
                if block.title.lowercased().contains("take over the conversation") || block.title.lowercased().hasPrefix("the number ") || block.title.lowercased().contains("about the number") {
                    HStack(spacing: 6) {
                        Image(systemName: "phone.down.fill").font(.system(size: 10.5, weight: .semibold)).foregroundColor(Color(red: 0.95, green: 0.72, blue: 0.32)).accessibilityHidden(true)
                        Text("Use a number on your card or in your contacts — not the one in this message.")
                            .font(.system(size: 11.5 + big, weight: .medium)).foregroundColor(Look.ink.opacity(0.92)).fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(.horizontal, 9).padding(.vertical, 6)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Color(red: 0.95, green: 0.72, blue: 0.32).opacity(0.12)))
                    .padding(.top, 1)
                }
                if let learn = block.learn, let url = URL(string: "https://stillsentry.com/learn/#" + learn) {
                    Link(destination: url) {
                        HStack(spacing: 4) {
                            Text("Learn more")
                            Image(systemName: "arrow.up.right").font(.system(size: 9.5, weight: .semibold))
                        }
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundColor(Look.ink.opacity(0.9))
                        .padding(.horizontal, 9).padding(.vertical, 3.5)
                        .background(Capsule().fill(Color.white.opacity(0.06)))
                        .overlay(Capsule().stroke(Look.line, lineWidth: 1))
                    }
                    .padding(.top, 2)
                    .accessibilityLabel("Learn more about " + block.title)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(isPattern ? Look.surface : Look.notice))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(isPattern ? style.1.opacity(0.42) : Look.line, lineWidth: 1))
        .opacity(shown ? 1 : 0).offset(y: shown ? 0 : 10)
        .onAppear { if reduceMotion { shown = true } else { withAnimation(.spring(response: 0.4, dampingFraction: 0.82).delay(Double(min(index, 6)) * 0.08)) { shown = true } } }
        .accessibilityElement(children: .combine)
    }
}

struct ExampleCard: View {
    let icon: String; let title: String; let detail: String; var tint: Color = Color(red: 0.42, green: 0.58, blue: 1); let run: () -> Void
    @State private var over = false
    var body: some View {
        Button(action: run) {
            VStack(alignment: .leading, spacing: 5) {
                Image(systemName: icon)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(tint)
                    .frame(width: 24, height: 24)
                    .background(Circle().fill(tint.opacity(0.16)))
                    .accessibilityHidden(true)
                Text(title).font(.system(size: 12.5, weight: .semibold)).multilineTextAlignment(.leading).lineLimit(2)
                Text(detail).font(.system(size: 10.5)).foregroundColor(Look.muted)
            }
            .padding(10.5).frame(maxWidth: .infinity, minHeight: 72, alignment: .topLeading).contentShape(Rectangle())
            .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Color.white.opacity(over ? 0.08 : 0.03)))
            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(over ? Color(red: 0.271, green: 0.455, blue: 0.961).opacity(0.45) : Look.line, lineWidth: 1))
        }
        .buttonStyle(.plain).onHover { over = $0 }.animation(.easeOut(duration: 0.15), value: over)
    }
}

struct FootButton: View {
    let icon: String; let title: String; let help: String; var active = false; let run: () -> Void
    @Environment(\.isEnabled) private var enabled
    @State private var over = false
    var body: some View {
        Button(action: run) {
            VStack(spacing: 2) {
                Image(systemName: icon).font(.system(size: 13)).frame(height: 15).accessibilityHidden(true)
                Text(title).font(.system(size: 10.5, weight: active ? .semibold : .medium)).lineLimit(1).minimumScaleFactor(0.8)
            }
            .foregroundColor((active || (over && enabled)) ? Look.ink : Look.muted).frame(maxWidth: .infinity).padding(.vertical, 3).contentShape(Rectangle())
            .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(active ? Color(red: 0.271, green: 0.455, blue: 0.961).opacity(0.24) : Color.white.opacity(over && enabled ? 0.07 : 0)))
            .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(active ? Color(red: 0.271, green: 0.455, blue: 0.961).opacity(0.55) : Color.clear, lineWidth: 1))
            .opacity(enabled ? 1 : 0.34)
        }
        .buttonStyle(.plain).onHover { over = $0 }.help(help).accessibilityLabel(help).accessibilityAddTraits(active ? .isSelected : [])
    }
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
    /// The full-color tile. `fullBleed: false` keeps Apple's 10% macOS Dock icon margin (.icns);
    /// `fullBleed: true` fills the frame edge-to-edge so in-app logos size and align cleanly.
    static func tile(pixels: Int, fullBleed: Bool = false) -> NSImage {
        let n = CGFloat(pixels)
        let image = NSImage(size: NSSize(width: n, height: n), flipped: false) { rect in
            let inset = fullBleed ? max(1, n * 0.014) : n * 0.098
            let t = rect.insetBy(dx: inset, dy: inset)
            let shape = NSBezierPath(roundedRect: t, xRadius: t.width * 0.225, yRadius: t.width * 0.225)
            NSColor(red: fullBleed ? 0.108 : 0.082, green: fullBleed ? 0.125 : 0.094, blue: fullBleed ? 0.160 : 0.114, alpha: 1).setFill(); shape.fill()
            NSColor(white: 1, alpha: fullBleed ? 0.20 : 0.14).setStroke(); shape.lineWidth = max(1, n * (fullBleed ? 0.016 : 0.012)); shape.stroke()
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

/// Live 7-bar audio level meter shown while Listen live is active (e.g., phone on speaker next to Mac).
struct AudioLevelBars: View {
    let level: Float
    let reduceMotion: Bool
    private let weights: [CGFloat] = [0.42, 0.72, 0.94, 1.0, 0.88, 0.66, 0.38]
    var body: some View {
        let clamped = CGFloat(min(max(level, 0), 1))
        HStack(alignment: .center, spacing: 2.5) {
            ForEach(0..<weights.count, id: \.self) { i in
                let h = 4 + (clamped * weights[i] * 14)
                Capsule()
                    .fill(clamped > 0.06 ? Color(red: 0.96, green: 0.36, blue: 0.44) : Look.muted.opacity(0.45))
                    .frame(width: 3, height: h)
            }
        }
        .frame(height: 18)
        .animation(reduceMotion ? nil : .easeOut(duration: 0.08), value: level)
        .accessibilityLabel(clamped > 0.06 ? "Hearing sound" : "Listening quietly")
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

private struct ContentEndKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = nextValue() }
}

/// A clean macOS scroll container with a subtle bottom edge fade when more content sits below — never steals height with a floating button bar.
struct MoreBelow<Content: View>: View {
    @ViewBuilder var content: Content
    @State private var end: CGFloat = 0

    var body: some View {
        GeometryReader { box in
            let hasMore = end > box.size.height + 10
            ZStack(alignment: .bottom) {
                ScrollView(.vertical, showsIndicators: true) {
                    VStack(spacing: 0) {
                        content
                        Color.clear.frame(height: 1)
                            .background(GeometryReader { g in Color.clear.preference(key: ContentEndKey.self, value: g.frame(in: .named("more")).maxY) })
                    }
                    .padding(.bottom, hasMore ? 14 : 2)
                }
                .coordinateSpace(name: "more")
                .onPreferenceChange(ContentEndKey.self) { end = $0 }
                if hasMore {
                    LinearGradient(colors: [Look.canvas.opacity(0), Look.canvas.opacity(0.92)], startPoint: .top, endPoint: .bottom)
                        .frame(height: 18)
                        .allowsHitTesting(false)
                }
            }
        }
    }
}
