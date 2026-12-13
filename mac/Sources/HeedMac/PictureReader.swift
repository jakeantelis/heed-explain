import Foundation
import AppKit
import Vision
import PDFKit

/// Reads a picture (or PDF) on this Mac with Apple's Vision and PDFKit frameworks: QR codes, words, and links.
/// Nothing leaves the Mac, nothing is saved, no scripts run, and no download or permission is needed.
enum PictureReader {
    struct Reading {
        var qr: String?
        var words: String
    }

    static func read(_ image: NSImage) -> Reading? {
        var rect = NSRect(origin: .zero, size: image.size)
        guard let cg = image.cgImage(forProposedRect: &rect, context: nil, hints: nil) else { return nil }
        let handler = VNImageRequestHandler(cgImage: cg, options: [:])

        let barcodes = VNDetectBarcodesRequest()
        barcodes.symbologies = [.qr]
        let text = VNRecognizeTextRequest()
        text.recognitionLevel = .accurate
        text.usesLanguageCorrection = true
        try? handler.perform([barcodes, text])

        let qr = (barcodes.results ?? []).compactMap { $0.payloadStringValue }.first
        let lines = (text.results ?? []).compactMap { $0.topCandidates(1).first?.string }
        return Reading(qr: qr.map { String($0.prefix(4000)) }, words: String(lines.joined(separator: "\n").prefix(6000)))
    }

    static func read(url: URL) -> Reading? {
        guard let image = NSImage(contentsOf: url) else { return nil }
        return read(image)
    }

    struct PDFReading {
        var text: String
        var pagesRead: Int
        var totalPages: Int
        var usedOCR: Bool
        var hasQR: Bool
    }

    /// Reads selectable text and clickable link targets from up to 10 pages of a PDF on this Mac, never opening it or running scripts.
    /// If the first page is a scanned image with almost no text (common in fake invoices), falls back to Apple Vision OCR + QR reading.
    static func readPDF(url: URL, maxPages: Int = 10, maxChars: Int = 50_000) -> PDFReading? {
        guard let doc = PDFDocument(url: url), doc.pageCount > 0 else { return nil }
        let count = min(doc.pageCount, maxPages)
        var chunks: [String] = []
        var links: [String] = []
        var seenLinks = Set<String>()
        var totalLen = 0
        for i in 0..<count {
            guard let page = doc.page(at: i) else { continue }
            if let s = page.string?.trimmingCharacters(in: .whitespacesAndNewlines), !s.isEmpty {
                let take = String(s.prefix(max(0, maxChars - totalLen)))
                if !take.isEmpty { chunks.append(take); totalLen += take.count }
            }
            for ann in page.annotations {
                let raw = ann.url?.absoluteString ?? (ann.action as? PDFActionURL)?.url?.absoluteString
                if let link = raw?.trimmingCharacters(in: .whitespacesAndNewlines), !link.isEmpty, !seenLinks.contains(link) {
                    seenLinks.insert(link)
                    links.append(link)
                }
            }
            if totalLen >= maxChars { break }
        }
        var combined = chunks.joined(separator: "\n")
        var usedOCR = false
        var hasQR = false
        // Scanned or image-only PDF: render page 1 (and page 2 if present) to an image and read words + QR with Vision.
        if combined.filter({ $0.isLetter || $0.isNumber }).count < 15 {
            var ocrParts: [String] = []
            for i in 0..<min(doc.pageCount, 2) {
                guard let page = doc.page(at: i) else { continue }
                let thumb = page.thumbnail(of: NSSize(width: 1400, height: 1800), for: .mediaBox)
                if let r = read(thumb) {
                    if let qr = r.qr, !seenLinks.contains(qr) { seenLinks.insert(qr); links.append(qr); hasQR = true }
                    if !r.words.isEmpty { ocrParts.append(r.words); usedOCR = true }
                }
            }
            if !ocrParts.isEmpty {
                let ocrText = ocrParts.joined(separator: "\n")
                combined = combined.isEmpty ? ocrText : combined + "\n" + ocrText
            }
        }
        let extraLinks = links.filter { !combined.contains($0) }
        if !extraLinks.isEmpty {
            combined = (combined.isEmpty ? "" : combined + "\n") + extraLinks.joined(separator: "\n")
        }
        let trimmed = String(combined.trimmingCharacters(in: .whitespacesAndNewlines).prefix(maxChars))
        return PDFReading(text: trimmed, pagesRead: count, totalPages: doc.pageCount, usedOCR: usedOCR, hasQR: hasQR)
    }
}
