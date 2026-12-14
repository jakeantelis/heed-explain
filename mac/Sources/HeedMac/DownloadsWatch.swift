import Foundation

/// Opt-in watcher for newly downloaded files in ~/Downloads. Off unless switched on in Settings -> Extras.
/// Uses a kernel file-system event source (zero polling when idle), ignores existing files, and never opens or runs anything.
final class DownloadsWatch {
    static let watchedExtensions: Set<String> = [
        "dmg", "pkg", "mpkg", "app", "zip",
        "docm", "xlsm", "pptm", "docx", "xlsx", "pptx",
        "pdf", "rtf", "webloc", "url", "html", "htm", "svg", "ics",
        "command", "sh", "zsh", "scpt", "applescript", "mobileconfig"
    ]
    private static let tempExtensions: Set<String> = ["download", "crdownload", "part", "tmp", "opdownload"]

    private let folder: URL
    private let onNewFile: (URL) -> Void
    private var fd: Int32 = -1
    private var source: DispatchSourceFileSystemObject?
    private var known = Set<String>()
    private let queue = DispatchQueue(label: "heed.downloads-watch")

    init(folder: URL = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Downloads"), onNewFile: @escaping (URL) -> Void) {
        self.folder = folder.resolvingSymlinksInPath().standardizedFileURL
        self.onNewFile = onNewFile
    }

    deinit { stop() }

    static func shouldAlert(name: String) -> Bool {
        guard !name.hasPrefix(".") else { return false }
        let ext = (name as NSString).pathExtension.lowercased()
        if tempExtensions.contains(ext) { return false }
        return watchedExtensions.contains(ext)
    }

    func start() {
        stop()
        // Remember everything already in the folder so older files are never flagged.
        if let existing = try? FileManager.default.contentsOfDirectory(atPath: folder.path) {
            known = Set(existing)
        }
        let descriptor = open(folder.path, O_EVTONLY)
        guard descriptor >= 0 else { return }
        fd = descriptor
        let src = DispatchSource.makeFileSystemObjectSource(fileDescriptor: descriptor, eventMask: [.write, .rename], queue: queue)
        src.setEventHandler { [weak self] in self?.scan() }
        src.setCancelHandler { close(descriptor) }
        source = src
        src.resume()
    }

    func scan() {
        guard let items = try? FileManager.default.contentsOfDirectory(atPath: folder.path) else { return }
        let current = Set(items)
        let added = current.subtracting(known).sorted()
        known = current
        for name in added where Self.shouldAlert(name: name) {
            let url = folder.appendingPathComponent(name)
            // Keep symlinks visible to FileInspector (never follow outside ~/Downloads automatically)
            let parentResolved = url.deletingLastPathComponent().resolvingSymlinksInPath().standardizedFileURL
            guard parentResolved.path == folder.path else { continue }
            // Never trigger on named pipes (FIFOs), sockets, or device nodes.
            let kind = FileInspector.entryKind(at: url.path)
            guard kind == .regular || kind == .directory || kind == .symlink else { continue }
            DispatchQueue.main.async { self.onNewFile(url) }
            break // one calm alert at a time
        }
    }

    func stop() {
        if let src = source { source = nil; src.cancel(); fd = -1 }
        else if fd >= 0 { close(fd); fd = -1 }
    }
}
