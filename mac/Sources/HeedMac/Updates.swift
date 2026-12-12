import AppKit
import Sparkle

/// Signed updates with Sparkle. Off unless the build was given an update feed address, so test builds never go online.
/// Heed only looks when you choose Check for Updates.
enum Updates {
    static let controller: SPUStandardUpdaterController? = Bundle.main.object(forInfoDictionaryKey: "SUFeedURL") == nil ? nil
        : SPUStandardUpdaterController(startingUpdater: true, updaterDelegate: nil, userDriverDelegate: nil)

    static func addMenuItem(to menu: NSMenu, at index: Int? = nil) {
        guard let controller = controller else { return }
        let item = NSMenuItem(title: "Check for Updates…", action: #selector(SPUStandardUpdaterController.checkForUpdates(_:)), keyEquivalent: "")
        item.target = controller
        if let index = index { menu.insertItem(item, at: min(index, menu.numberOfItems)) } else { menu.addItem(item) }
    }
}
