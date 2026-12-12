import AppKit
import SwiftUI

/// A small floating card with Heed's icon. System Settings has a "+" button, but dragging Heed into its list (from anywhere on the card) is easier.
/// Shown only when you press a "Open settings" button. It never changes any setting itself.
final class DragHelper {
    static var panel: NSPanel?

    static func show(pane: String, label: String) {
        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?" + pane)!)
        panel?.close()
        let view = DragCard(label: label, close: { panel?.close(); panel = nil })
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
    }
}

private struct DragCard: View {
    let label: String
    let close: () -> Void
    @State private var wiggle = false

    var body: some View {
        HStack(spacing: 16) {
            Image(nsImage: NSApp.applicationIconImage)
                .resizable().frame(width: 64, height: 64)
                .shadow(color: .black.opacity(0.5), radius: 6, y: 3)
                .offset(x: wiggle ? 4 : -4)
                .animation(.easeInOut(duration: 0.7).repeatForever(autoreverses: true), value: wiggle)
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
        .onAppear { wiggle = true }
    }
}
