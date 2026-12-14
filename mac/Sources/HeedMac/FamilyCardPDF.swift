import AppKit
import CoreGraphics
import Foundation

/// Generates a clean, 1-page printable US Letter "Family Safety Card" PDF natively via CoreGraphics.
/// Nothing filled in is ever stored by Heed — the user prints it and writes their private code word & numbers by hand.
enum FamilyCardPDF {
    static func render() -> Data? {
        let data = NSMutableData()
        var page = CGRect(x: 0, y: 0, width: 612, height: 792) // US Letter 8.5 x 11 in
        guard let consumer = CGDataConsumer(data: data as CFMutableData),
              let ctx = CGContext(consumer: consumer, mediaBox: &page, nil) else { return nil }

        ctx.beginPDFPage(nil)
        let nsCtx = NSGraphicsContext(cgContext: ctx, flipped: true)
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = nsCtx

        // Flip to top-down coordinates for clean layout math.
        ctx.translateBy(x: 0, y: page.height)
        ctx.scaleBy(x: 1, y: -1)

        let ink = NSColor(srgbRed: 0.09, green: 0.12, blue: 0.15, alpha: 1)
        let muted = NSColor(srgbRed: 0.34, green: 0.40, blue: 0.45, alpha: 1)
        let accent = NSColor(srgbRed: 0.16, green: 0.35, blue: 0.82, alpha: 1)
        let border = NSColor(srgbRed: 0.80, green: 0.84, blue: 0.88, alpha: 1)
        let softBg = NSColor(srgbRed: 0.95, green: 0.97, blue: 0.99, alpha: 1)
        let warnBg = NSColor(srgbRed: 0.99, green: 0.96, blue: 0.93, alpha: 1)
        let warnBorder = NSColor(srgbRed: 0.90, green: 0.72, blue: 0.48, alpha: 1)

        @discardableResult
        func drawWrapped(_ text: String, x: CGFloat, y: CGFloat, width: CGFloat, font: NSFont, color: NSColor = ink, align: NSTextAlignment = .left) -> CGFloat {
            let p = NSMutableParagraphStyle(); p.alignment = align; p.lineSpacing = 2.5
            let attrs: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: color, .paragraphStyle: p]
            let measured = (text as NSString).boundingRect(with: CGSize(width: width, height: 400), options: [.usesLineFragmentOrigin, .usesFontLeading], attributes: attrs)
            let h = ceil(measured.height) + 2
            (text as NSString).draw(with: CGRect(x: x, y: y, width: width, height: h), options: [.usesLineFragmentOrigin, .usesFontLeading], attributes: attrs)
            return h
        }

        func fillCard(_ rect: CGRect, fill: NSColor, stroke: NSColor, radius: CGFloat = 11, dashed: Bool = false) {
            let path = NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius)
            fill.setFill(); path.fill()
            stroke.setStroke(); path.lineWidth = 1.1
            if dashed { path.setLineDash([5, 4], count: 2, phase: 0) }
            path.stroke()
        }

        let m: CGFloat = 44
        let w = page.width - m * 2

        // Header bar
        HeedMark.tile(pixels: 128).draw(in: CGRect(x: m, y: 36, width: 38, height: 38))
        drawWrapped("HEED  ·  Family Safety Card", x: m + 48, y: 36, width: w - 48, font: .systemFont(ofSize: 19, weight: .bold))
        drawWrapped("Pause. Look closer.  ·  Keep this card by your phone or on the fridge.", x: m + 48, y: 60, width: w - 48, font: .systemFont(ofSize: 10.5), color: muted)

        border.setStroke()
        let div = NSBezierPath(); div.move(to: NSPoint(x: m, y: 86)); div.line(to: NSPoint(x: m + w, y: 86)); div.lineWidth = 1; div.stroke()

        // 1. Family Code Word box
        let codeRect = CGRect(x: m, y: 100, width: w, height: 104)
        fillCard(codeRect, fill: softBg, stroke: accent.withAlphaComponent(0.45), dashed: true)
        drawWrapped("1. OUR FAMILY CODE WORD", x: m + 16, y: 112, width: w - 32, font: .systemFont(ofSize: 10.5, weight: .bold), color: accent)
        drawWrapped("Agree on a word in person. Write it below by hand — never text it or post it online. Change it after using it.", x: m + 16, y: 129, width: w - 32, font: .systemFont(ofSize: 10), color: muted)
        let writeLine = NSBezierPath()
        writeLine.move(to: NSPoint(x: m + 16, y: 180)); writeLine.line(to: NSPoint(x: m + w - 16, y: 180))
        border.setStroke(); writeLine.lineWidth = 1.2; writeLine.stroke()
        drawWrapped("Code word (write by hand):", x: m + 16, y: 184, width: 260, font: .systemFont(ofSize: 9), color: muted)

        // 2. Trusted Callback Numbers
        drawWrapped("2. TRUSTED CALLBACK NUMBERS (USE THESE, NEVER A NUMBER FROM A CALL OR TEXT)", x: m, y: 218, width: w, font: .systemFont(ofSize: 10, weight: .bold), color: accent)
        let labels = [
            "Family member / partner:",
            "Backup family / trusted friend:",
            "Bank (number on back of card):",
            "Credit card (number on back):",
            "Local police (non-emergency):",
            "IT / workplace / doctor:"
        ]
        let colW = (w - 14) / 2
        for (idx, label) in labels.enumerated() {
            let col = CGFloat(idx % 2)
            let row = CGFloat(idx / 2)
            let x = m + col * (colW + 14)
            let y = 238 + row * 50
            fillCard(CGRect(x: x, y: y, width: colW, height: 42), fill: .white, stroke: border, radius: 8)
            drawWrapped(label, x: x + 10, y: y + 6, width: colW - 20, font: .systemFont(ofSize: 9.5, weight: .semibold), color: muted)
        }

        // 3. Pause Before You Act
        let pauseRect = CGRect(x: m, y: 398, width: w, height: 122)
        fillCard(pauseRect, fill: warnBg, stroke: warnBorder)
        drawWrapped("3. IF SOMEONE RUSHES YOU FOR MONEY, CODES, OR REMOTE ACCESS", x: m + 16, y: 410, width: w - 32, font: .systemFont(ofSize: 10.5, weight: .bold), color: NSColor(srgbRed: 0.56, green: 0.31, blue: 0.04, alpha: 1))
        let steps = [
            "1. Pause and hang up. Real banks, family, and agencies never mind if you say “I’ll call you right back.”",
            "2. Go to the source. Call a saved number above, or type the company’s official website yourself.",
            "3. Never read back 6-digit codes, share passwords, or pay with gift cards, crypto, or wire transfers.",
            "4. Ask someone you trust first. People who care about you will be glad you checked."
        ]
        var sy: CGFloat = 430
        for s in steps {
            sy += drawWrapped(s, x: m + 16, y: sy, width: w - 32, font: .systemFont(ofSize: 10), color: ink) + 4
        }

        // 4. Already Clicked or Paid
        let afterRect = CGRect(x: m, y: 536, width: w, height: 176)
        fillCard(afterRect, fill: .white, stroke: border)
        drawWrapped("4. ALREADY CLICKED, PAID, OR SHARED A CODE? ACT CALMLY AND QUICKLY", x: m + 16, y: 548, width: w - 32, font: .systemFont(ofSize: 10.5, weight: .bold), color: accent)
        let afterSteps = [
            "• Sent money or gift cards: Call your bank right away using the number on your card. Keep receipts and messages.",
            "• Shared a password or code: Change it now on the real site (from a trusted device) and turn on two-step sign-in.",
            "• Let someone onto your computer: Disconnect from Wi-Fi/internet, stop the remote app, and run updates.",
            "• Report (US): reportfraud.ftc.gov  ·  Recovery: identitytheft.gov",
            "• Free guides & 2-min practice: stillsentry.com/learn/  ·  stillsentry.com/training/"
        ]
        var ay: CGFloat = 568
        for s in afterSteps {
            ay += drawWrapped(s, x: m + 16, y: ay, width: w - 32, font: .systemFont(ofSize: 10), color: ink) + 6
        }

        // Footer
        drawWrapped("Made with Heed by StillSentry (stillsentry.com)  ·  Nothing here was saved or sent. General tips, not legal or financial advice.",
                    x: m, y: 734, width: w, font: .systemFont(ofSize: 9), color: muted, align: .center)

        NSGraphicsContext.restoreGraphicsState()
        ctx.endPDFPage()
        ctx.closePDF()
        return data as Data
    }

    static func saveWithPanel(completion: @escaping (String?) -> Void) {
        guard let pdf = render() else { completion("Heed could not create the printable card."); return }
        let panel = NSSavePanel()
        panel.title = "Save Printable Family Safety Card"
        panel.nameFieldStringValue = "Family-Safety-Card.pdf"
        panel.allowedContentTypes = [.pdf]
        panel.canCreateDirectories = true
        if panel.runModal() == .OK, let url = panel.url {
            do {
                try pdf.write(to: url, options: .atomic)
                NSWorkspace.shared.open(url)
                completion("Saved " + url.lastPathComponent + " and opened it so you can print it. Heed saves nothing you write.")
            } catch {
                completion("Heed could not save the PDF there. Try saving to Desktop or Documents.")
            }
        } else {
            completion(nil)
        }
    }
}
