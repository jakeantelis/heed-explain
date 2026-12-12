import AppKit
import ServiceManagement

/// Forgetting and removing Heed. Only ever touches items named after Heed's own bundle identifier.
enum Cleanup {
    static let id = "com.stillsentry.heed"

    static func leftovers(home: URL) -> [URL] {
        ["Library/Caches/\(id)", "Library/Saved Application State/\(id).savedState", "Library/HTTPStorages/\(id)", "Library/HTTPStorages/\(id).binarycookies"]
            .map { home.appendingPathComponent($0) }
    }

    static func removeLeftovers(home: URL) {
        for url in leftovers(home: home) { try? FileManager.default.removeItem(at: url) }
    }

    /// Settings, caches and the open-at-login entry. Heed keeps no history of what you check.
    static func forget() {
        try? SMAppService.mainApp.unregister()
        removeLeftovers(home: FileManager.default.homeDirectoryForCurrentUser)
        UserDefaults.standard.removePersistentDomain(forName: id)
        UserDefaults.standard.synchronize()
    }

    private static func confirm(_ title: String, _ text: String, _ action: String) -> Bool {
        let alert = NSAlert()
        alert.messageText = title; alert.informativeText = text
        alert.addButton(withTitle: action); alert.addButton(withTitle: "Cancel")
        NSApp.activate(ignoringOtherApps: true)
        return alert.runModal() == .alertFirstButtonReturn
    }

    static func askReset() {
        guard confirm("Reset Heed?", "This clears Heed's settings and cache and turns off open at login. Heed keeps no history of what you check. Heed then quits; open it again for a fresh start.", "Reset and Quit") else { return }
        forget(); exit(0)
    }

    static func askUninstall() {
        let app = Bundle.main.bundleURL
        guard app.pathExtension == "app", Bundle.main.bundleIdentifier == id else { return }
        guard confirm("Uninstall Heed?", "Heed clears its settings and cache, moves itself to the Trash and quits. If you gave it Screen Recording or Microphone access, you can also remove it in System Settings, Privacy & Security.", "Uninstall") else { return }
        forget()
        NSWorkspace.shared.recycle([app]) { _, error in
            DispatchQueue.main.async {
                if error == nil { exit(0) }
                let alert = NSAlert()
                alert.messageText = "Heed could not move itself to the Trash"
                alert.informativeText = "Your settings are cleared. To finish, drag Heed from Applications to the Trash."
                alert.runModal()
            }
        }
    }
}
