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

        func drawText(_ text: String, in rect: CGRect, font: NSFont, color: NSColor = ink, align: NSTextAlignment = .left) {
            let p = NSMutableParagraphStyle(); p.alignment = align; p.lineSpacing = 3
            let attrs: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: color, .paragraphStyle: p]
            (text as NSString).draw(in: rect, withAttributes: attrs)
        }

        func fillCard(_ rect: CGRect, fill: NSColor, stroke: NSColor, radius: CGFloat = 12, dashed: Bool = false) {
            let path = NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius)
            fill.setFill(); path.fill()
            stroke.setStroke(); path.lineWidth = 1.2
            if dashed { path.setLineDash([5, 4], count: 2, phase: 0) }
            path.stroke()
        }

        let m: CGFloat = 46
        let w = page.width - m * 2

        // Header bar
        let iconRect = CGRect(x: m, y: 40, width: 38, height: 38)
        HeedMark.tile(pixels: 128).draw(in: iconRect)
        drawText("HEED  ·  Family Safety Card", in: CGRect(x: m + 50, y: 40, width: w - 50, height: 26), font: .systemFont(ofSize: 20, weight: .bold))
        drawText("Pause. Look closer.  ·  Keep this card by your phone or on the fridge.", in: CGRect(x: m + 50, y: 64, width: w - 50, height: 18), font: .systemFont(ofSize: 11, weight: .regular), color: muted)

        // Divider
        border.setStroke()
        let div = NSBezierPath(); div.move(to: NSPoint(x: m, y: 92)); div.line(to: NSPoint(x: m + w, y: 92)); div.lineWidth = 1; div.stroke()

        // 1. Family Code Word box
        let codeRect = CGRect(x: m, y: 108, width: w, height: 102)
        fillCard(codeRect, fill: softBg, stroke: accent.withAlphaComponent(0.45), dashed: true)
        drawText("1. OUR FAMILY CODE WORD", in: CGRect(x: m + 16, y: 120, width: w - 32, height: 18), font: .systemFont(ofSize: 11, weight: .bold), color: accent)
        drawText("Agree on a word in person. Write it below by hand — never text it or post it online. Change it after using it.", in: CGRect(x: m + 16, y: 138, width: w - 32, height: 22), font: .systemFont(ofSize: 10.5), color: muted)
        let writeLine = NSBezierPath()
        writeLine.move(to: NSPoint(x: m + 16, y: 188)); writeLine.line(to: NSPoint(x: m + w - 16, y: 188))
        border.setStroke(); writeLine.lineWidth = 1.2; writeLine.stroke()
        drawText("Code word (write by hand):", in: CGRect(x: m + 16, y: 192, width: 220, height: 14), font: .systemFont(ofSize: 9.5), color: muted)

        // 2. Trusted Callback Numbers
        drawText("2. TRUSTED CALLBACK NUMBERS (USE THESE, NEVER A NUMBER FROM A CALL OR TEXT)", in: CGRect(x: m, y: 228, width: w, height: 18), font: .systemFont(ofSize: 11, weight: .bold), color: accent)
        let labels = [
            "Family member / partner:",
            "Backup family / trusted friend:",
            "Bank (number on back of card):",
            "Credit card (number on back):",
            "Local police (non-emergency):",
            "IT / workplace / doctor:"
        ]
        let colW = (w - 16) / 2
        for (idx, label) in labels.enumerated() {
            let col = CGFloat(idx % 2)
            let row = CGFloat(idx / 2)
            let x = m + col * (colW + 16)
            let y = 252 + row * 56
            fillCard(CGRect(x: x, y: y, width: colW, height: 46), fill: .white, stroke: border, radius: 8)
            drawText(label, in: CGRect(x: x + 10, y: y + 6, width: colW - 20, height: 16), font: .systemFont(ofSize: 10, weight: .semibold), color: muted)
        }

        // 3. Pause Before You Act
        let pauseRect = CGRect(x: m, y: 432, width: w, height: 122)
        fillCard(pauseRect, fill: warnBg, stroke: warnBorder)
        drawText("3. IF SOMEONE RUSHES YOU FOR MONEY, CODES, OR REMOTE ACCESS", in: CGRect(x: m + 16, y: 444, width: w - 32, height: 18), font: .systemFont(ofSize: 11, weight: .bold), color: NSColor(srgbRed: 0.56, green: 0.31, blue: 0.04, alpha: 1))
        let steps = [
            "1. Pause and hang up.  Real banks, family, and agencies never mind if you say “I’ll call you right back.”",
            "2. Go to the source.  Call the saved number above, or type the company’s official address yourself.",
            "3. Never read back 6-digit codes, share passwords, or pay with gift cards, crypto, or wire transfers.",
            "4. Ask someone you trust first.  People who care about you will be glad you checked."
        ]
        for (i, s) in steps.enumerated() {
            drawText(s, in: CGRect(x: m + 16, y: 466 + CGFloat(i) * 20, width: w - 32, height: 20), font: .systemFont(ofSize: 10.5), color: ink)
        }

        // 4. Already Clicked or Paid
        let afterRect = CGRect(x: m, y: 572, width: w, height: 146)
        fillCard(afterRect, fill: .white, stroke: border)
        drawText("4. ALREADY CLICKED, PAID, OR SHARED A CODE? ACT CALMLY AND QUICKLY", in: CGRect(x: m + 16, y: 584, width: w - 32, height: 18), font: .systemFont(ofSize: 11, weight: .bold), color: accent)
        let afterSteps = [
            "• Sent money or gift cards: Call your bank using the number on your card right away. Keep receipts and messages.",
            "• Shared a password or code: Change it now on the real site (from a trusted device) and turn on two-step sign-in.",
            "• Let someone onto your computer: Disconnect from Wi-Fi/internet, stop the remote app, and run updates.",
            "• Report it (US): reportfraud.ftc.gov  ·  Identity theft recovery: identitytheft.gov  ·  Free guides: stillsentry.com/learn/"
        ]
        for (i, s) in afterSteps.enumerated() {
            drawText(s, in: CGRect(x: m + 16, y: 606 + CGFloat(i) * 26, width: w - 32, height: 26), font: .systemFont(ofSize: 10.5), color: ink)
        }

        // Footer
        drawText("Made with Heed by StillSentry (stillsentry.com)  ·  Nothing here was saved or sent. General tips, not legal or financial advice.",
                 in: CGRect(x: m, y: 742, width: w, height: 20), font: .systemFont(ofSize: 9.5), color: muted, align: .center)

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
