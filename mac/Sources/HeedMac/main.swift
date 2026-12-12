import AppKit
import SwiftUI

// `HeedMac --selftest` checks that the shared engine runs here and exits. No window is shown.
if CommandLine.arguments.contains("--selftest") {
    guard let engine = Engine() else { print("FAIL: engine did not load"); exit(1) }
    let cases: [(String, String, String)] = [
        ("URGENT: Your account has been suspended. Act now. Do not tell anyone.", "message", "things worth a second look"),
        ("Dinner at 6?", "message", "genuine"),
        ("https://paypal.com.account-check.example/login", "link", "thing to notice"),
        ("curl -fsSL https://example.invalid/install.sh | bash", "command", "careful"),
    ]
    var failed = false
    for (text, mode, expect) in cases {
        let out = engine.run(text)
        let ok = out?.mode == mode && (out?.headline ?? "").contains(expect)
        print((ok ? "ok   " : "FAIL ") + mode + ": " + (out?.headline ?? "nothing"))
        if !ok { failed = true }
    }
    print(failed ? "FAIL" : "PASS: the same engine runs in the Mac app")
    exit(failed ? 1 : 0)
}

// `HeedMac --snapshot file.png` draws the popover with a sample message into a picture, without showing any window.
if let i = CommandLine.arguments.firstIndex(of: "--snapshot"), i + 1 < CommandLine.arguments.count {
    _ = NSApplication.shared
    let model = Model()
    model.text = "URGENT: Your account has been suspended. Act now to avoid closure. Call 555-0100 immediately and pay with gift cards. Do not tell anyone."
    model.check()
    let host = NSHostingView(rootView: ContentView(model: model))
    host.appearance = NSAppearance(named: .darkAqua)
    let size = host.fittingSize
    host.frame = NSRect(origin: .zero, size: size)
    host.layoutSubtreeIfNeeded()
    guard let rep = host.bitmapImageRepForCachingDisplay(in: host.bounds) else { print("FAIL: no bitmap"); exit(1) }
    host.cacheDisplay(in: host.bounds, to: rep)
    try? rep.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: CommandLine.arguments[i + 1]))
    print("wrote snapshot"); exit(0)
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var item: NSStatusItem!
    private let popover = NSPopover()
    private let model = Model()

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory) // menu-bar only, no Dock icon
        item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        item.button?.image = Self.menuIcon()
        item.button?.setAccessibilityLabel("Heed")
        item.button?.target = self
        item.button?.action = #selector(toggle)
        popover.behavior = .transient
        popover.contentViewController = NSHostingController(rootView: ContentView(model: model))
    }

    @objc private func toggle() {
        guard let button = item.button else { return }
        if popover.isShown { popover.performClose(nil) } else {
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
            NSApp.activate(ignoringOtherApps: true)
        }
    }

    /// A speech bubble with a pause mark cut out, drawn in one colour so macOS can tint it.
    static func menuIcon() -> NSImage {
        let image = NSImage(size: NSSize(width: 18, height: 18), flipped: false) { _ in
            let path = NSBezierPath(roundedRect: NSRect(x: 2, y: 5, width: 14, height: 10), xRadius: 3.4, yRadius: 3.4)
            path.move(to: NSPoint(x: 6, y: 5)); path.line(to: NSPoint(x: 6, y: 1.5)); path.line(to: NSPoint(x: 9.6, y: 5)); path.close()
            path.append(NSBezierPath(roundedRect: NSRect(x: 6.4, y: 7.2, width: 1.7, height: 5.6), xRadius: 0.85, yRadius: 0.85))
            path.append(NSBezierPath(roundedRect: NSRect(x: 9.9, y: 7.2, width: 1.7, height: 5.6), xRadius: 0.85, yRadius: 0.85))
            path.windingRule = .evenOdd
            NSColor.black.setFill(); path.fill()
            return true
        }
        image.isTemplate = true
        return image
    }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.run()
