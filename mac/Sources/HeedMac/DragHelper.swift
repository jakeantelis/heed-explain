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
        let view = DragCard(label: label, close: { close() })
        let host = NSHostingView(rootView: view)
        host.appearance = NSAppearance(named: .darkAqua)
        let p = NSPanel(contentRect: NSRect(x: 0, y: 0, width: 340, height: 150), styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        p.contentView = host
        p.isOpaque = false; p.backgroundColor = .clear; p.hasShadow = true
        p.level = .floating; p.isMovableByWindowBackground = false   // a drag anywhere on the card drags Heed, not the card
        p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        if let screen = NSScreen.main {
            let f = screen.visibleFrame
            p.setFrameOrigin(NSPoint(x: f.maxX - 380, y: f.minY + 60))
        }
        p.orderFrontRegardless()
        panel = p
        watch(pane: pane)
    }
}

private struct DragCard: View {
    let label: String
    let close: () -> Void
    @State private var wiggle = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: 16) {
            Image(nsImage: NSApp.applicationIconImage)
                .resizable().frame(width: 64, height: 64)
                .shadow(color: .black.opacity(0.5), radius: 6, y: 3)
                .offset(x: reduceMotion ? 0 : (wiggle ? 4 : -4))
                .animation(reduceMotion ? nil : .easeInOut(duration: 0.7).repeatForever(autoreverses: true), value: wiggle)
                .accessibilityLabel("Heed app icon. Drag this card into the list in System Settings, or use the plus button there.")
            VStack(alignment: .leading, spacing: 5) {
                Text("Drag Heed into the list").font(.system(size: 14, weight: .semibold))
                Text("In System Settings, \(label): drag from anywhere on this card into the list, or press the + button and choose Heed. Then switch it on.")
                    .font(.system(size: 12)).foregroundColor(Color(white: 0.7)).fixedSize(horizontal: false, vertical: true)
                Button("Done", action: close).buttonStyle(.plain).font(.system(size: 12, weight: .semibold)).foregroundColor(Color(red: 0.271, green: 0.455, blue: 0.961))
            }
        }
        .foregroundColor(.white)
        .padding(18).frame(width: 340, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Color(red: 0.07, green: 0.08, blue: 0.11)))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(Color.white.opacity(0.14), lineWidth: 1))
        .contentShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .onDrag({ NSItemProvider(contentsOf: Bundle.main.bundleURL) ?? NSItemProvider() },
                preview: { Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 64, height: 64) })
        .help("Drag this into the list in System Settings")
        // Added after the drag, so a click on it is never taken for the start of one.
        .overlay(alignment: .topTrailing) {
            Button(action: close) { Image(systemName: "xmark").font(.system(size: 10, weight: .bold)).foregroundColor(Color(white: 0.7)).frame(width: 26, height: 26).contentShape(Rectangle()) }
                .buttonStyle(.plain).accessibilityLabel("Close").padding(4)
        }
        .onAppear { if !reduceMotion { wiggle = true } }
    }
}
