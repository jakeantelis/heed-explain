import AppKit
import SwiftUI
import Combine

// `HeedMac --selftest` checks that the shared engine runs here and exits. No window is shown.
if CommandLine.arguments.contains("--selftest") {
    guard let engine = Engine() else { print("FAIL: engine did not load"); exit(1) }
    let cases: [(String, String, String)] = [
        ("URGENT: Your account has been suspended. Act now. Do not tell anyone.", "message", "things worth a second look"),
        ("Dinner at 6?", "message", "genuine"),
        ("https://paypal.com.account-check.example/login", "link", "thing to notice"),
        ("curl -fsSL https://example.invalid/install.sh | bash", "command", "careful"),
        ("+1 876 555 0100", "number", "second look"),
        ("Return-Path: <b@mailer.example.net>\nReceived: from a by b; Thu\nAuthentication-Results: mx; spf=fail; dkim=none; dmarc=fail\nFrom: \"paypal.com support\" <help@paypa1-secure.example>\nReply-To: <c@other.example>\nSubject: Action needed\nMessage-ID: <abc@mailer.example.net>\n\nHello", "headers", "second look"),
    ]
    var failed = false
    for (text, mode, expect) in cases {
        let out = engine.run(text)
        let ok = out?.mode == mode && (out?.headline ?? "").contains(expect)
        print((ok ? "ok   " : "FAIL ") + mode + ": " + (out?.headline ?? "nothing"))
        if !ok { failed = true }
    }
    // Pictures are read with Apple's Vision framework: draw a message and a QR code, then read them back.
    func drawn(_ draw: (NSRect) -> Void, size: NSSize) -> NSImage {
        let image = NSImage(size: size); image.lockFocus(); NSColor.white.setFill(); NSRect(origin: .zero, size: size).fill(); draw(NSRect(origin: .zero, size: size)); image.unlockFocus(); return image
    }
    let words = "USPS: Your package is on hold. Pay the redelivery fee within 24 hours or it will be returned."
    let screenshot = drawn({ r in
        (words as NSString).draw(in: r.insetBy(dx: 20, dy: 20), withAttributes: [.font: NSFont.systemFont(ofSize: 22), .foregroundColor: NSColor.black])
    }, size: NSSize(width: 640, height: 200))
    let ocr = PictureReader.read(screenshot)
    let ocrOk = (ocr?.words.lowercased().contains("package is on hold") ?? false)
    print((ocrOk ? "ok   " : "FAIL ") + "picture words: " + (ocr?.words.replacingOccurrences(of: "\n", with: " ").prefix(60).description ?? "nothing"))
    if !ocrOk { failed = true }
    if let filter = CIFilter(name: "CIQRCodeGenerator") {
        filter.setValue("https://paypal.com.account-check.example/login".data(using: .utf8), forKey: "inputMessage")
        if let ci = filter.outputImage?.transformed(by: CGAffineTransform(scaleX: 8, y: 8)) {
            let rep = NSCIImageRep(ciImage: ci); let qrImage = NSImage(size: rep.size); qrImage.addRepresentation(rep)
            let padded = drawn({ r in qrImage.draw(in: NSRect(x: 40, y: 40, width: r.width - 80, height: r.height - 80)) }, size: NSSize(width: rep.size.width + 80, height: rep.size.height + 80))
            let qr = PictureReader.read(padded)?.qr
            let qrOk = qr == "https://paypal.com.account-check.example/login"
            print((qrOk ? "ok   " : "FAIL ") + "picture QR code: " + (qr ?? "nothing"))
            if !qrOk { failed = true }
        }
    }
    // Files: Apple's own signing tools, described in plain words. Nothing is opened or run.
    let tmp = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("heed-selftest-\(getpid())")
    try? FileManager.default.createDirectory(at: tmp.appendingPathComponent("Plain.app/Contents/MacOS"), withIntermediateDirectories: true)
    try? "<?xml version=\"1.0\"?><plist version=\"1.0\"><dict><key>CFBundleExecutable</key><string>x</string><key>CFBundleIdentifier</key><string>test.plain</string></dict></plist>".write(to: tmp.appendingPathComponent("Plain.app/Contents/Info.plist"), atomically: true, encoding: .utf8)
    try? "#!/bin/sh\n".write(to: tmp.appendingPathComponent("Plain.app/Contents/MacOS/x"), atomically: true, encoding: .utf8)
    try? "hello".write(to: tmp.appendingPathComponent("notes.txt"), atomically: true, encoding: .utf8)
    try? "hello".write(to: tmp.appendingPathComponent("From.txt"), atomically: true, encoding: .utf8)
    if let plist = try? PropertyListSerialization.data(fromPropertyList: ["https://paypal.com.account-check.example/download/app.dmg"], format: .binary, options: 0) {
        _ = plist.withUnsafeBytes { setxattr(tmp.appendingPathComponent("From.txt").path, "com.apple.metadata:kMDItemWhereFroms", $0.baseAddress, plist.count, 0, 0) }
    }
    let fileCases: [(String, URL, String)] = [
        ("macOS app signed by Apple", URL(fileURLWithPath: "/System/Applications/Calculator.app"), "Signed by Apple"),
        ("unsigned app", tmp.appendingPathComponent("Plain.app"), "Not signed"),
        ("kind Heed does not read", tmp.appendingPathComponent("notes.txt"), "does not read"),
        ("download address that looks like a trick", tmp.appendingPathComponent("From.txt"), "About the download address"),
    ]
    for (label, url, expect) in fileCases {
        let out = FileInspector.inspect(url) { address in engine.run(address) }
        let all = (out.blocks ?? []).map { $0.title + " " + $0.body }.joined(separator: " ") + (out.headline ?? "")
        let ok = all.contains(expect) && !all.lowercased().contains("is a scam") && !all.lowercased().contains("is safe")
        print((ok ? "ok   " : "FAIL ") + "file, " + label + ": " + (out.headline ?? "nothing"))
        if !ok { failed = true }
    }
    // Live listening: speak a scam message to a file, then feed it through the same path the microphone uses.
    let spoken = tmp.appendingPathComponent("spoken.aiff")
    let say = Process(); say.executableURL = URL(fileURLWithPath: "/usr/bin/say")
    say.arguments = ["-o", spoken.path, "Hello, this is your bank. Your account has been suspended. Please buy gift cards right now and do not tell anyone about this call."]
    try? say.run(); say.waitUntilExit()
    if #available(macOS 26.0, *) {
        do {
            let heard = try await LiveListener().transcribe(file: spoken)
            let out = engine.run(heard)
            let ok = heard.lowercased().contains("gift cards") && (out?.headline ?? "").contains("things worth a second look")
            print((ok ? "ok   " : "FAIL ") + "live listening path: \"" + heard.prefix(70) + "\" -> " + (out?.headline ?? "nothing"))
            if !ok { failed = true }
        } catch { print("FAIL live listening: \(error)"); failed = true }
    } else { print("skip live listening: needs macOS 26") }
    try? FileManager.default.removeItem(at: tmp)
    print(failed ? "FAIL" : "PASS: the same engine runs in the Mac app, and pictures and downloads are read on this Mac")
    exit(failed ? 1 : 0)
}

// `HeedMac --inspect <file>` prints what Heed would say about a download, picture or app. Nothing is opened or run.
if let i = CommandLine.arguments.firstIndex(of: "--inspect"), i + 1 < CommandLine.arguments.count {
    let url = URL(fileURLWithPath: CommandLine.arguments[i + 1])
    let engine = Engine()
    let out = FileInspector.inspect(url) { address in engine?.run(address) }
    print(out.headline ?? "")
    for b in out.blocks ?? [] { print("- " + b.title + ": " + b.body) }
    exit(0)
}

// `HeedMac --icon file.png` draws the menu-bar icon large, black on white, to check how it reads.
if let i = CommandLine.arguments.firstIndex(of: "--icon"), i + 1 < CommandLine.arguments.count {
    _ = NSApplication.shared
    let icon = AppDelegate.menuIcon()
    let scale: CGFloat = 12
    let big = NSImage(size: NSSize(width: 18 * scale, height: 18 * scale))
    big.lockFocus(); NSColor.white.setFill(); NSRect(x: 0, y: 0, width: 18 * scale, height: 18 * scale).fill()
    icon.draw(in: NSRect(x: 0, y: 0, width: 18 * scale, height: 18 * scale)); big.unlockFocus()
    if let tiff = big.tiffRepresentation, let rep = NSBitmapImageRep(data: tiff) { try? rep.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: CommandLine.arguments[i + 1])) }
    print("wrote icon"); exit(0)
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

final class FloatingPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override func cancelOperation(_ sender: Any?) { close() } // Esc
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
        NotificationCenter.default.addObserver(forName: .heedPickerDone, object: nil, queue: .main) { [weak self] _ in self?.panel?.makeKeyAndOrderFront(nil) }
        NSApp.servicesProvider = self // right-click or Services menu: "Check with Heed"
        NSUpdateDynamicServices()
        // Opening Heed from Applications or Spotlight shows its window, so it never looks like nothing happened.
        // (The menu-bar icon can hide behind the overflow arrow on a crowded menu bar.) `--background` keeps it quiet.
        if !CommandLine.arguments.contains("--background") { DispatchQueue.main.async { self.showPopoverAtMouse() } }
    }

    /// Opening Heed again while it is already running brings its window back.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        showPopoverAtMouse(); return true
    }

    private func showPopover() {
        guard let button = item.button else { return }
        if !popover.isShown { popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY) }
        NSApp.activate(ignoringOtherApps: true)
    }

    private var panel: FloatingPanel?
    private var panelWatch: Any?

    /// Opens the result in a small floating panel next to the mouse pointer, always fully on screen.
    /// Esc or a click anywhere else closes it. (A popover gets squeezed near the screen edge, so this places the panel itself.)
    private func showPopoverAtMouse() {
        if popover.isShown { popover.performClose(nil) }
        panel?.close()
        let host = NSHostingView(rootView: ContentView(model: model))
        host.appearance = NSAppearance(named: .darkAqua)
        host.wantsLayer = true; host.layer?.cornerRadius = 14; host.layer?.masksToBounds = true
        let w = FloatingPanel(contentRect: NSRect(origin: .zero, size: host.fittingSize), styleMask: [.borderless], backing: .buffered, defer: false)
        w.contentView = host
        w.backgroundColor = .clear; w.isOpaque = false; w.hasShadow = true; w.level = .floating
        w.isReleasedWhenClosed = false
        panel = w
        fitPanel(near: NSEvent.mouseLocation)
        NSApp.activate(ignoringOtherApps: true)
        w.makeKeyAndOrderFront(nil)
        // Grow or shrink with the content (for example when a file check finishes), and close on a click elsewhere.
        panelWatch = model.objectWillChange.sink { [weak self] _ in DispatchQueue.main.async { self?.fitPanel(near: nil) } }
        NotificationCenter.default.addObserver(forName: NSWindow.didResignKeyNotification, object: w, queue: .main) { [weak self] _ in
            guard let self = self, !self.model.pickerOpen else { return }
            self.panel?.close()
        }
    }

    private func fitPanel(near point: NSPoint?) {
        guard let w = panel, let host = w.contentView else { return }
        host.layoutSubtreeIfNeeded()
        let size = host.fittingSize
        let at = point ?? NSPoint(x: w.frame.minX + w.frame.width / 2, y: w.frame.maxY + 10)
        let screen = (NSScreen.screens.first { $0.frame.contains(at) } ?? NSScreen.main)?.visibleFrame ?? .zero
        var x = at.x - size.width / 2
        var y = at.y - size.height - 14 // below the pointer
        if y < screen.minY + 8 { y = at.y + 14 } // not enough room below: above the pointer
        x = min(max(x, screen.minX + 8), screen.maxX - size.width - 8)
        y = min(max(y, screen.minY + 8), screen.maxY - size.height - 8)
        w.setFrame(NSRect(x: x, y: y, width: size.width, height: size.height), display: true)
    }

    @objc private func toggle() {
        guard let button = item.button else { return }
        if popover.isShown { popover.performClose(nil) } else { showPopover() }
        _ = button
    }

    /// Services menu entry for selected text. Reads only what you selected, only when you choose it.
    @objc func checkTextWithHeed(_ pboard: NSPasteboard, userData: String, error: AutoreleasingUnsafeMutablePointer<NSString>) {
        guard let s = pboard.string(forType: .string), !s.isEmpty else { return }
        model.note = ""; model.showingFile = false; model.text = s; model.check(); showPopoverAtMouse()
    }

    /// Services menu entry for a file chosen in Finder.
    @objc func checkFileWithHeed(_ pboard: NSPasteboard, userData: String, error: AutoreleasingUnsafeMutablePointer<NSString>) {
        guard let url = (pboard.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL])?.first else { return }
        showPopoverAtMouse(); model.checkAnything(url: url)
    }

    /// A speech bubble with a pause mark cut out, drawn in one color so macOS can tint it.
    static func menuIcon() -> NSImage {
        let image = NSImage(size: NSSize(width: 18, height: 18), flipped: false) { _ in
            let path = NSBezierPath(roundedRect: NSRect(x: 1, y: 4.5, width: 16, height: 12), xRadius: 3.2, yRadius: 3.2)
            path.move(to: NSPoint(x: 4.6, y: 4.5)); path.line(to: NSPoint(x: 4.6, y: 0.8)); path.line(to: NSPoint(x: 9.2, y: 4.5)); path.close()
            path.append(NSBezierPath(roundedRect: NSRect(x: 5.5, y: 7.4, width: 2.6, height: 6.2), xRadius: 1.0, yRadius: 1.0))
            path.append(NSBezierPath(roundedRect: NSRect(x: 9.9, y: 7.4, width: 2.6, height: 6.2), xRadius: 1.0, yRadius: 1.0))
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
