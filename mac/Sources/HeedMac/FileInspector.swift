import Foundation
import Darwin
import Security

/// Looks at a downloaded app, installer or disk image using Apple's own tools (codesign, spctl, pkgutil) and the
/// download history macOS keeps. It only reads. It never opens, mounts or runs the file, and nothing leaves the Mac.
/// It describes what the signature says. It does not say whether software is safe.
enum FileInspector {
    private static let signable: Set<String> = ["app", "dmg", "pkg", "mpkg", "framework", "bundle", "plugin", "component", "vst3", "appex", "kext", "dylib", "saver", "prefpane"]
    private static let zipBacked: Set<String> = ["zip", "docx", "docm", "xlsx", "xlsm", "pptx", "pptm", "odt", "ods", "odp", "jar", "apk", "ipa"]

    enum EntryKind { case regular, directory, symlink, special, missing }

    /// Classifies a filesystem path using lstat (never follows symlinks, never opens FIFOs or devices).
    static func entryKind(at path: String) -> EntryKind {
        var st = stat()
        guard lstat(path, &st) == 0 else { return .missing }
        switch st.st_mode & S_IFMT {
        case S_IFREG: return .regular
        case S_IFDIR: return .directory
        case S_IFLNK: return .symlink
        default: return .special
        }
    }

    /// Safely reads up to `limit` bytes from a regular file using O_NOFOLLOW | O_NONBLOCK + fstat(S_IFREG),
    /// rejecting symlinks, FIFOs, sockets, and device nodes without blocking or dereferencing.
    static func safeReadData(url: URL, limit: Int) -> Data? {
        guard limit > 0 else { return Data() }
        let fd = Darwin.open(url.path, O_RDONLY | O_NOFOLLOW | O_NONBLOCK)
        guard fd >= 0 else { return nil }
        defer { Darwin.close(fd) }
        var st = stat()
        guard fstat(fd, &st) == 0, (st.st_mode & S_IFMT) == S_IFREG else { return nil }
        let want = min(limit, Int(max(0, min(st.st_size, Int64(limit)))))
        var out = Data()
        out.reserveCapacity(want)
        var buf = [UInt8](repeating: 0, count: min(65_536, max(1, limit)))
        while out.count < limit {
            let remaining = limit - out.count
            let n = buf.withUnsafeMutableBytes { ptr -> Int in
                Darwin.read(fd, ptr.baseAddress, min(ptr.count, remaining))
            }
            if n > 0 {
                out.append(contentsOf: buf.prefix(n))
            } else if n == 0 {
                break
            } else if errno == EINTR {
                continue
            } else {
                return nil
            }
        }
        return out
    }

    /// Safely reads up to the last `maxBytes` of a regular file using O_NOFOLLOW | O_NONBLOCK + fstat(S_IFREG).
    static func safeReadTail(url: URL, maxBytes: Int) -> (tail: Data, size: Int)? {
        guard maxBytes > 0 else { return nil }
        let fd = Darwin.open(url.path, O_RDONLY | O_NOFOLLOW | O_NONBLOCK)
        guard fd >= 0 else { return nil }
        defer { Darwin.close(fd) }
        var st = stat()
        guard fstat(fd, &st) == 0, (st.st_mode & S_IFMT) == S_IFREG, st.st_size >= 0 else { return nil }
        let size = Int(min(st.st_size, Int64(Int.max)))
        if size == 0 { return (Data(), 0) }
        let offset = max(0, st.st_size - Int64(maxBytes))
        guard Darwin.lseek(fd, offset, SEEK_SET) >= 0 else { return nil }
        var out = Data()
        out.reserveCapacity(min(size, maxBytes))
        var buf = [UInt8](repeating: 0, count: 65_536)
        while out.count < maxBytes {
            let remaining = maxBytes - out.count
            let n = buf.withUnsafeMutableBytes { ptr -> Int in
                Darwin.read(fd, ptr.baseAddress, min(ptr.count, remaining))
            }
            if n > 0 {
                out.append(contentsOf: buf.prefix(n))
            } else if n == 0 {
                break
            } else if errno == EINTR {
                continue
            } else {
                return nil
            }
        }
        return (out, size)
    }

    /// Checks the first 4 bytes for a ZIP header (PK..), catching Office docs (.docm/.xlsm), .jar, .apk, or renamed zips without unpacking.
    private static func looksLikeZip(_ url: URL) -> Bool {
        guard let head = safeReadData(url: url, limit: 4), head.count == 4 else { return false }
        return head[0] == 0x50 && head[1] == 0x4b && ((head[2] == 3 && head[3] == 4) || (head[2] == 5 && head[3] == 6) || (head[2] == 7 && head[3] == 8))
    }
    private static let limits = "This tells you who signed the file and whether macOS accepts that signature. A signature is not a promise that the software is good, and a missing one is not proof that it is bad. Heed never opens or runs the file."

    struct ToolResult {
        let output: String
        let exitCode: Int32
        let timedOut: Bool
    }

    /// Runs one of Apple's command-line tools and returns its output, exit code, and timeout flag. Stops it if it takes too long.
    private static func run(_ tool: String, _ args: [String], timeout: TimeInterval = 40) -> ToolResult {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: tool)
        process.arguments = args
        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = pipe
        do { try process.run() } catch { return ToolResult(output: "", exitCode: -1, timedOut: false) }
        final class Box: @unchecked Sendable { var data = Data() }
        let box = Box()
        let group = DispatchGroup()
        group.enter()
        DispatchQueue.global().async { box.data = pipe.fileHandleForReading.readDataToEndOfFile(); group.leave() }
        let deadline = Date().addingTimeInterval(timeout)
        var timedOut = false
        while process.isRunning && Date() < deadline { usleep(40_000) }
        if process.isRunning {
            timedOut = true
            process.terminate()
            let killDeadline = Date().addingTimeInterval(2)
            while process.isRunning && Date() < killDeadline { usleep(40_000) }
            if process.isRunning { kill(process.processIdentifier, SIGKILL) }
        }
        process.waitUntilExit()
        group.wait()
        return ToolResult(output: String(decoding: box.data, as: UTF8.self), exitCode: process.terminationStatus, timedOut: timedOut)
    }

    private static func field(_ text: String, _ key: String) -> [String] {
        text.split(separator: "\n").compactMap { line in
            line.hasPrefix(key + "=") ? String(line.dropFirst(key.count + 1)) : nil
        }
    }

    /// "Developer ID Application: Name (TEAMID)" -> ("Name", "TEAMID")
    private static func person(_ authority: String) -> (name: String, team: String?) {
        var s = authority
        for p in ["Developer ID Application: ", "Developer ID Installer: ", "Apple Distribution: ", "Mac Developer: ", "Apple Development: "] where s.hasPrefix(p) { s = String(s.dropFirst(p.count)) }
        if let open = s.lastIndex(of: "("), s.hasSuffix(")") {
            let team = String(s[s.index(after: open)..<s.index(before: s.endIndex)])
            return (String(s[..<open]).trimmingCharacters(in: .whitespaces), team)
        }
        return (s, nil)
    }

    /// Where the file was downloaded from and which app saved it, if macOS recorded that.
    private static func history(_ path: String) -> (urls: [String], app: String?, when: Date?) {
        var urls: [String] = []
        let size = getxattr(path, "com.apple.metadata:kMDItemWhereFroms", nil, 0, 0, XATTR_NOFOLLOW)
        if size > 0 {
            var buffer = [UInt8](repeating: 0, count: size)
            if getxattr(path, "com.apple.metadata:kMDItemWhereFroms", &buffer, size, 0, XATTR_NOFOLLOW) == size,
               let list = try? PropertyListSerialization.propertyList(from: Data(buffer), options: [], format: nil) as? [String] {
                urls = list.filter { !$0.isEmpty }
            }
        }
        var q = ""
        let qSize = getxattr(path, "com.apple.quarantine", nil, 0, 0, XATTR_NOFOLLOW)
        if qSize > 0 {
            var qBuf = [UInt8](repeating: 0, count: qSize)
            if getxattr(path, "com.apple.quarantine", &qBuf, qSize, 0, XATTR_NOFOLLOW) == qSize {
                q = String(decoding: qBuf, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
            }
        }
        let parts = q.split(separator: ";", omittingEmptySubsequences: false).map(String.init)
        var app: String?, when: Date?
        if parts.count >= 3 {
            app = parts[2].isEmpty ? nil : parts[2]
            if let secs = UInt64(parts[1], radix: 16) { when = Date(timeIntervalSince1970: TimeInterval(secs)) }
        }
        return (urls, app, when)
    }

    private static let decoyDocExts: Set<String> = ["pdf", "doc", "docx", "xls", "xlsx", "ppt", "pptx", "txt", "rtf", "csv", "jpg", "jpeg", "png", "gif", "heic", "webp", "mp3", "mp4", "mov", "wav"]
    private static let activeEndExts: Set<String> = ["command", "sh", "zsh", "bash", "scpt", "applescript", "html", "htm", "svg", "mobileconfig", "webloc", "url", "app", "dmg", "pkg", "mpkg", "exe", "scr", "bat", "cmd", "js", "vbs", "hta", "msi", "jar", "apk", "lnk"]

    /// Shared filename-level warnings (invisible/BiDi spoofing and double extensions like Invoice.pdf.command) for all file types.
    static func filenameWarnings(for url: URL, skipHidden: Bool = false) -> [Block] {
        var out: [Block] = []
        if !skipHidden && hidesCharacters(url.path) {
            out.append(Block(title: "Hidden characters in the name", body: "The name or folder contains invisible characters, which can be used to disguise what a file is.", learn: nil))
        }
        let name = url.lastPathComponent
        let segs = name.split(separator: ".", omittingEmptySubsequences: true).map { String($0).lowercased() }
        if segs.count >= 3 {
            let last = segs[segs.count - 1]
            let prev = segs[segs.count - 2]
            if activeEndExts.contains(last) && decoyDocExts.contains(prev) {
                out.append(Block(title: "File name looks like a document, but isn’t", body: "“\(name)” ends in .\(last), not .\(prev). Putting a document ending before a script, app, or web-file ending is a classic disguise.", learn: nil))
            }
        }
        return out
    }

    /// `addressCheck` runs the shared link check on the download address (supplied by the app so this file stays on its own).
    /// The last part of a zip, where its list of names is kept, and the size of the whole file. Only reads.
    private static func zipTail(_ url: URL) -> (tail: Data, size: Int)? {
        safeReadTail(url: url, maxBytes: 4 * 1024 * 1024)
    }

    static func inspect(_ url: URL, addressCheck: ((String) -> Outcome?)? = nil, zipCheck: ((Data, Int) -> ZipOutcome?)? = nil) -> Outcome {
        let path = url.path
        let ext = url.pathExtension.lowercased()
        let name = url.lastPathComponent
        var blocks: [Block] = []
        var flagged = 0
        var lines: [String] = []
        func add(_ title: String, _ body: String, _ flag: Bool) {
            blocks.append(Block(title: title, body: body, learn: nil))
            lines.append(title + ": " + body)
            if flag { flagged += 1 }
        }

        let kind = entryKind(at: path)
        if kind == .missing {
            return Outcome(empty: false, mode: "file", headline: "Heed could not find that file.", blocks: [], limits: limits, summary: nil)
        }
        if kind == .special {
            add("Special system file (not read)", "“\(clean(name))” is a named pipe, socket, or device node rather than an ordinary file. Heed did not open or read it.", true)
            let headline = "One thing worth a second look"
            let summary = "Heed looked at " + clean(name) + ":\n" + lines.map { "- " + $0 }.joined(separator: "\n") + "\n(" + headline + " " + limits + ")"
            return Outcome(empty: false, mode: "file", headline: headline, blocks: blocks, limits: limits, summary: summary)
        }

        let isDir = (kind == .directory)
        let hiddenName = hidesCharacters(path)
        let doubleExtWarnings = filenameWarnings(for: url, skipHidden: true)
        var zip: ZipOutcome?

        if kind == .symlink {
            let dest = (try? FileManager.default.destinationOfSymbolicLink(atPath: path)).map(clean) ?? "another location"
            add("This file is a shortcut link (symlink)", "“\(clean(name))” points to \(dest). Heed did not follow this link or open what it points to.", true)
            if hiddenName {
                add("Hidden characters in the name", "The name or folder contains invisible characters, which can be used to disguise what a file is.", true)
            }
            for w in doubleExtWarnings { add(w.title, w.body, true) }
        } else {
            if !isDir, !signable.contains(ext), (zipBacked.contains(ext) || looksLikeZip(url)), let part = zipTail(url) {
                zip = zipCheck?(part.tail, part.size)
            }

            if let zip = zip {
                if hiddenName {
                    add("Hidden characters in the name", "The name or folder contains invisible characters, which can be used to disguise what a file is.", true)
                }
                for w in doubleExtWarnings { add(w.title, w.body, true) }
                for fact in zip.facts where fact.count == 2 && fact[0] != "Kind of file" { add(fact[0], fact[1], false) }
                for note in zip.notes { add("What to notice", note, false) }
                flagged += zip.flagged
            } else if signable.contains(ext) && hiddenName {
                add("Hidden characters in the name", "The name or folder contains invisible characters, which can be used to disguise what a file is. Heed did not ask macOS about its signature.", true)
                for w in doubleExtWarnings { add(w.title, w.body, true) }
            } else if signable.contains(ext) {
                for w in doubleExtWarnings { add(w.title, w.body, true) }
                if ext == "pkg" || ext == "mpkg" {
                    inspectInstaller(path, add: add)
                } else {
                    inspectSigned(path, ext: ext, add: add)
                }
            } else {
                if hiddenName {
                    add("Hidden characters in the name", "The name or folder contains invisible characters, which can be used to disguise what a file is.", true)
                }
                for w in doubleExtWarnings { add(w.title, w.body, true) }
                add("Kind of file", isDir
                    ? "This is a folder or bundle Heed does not know how to read. It only shows where it came from, below."
                    : "Heed does not read inside this kind of file " + (ext.isEmpty ? "(no extension)" : "(." + ext + ")") + ". Pictures, PDFs, Office documents, emails, web shortcuts, HTML pages, calendar invites, voice notes, zips, apps, disk images (.dmg) and installers (.pkg) can be checked. It only shows where the file came from, below.", false)
            }
        }

        let h = history(path)
        if !h.urls.isEmpty || h.app != nil {
            var bits: [String] = []
            if let first = h.urls.first, let host = URL(string: first)?.host { bits.append("The file was downloaded from " + host + ".") }
            if let app = h.app { bits.append("It was saved by " + clean(app) + (h.when.map { " on " + DateFormatter.localizedString(from: $0, dateStyle: .medium, timeStyle: .short) } ?? "") + ".")
            }
            add("Where it came from", bits.joined(separator: " ") + " Websites can say anything about where a file really came from, so treat this as a clue.", false)
        }
        if let first = h.urls.first, let check = addressCheck?(first), (check.headline ?? "").contains("to notice") {
            let text = (check.blocks ?? []).map { $0.body }.joined(separator: " ")
            add("About the download address", "The address it was downloaded from has something worth a look. " + text, true)
        }

        let headline: String
        if let zip = zip, flagged == 0 { headline = zip.headline }
        else if flagged > 0 { headline = flagged == 1 ? "One thing worth a second look" : "\(flagged) things worth a second look" }
        else if signable.contains(ext) { headline = "Nothing stood out. That doesn’t mean it’s who it says." }
        else { headline = "Heed does not read this kind of file." }
        let said = zip?.limits ?? limits
        // The names found inside a zip stay out of the text people copy and send.
        if zip != nil { lines = lines.filter { $0.hasPrefix("What to notice") || $0.hasPrefix("Where it came from") || $0.hasPrefix("About the download") } }
        let summary = "Heed looked at " + clean(name) + ":\n" + lines.map { "- " + $0 }.joined(separator: "\n") + "\n(" + headline + " " + said + ")"
        return Outcome(empty: false, mode: "file", headline: headline, blocks: blocks, limits: said, summary: summary)
    }

    /// Newlines and text-direction overrides in a name could forge lines in a tool's answer or on screen.
    static func hidesCharacters(_ s: String) -> Bool {
        s.unicodeScalars.contains { $0.properties.generalCategory == .control || (0x202A...0x202E).contains($0.value) || (0x2066...0x2069).contains($0.value) }
    }

    /// Text taken from untrusted metadata/certificates is flattened (no newlines/BiDi) and kept short.
    static func clean(_ s: String) -> String {
        String(String.UnicodeScalarView(s.unicodeScalars.filter { !hidesCharacters(String($0)) }).prefix(120))
    }

    private static func meets(_ code: SecStaticCode, _ rule: String) -> Bool {
        var requirement: SecRequirement?
        guard SecRequirementCreateWithString(rule as CFString, [], &requirement) == errSecSuccess, let requirement = requirement else { return false }
        return SecStaticCodeCheckValidity(code, SecCSFlags(rawValue: kSecCSDoNotValidateResources), requirement) == errSecSuccess
    }

    private static func inspectSigned(_ path: String, ext: String, add: (String, String, Bool) -> Void) {
        // Asked of Apple's Security framework as data, never read back out of printed text.
        var made: SecStaticCode?
        var dict: CFDictionary?
        guard SecStaticCodeCreateWithPath(URL(fileURLWithPath: path) as CFURL, [], &made) == errSecSuccess, let code = made,
              SecCodeCopySigningInformation(code, SecCSFlags(rawValue: kSecCSSigningInformation), &dict) == errSecSuccess,
              let info = dict as? [String: Any], info[kSecCodeInfoIdentifier as String] != nil else {
            add("Not signed", "This has no signature at all, so there is nothing that says who made it. macOS may refuse to open it or ask you to override a warning. Signed software tells you who made it, and this does not.", true)
            return
        }
        let flags = (info[kSecCodeInfoFlags as String] as? NSNumber)?.uint32Value ?? 0
        let leaf = (info[kSecCodeInfoCertificates as String] as? [SecCertificate])?.first
        let authority = leaf.flatMap { SecCertificateCopySubjectSummary($0) as String? }
        if flags & SecCodeSignatureFlags.adhoc.rawValue != 0 || authority == nil {
            add("Signed by no one in particular", "It carries a signature that anyone can make for themselves (called ad hoc). It does not say who made it.", true)
        } else if meets(code, "anchor apple") {
            add("Signed by Apple", "This is part of macOS, signed by Apple.", false)
        } else if !meets(code, "anchor apple generic") {
            add("A certificate Apple did not issue", "Someone made their own certificate to sign this. The name on it can say anything, so it does not tell you who made it.", true)
        } else {
            let who = person(clean(authority ?? ""))
            var text = "Signed by " + who.name + (who.team.map { " (developer ID " + $0 + ")" } ?? "") + "."
            if let t = info[kSecCodeInfoTimestamp as String] as? Date ?? info[kSecCodeInfoTime as String] as? Date { text += " Signed on " + DateFormatter.localizedString(from: t, dateStyle: .medium, timeStyle: .short) + "." }
            text += " Anyone can pay Apple to register as a developer, so this says who signed it, not that they can be trusted."
            add("Who signed it", text, false)
        }

        let assessType = ext == "dmg" ? ["--type", "open", "--context", "context:primary-signature"] : ["--type", "execute"]
        let assessRes = run("/usr/sbin/spctl", ["--assess"] + assessType + ["-vv", path])
        let assess = assessRes.output
        let verdict = assess.split(separator: "\n").first.map(String.init) ?? ""
        let accepted = !assessRes.timedOut && verdict.hasSuffix(": accepted")
        let rejected = !assessRes.timedOut && (verdict.hasSuffix(": rejected") || verdict.contains(path + ": rejected"))
        let source = field(assess, "source").first ?? ""

        if assessRes.timedOut {
            add("Could not finish macOS check", "macOS took too long to assess this file, so Heed cannot report whether macOS accepts it.", true)
        } else if accepted {
            if source == "Notarized Developer ID" {
                add("Apple checked it", "Apple’s notary service scanned this for known malware when the developer submitted it, and macOS accepts it. That is one check, and it is not a guarantee.", false)
            } else if source == "Mac App Store" {
                add("From the Mac App Store", "macOS recognizes this as an App Store app, which Apple reviewed before it was sold.", false)
            } else if source == "Developer ID" {
                add("Not notarized", "It is signed by a registered developer, but Apple did not scan it (no notarization). Older software is often like this, but today most trustworthy Mac software is notarized.", true)
            }
        } else if rejected {
            let why = clean(verdict.replacingOccurrences(of: path + ": ", with: ""))
            add("macOS rejects it", "macOS’s own security check says it should not be opened as it is (" + why + "). That can happen when something was changed after signing.", true)
        }

        if ext == "app" || ext == "framework" || ext == "bundle" || ext == "plugin" || ext == "component" || ext == "vst3" || ext == "appex" {
            let verify = run("/usr/bin/codesign", ["--verify", "--deep", "--strict", path])
            if verify.timedOut {
                add("Could not finish verifying the signature", "macOS took too long to check every file inside this bundle, so Heed cannot confirm whether anything changed after signing.", true)
            } else if verify.exitCode == 0 && verify.output.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                add("Nothing changed since signing", "Every file in it still matches the signature, so nothing was added or altered after it was signed.", false)
            } else {
                let rawDetail = verify.output.split(separator: "\n").first.map(String.init) ?? ""
                let detail = clean(rawDetail.replacingOccurrences(of: path + ": ", with: ""))
                let suffix = detail.isEmpty ? "" : " (" + detail + ")"
                add("Changed after signing", "Some files in it do not match the signature, which means something was added, removed or altered after it was signed." + suffix, true)
            }
        }
    }

    static func parsePkgutil(output: String, exitCode: Int32, timedOut: Bool) -> [(title: String, body: String, flag: Bool)] {
        if timedOut {
            return [("Could not finish checking this installer", "macOS took too long to check this installer’s signature. Do not rely on it.", true)]
        }
        // Drop everything before the first Status: line so the file's own name cannot forge output lines.
        let relevantLines = output.split(separator: "\n", omittingEmptySubsequences: false)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .drop { !$0.hasPrefix("Status:") }
        guard let firstLine = relevantLines.first else {
            return [("Could not read this installer", "macOS could not read a signature from this file. It may be damaged or not a real installer.", true)]
        }
        let statusVal = firstLine.dropFirst("Status:".count).trimmingCharacters(in: .whitespaces).lowercased()
        if statusVal.contains("no signature") {
            return [("Not signed", "This installer has no signature, so there is nothing that says who made it. Installers can change your whole Mac, so be especially careful.", true)]
        }
        if statusVal.contains("invalid") {
            return [("Invalid installer signature", "macOS says this installer’s signature is invalid — it may have been altered or damaged after signing. Do not rely on it.", true)]
        }
        if statusVal.contains("revoked") {
            return [("Revoked installer certificate", "The certificate used to sign this installer has been revoked. Do not open or install it.", true)]
        }
        if statusVal.contains("expired") {
            return [("Expired installer certificate", "The certificate used to sign this installer has expired, so macOS cannot confirm it is still valid.", true)]
        }
        if statusVal.contains("untrusted") {
            return [("A certificate macOS does not trust", "The name on it can say anything, so it does not tell you who made this installer. Do not rely on it.", true)]
        }
        guard exitCode == 0 && statusVal.hasPrefix("signed") else {
            return [("Could not verify this installer’s signature", "macOS reported an unverified signature status (" + clean(statusVal) + "). Do not rely on it.", true)]
        }

        var items: [(title: String, body: String, flag: Bool)] = []
        let certs = relevantLines.filter { $0.range(of: #"^\d+\. "#, options: .regularExpression) != nil }
        if let firstCert = certs.first {
            let who = person(clean(String(firstCert.drop(while: { $0.isNumber || $0 == "." || $0 == " " }))))
            items.append(("Who signed it", "Signed by " + who.name + (who.team.map { " (developer ID " + $0 + ")" } ?? "") + ". Anyone can pay Apple to register as a developer, so this says who signed it, not that they can be trusted.", false))
        }
        let notarizationLine = relevantLines
            .first { $0.hasPrefix("Notarization:") }
            .map { $0.dropFirst("Notarization:".count).trimmingCharacters(in: .whitespaces).lowercased() } ?? ""
        if notarizationLine.contains("trusted by the apple notary service") {
            items.append(("Apple checked it", "Apple’s notary service scanned this installer for known malware, and macOS accepts it. That is one check, and it is not a guarantee.", false))
        } else {
            items.append(("Not notarized", "It is signed by a registered developer, but Apple did not scan it (no notarization). Be extra careful with installers that ask for your password.", true))
        }
        return items
    }

    private static func inspectInstaller(_ path: String, add: (String, String, Bool) -> Void) {
        let res = run("/usr/sbin/pkgutil", ["--check-signature", path])
        for item in parsePkgutil(output: res.output, exitCode: res.exitCode, timedOut: res.timedOut) {
            add(item.title, item.body, item.flag)
        }
    }
}
