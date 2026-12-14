import AppKit
import SwiftUI

/// A small floating card with Heed's icon. System Settings has a "+" button, but dragging Heed into its list (from anywhere on the card) is easier.
/// Shown only when you press a "Open settings" button. It never changes any setting itself.
final class DragHelper {
    static var panel: NSPanel?
    private static var timer: Timer?
    private static var observer: NSObjectProtocol?
    private static let settings = "com.apple.systempreferences"

    static func close() {
        timer?.invalidate(); timer = nil
        if let o = observer { NSWorkspace.shared.notificationCenter.removeObserver(o); observer = nil }
        panel?.close(); panel = nil
    }

    /// The card has done its job once the permission is on, or you have moved on from System Settings (its password prompts don't count).
    /// Screen Recording never turns on until Heed restarts, so returning to Heed after visiting System Settings also counts as done.
    static func finished(granted: Bool, seenSettings: Bool, settingsRunning: Bool, front: String?, me: String?, needsRestart: Bool = false) -> Bool {
        if granted { return true }
        guard seenSettings else { return false }
        if !settingsRunning { return true }
        guard let front = front else { return false }
        if front == settings || front == "com.apple.SecurityAgent" || front == "com.apple.LocalAuthentication.UIAgent" { return false }
        if front == me { return needsRestart }
        return true
    }

    private static func watch(pane: String) {
        let needsRestart = pane == "Privacy_ScreenCapture"
        var seen = NSWorkspace.shared.frontmostApplication?.bundleIdentifier == settings
        var away = 0, ticks = 0
        observer = NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main) { note in
            let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
            if app?.bundleIdentifier == settings { seen = true }
        }
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { _ in
            ticks += 1
            let front = NSWorkspace.shared.frontmostApplication?.bundleIdentifier
            if front == settings { seen = true }
            let running = !NSRunningApplication.runningApplications(withBundleIdentifier: settings).isEmpty
            let me = Bundle.main.bundleIdentifier
            var done = finished(granted: pane == "Privacy_Microphone" ? Access.microphone : Access.screen, seenSettings: seen,
                                settingsRunning: running, front: front, me: me, needsRestart: needsRestart)
            // If System Settings never came to the front (for instance, it was already open on another Space), do not leave the card stuck forever.
            if !done && !seen && ticks >= 5 {
                let auth = front == "com.apple.SecurityAgent" || front == "com.apple.LocalAuthentication.UIAgent"
                if !running || (front != nil && front != settings && front != me && !auth) { done = true }
            }
            away = done ? away + 1 : 0
            if away >= 2 { close() } // twice in a row, so a quick glance elsewhere doesn't lose it
        }
    }

    static func show(pane: String, label: String) {
        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?" + pane)!)
        close()
        let needsRestart = (pane == "Privacy_ScreenCapture")
        let view = DragCard(label: label, needsRestart: needsRestart, close: { close() })
        let host = DragHostingView(rootView: view)
        host.appearance = NSAppearance(named: .darkAqua)
        let height: CGFloat = needsRestart ? 196 : 162
        let p = NSPanel(contentRect: NSRect(x: 0, y: 0, width: 376, height: height), styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        p.contentView = host
        p.isReleasedWhenClosed = false
        p.isOpaque = false; p.backgroundColor = .clear; p.hasShadow = true
        p.level = .floating; p.isMovableByWindowBackground = false
        p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        if let screen = NSScreen.main {
            let f = screen.visibleFrame
            p.setFrameOrigin(NSPoint(x: f.maxX - 416, y: f.minY + 60))
        }
        p.orderFrontRegardless()
        panel = p
        watch(pane: pane)
    }
}

private final class DragSourceProxy: NSObject, NSDraggingSource {
    func draggingSession(_ session: NSDraggingSession, sourceOperationMaskFor context: NSDraggingContext) -> NSDragOperation {
        [.copy, .link, .generic]
    }
}

/// Native AppKit hosting view that accepts first-mouse drags from ANYWHERE on the floating card
/// (even while System Settings is frontmost) while keeping all SwiftUI buttons clickable,
/// writing the exact synchronous NSURL (public.file-url) pasteboard item Finder uses.
private final class DragHostingView<Content: View>: NSHostingView<Content> {
    private let dragProxy = DragSourceProxy()
    private var downPoint: NSPoint?
    private var didDrag = false

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func mouseDown(with event: NSEvent) {
        downPoint = convert(event.locationInWindow, from: nil)
        didDrag = false
        super.mouseDown(with: event)
    }

    override func mouseDragged(with event: NSEvent) {
        let p = convert(event.locationInWindow, from: nil)
        if !didDrag, let start = downPoint, hypot(p.x - start.x, p.y - start.y) >= 4 {
            didDrag = true
            downPoint = nil
            let item = NSDraggingItem(pasteboardWriter: Bundle.main.bundleURL as NSURL)
            let img = (NSApp.applicationIconImage?.copy() as? NSImage) ?? NSApp.applicationIconImage
            img?.size = NSSize(width: 64, height: 64)
            let frame = NSRect(x: p.x - 32, y: p.y - 32, width: 64, height: 64)
            item.setDraggingFrame(frame, contents: img)
            beginDraggingSession(with: [item], event: event, source: dragProxy)
            return
        }
        super.mouseDragged(with: event)
    }

    override func mouseUp(with event: NSEvent) {
        downPoint = nil
        if didDrag { didDrag = false; return }
        super.mouseUp(with: event)
    }
}

private struct DragCard: View {
    let label: String
    let needsRestart: Bool
    let close: () -> Void
    @State private var wiggle = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(alignment: .top, spacing: 15) {
            VStack(spacing: 4) {
                Image(nsImage: NSApp.applicationIconImage)
                    .resizable()
                    .frame(width: 64, height: 64)
                    .shadow(color: .black.opacity(0.5), radius: 6, y: 3)
                    .offset(x: reduceMotion ? 0 : (wiggle ? 3 : -3))
                    .animation(reduceMotion ? nil : .easeInOut(duration: 0.85).repeatForever(autoreverses: true), value: wiggle)
                    .accessibilityLabel("Heed app icon. Drag from anywhere on this card into the list in System Settings, or use the plus button there.")
                Text("Drag card")
                    .font(.system(size: 10.5, weight: .semibold))
                    .foregroundColor(Color(white: 0.62))
            }
            .padding(.top, 2)
            VStack(alignment: .leading, spacing: 6) {
                Text(needsRestart ? "Turn on Screen Recording" : "Turn on \(label)")
                    .font(.system(size: 14, weight: .semibold))
                if needsRestart {
                    Text("1. Switch Heed on in the list — if it’s not listed yet, drag anywhere on this card into the list or click +.")
                        .font(.system(size: 11.8)).foregroundColor(Color(white: 0.78)).fixedSize(horizontal: false, vertical: true)
                    Text("2. Apple requires Heed to close and reopen once. Click “Quit & Reopen” if macOS asks, or press Restart below.")
                        .font(.system(size: 11.8)).foregroundColor(Color(white: 0.72)).fixedSize(horizontal: false, vertical: true)
                } else {
                    Text("In System Settings → \(label), switch Heed on — or drag anywhere on this card into the list if it isn’t listed yet.")
                        .font(.system(size: 12)).foregroundColor(Color(white: 0.75)).fixedSize(horizontal: false, vertical: true)
                }
                HStack(spacing: 12) {
                    if needsRestart {
                        Button("Restart Heed") {
                            DragHelper.close()
                            Access.restart()
                        }
                        .buttonStyle(.plain)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(Color(red: 0.42, green: 0.58, blue: 1))
                    }
                    Button("Reveal in Finder") {
                        NSWorkspace.shared.activateFileViewerSelecting([Bundle.main.bundleURL])
                    }
                    .buttonStyle(.plain)
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundColor(Color(white: 0.65))
                    Spacer(minLength: 4)
                    Button("Done", action: close)
                        .buttonStyle(.plain)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(Color(white: 0.85))
                }
                .padding(.top, 2)
            }
        }
        .foregroundColor(.white)
        .padding(16).frame(width: 376, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Color(red: 0.07, green: 0.08, blue: 0.11)))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(Color.white.opacity(0.14), lineWidth: 1))
        .overlay(alignment: .topTrailing) {
            Button(action: close) { Image(systemName: "xmark").font(.system(size: 10, weight: .bold)).foregroundColor(Color(white: 0.7)).frame(width: 26, height: 26).contentShape(Rectangle()) }
                .buttonStyle(.plain).accessibilityLabel("Close").padding(4)
        }
        .onAppear { if !reduceMotion { wiggle = true } }
    }
}
