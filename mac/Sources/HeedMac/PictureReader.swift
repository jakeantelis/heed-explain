import Foundation
import AppKit
import ImageIO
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

    /// Decodes an image file downsampled to at most `maxPixelSize` on its longest edge so a compressed decompression-bomb PNG/JPEG cannot exhaust RAM.
    /// Reads through FileInspector.safeReadData (O_NOFOLLOW | O_NONBLOCK + regular-file check) so symlinks, FIFOs, and device nodes can never hang or be followed.
    static func boundedImage(url: URL, maxPixelSize: Int = 4096) -> NSImage? {
        guard let data = FileInspector.safeReadData(url: url, limit: 50 * 1024 * 1024), !data.isEmpty,
              let src = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        let opts: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: false,
            kCGImageSourceThumbnailMaxPixelSize: maxPixelSize,
        ]
        guard let cg = CGImageSourceCreateThumbnailAtIndex(src, 0, opts as CFDictionary) else { return nil }
        return NSImage(cgImage: cg, size: NSSize(width: cg.width, height: cg.height))
    }

    static func read(url: URL) -> Reading? {
        guard let image = boundedImage(url: url) else { return nil }
        return read(image)
    }

    struct PDFReading {
        var text: String
        var pagesRead: Int
        var totalPages: Int
        var usedOCR: Bool
        var hasQR: Bool
        var isLocked: Bool = false
    }

    /// Reads selectable text and clickable link targets from up to 10 pages of a PDF on this Mac, never opening it or running scripts.
    /// Flags password-locked PDFs immediately. If a page is a scanned image with almost no text, falls back to Apple Vision OCR + QR reading.
    static func readPDF(url: URL, maxPages: Int = 10, maxChars: Int = 50_000) -> PDFReading? {
        guard let data = FileInspector.safeReadData(url: url, limit: 50 * 1024 * 1024), !data.isEmpty,
              let doc = PDFDocument(data: data), doc.pageCount > 0 else { return nil }
        if doc.isLocked {
            return PDFReading(text: "", pagesRead: 0, totalPages: doc.pageCount, usedOCR: false, hasQR: false, isLocked: true)
        }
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

    struct PhotoDetails {
        var hasGPS: Bool
        var software: String?
        var camera: String?
        var taken: String?
        var dimensions: String?
        var hasAny: Bool { hasGPS || software != nil || camera != nil || taken != nil || dimensions != nil }
    }

    private static func cleanMeta(_ raw: Any?, max: Int = 80) -> String? {
        guard let s = raw as? String else { return nil }
        let scalars = s.unicodeScalars.filter { $0.properties.generalCategory != .control && !(0x202A...0x202E).contains($0.value) && !(0x2066...0x2069).contains($0.value) }
        let trimmed = String(String.UnicodeScalarView(scalars)).trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : String(trimmed.prefix(max))
    }

    /// Reads EXIF, GPS, and software metadata from a picture file on this Mac using Apple's ImageIO.
    static func readPhotoDetails(url: URL) -> PhotoDetails? {
        guard let data = FileInspector.safeReadData(url: url, limit: 50 * 1024 * 1024), !data.isEmpty,
              let src = CGImageSourceCreateWithData(data as CFData, nil),
              let props = CGImageSourceCopyPropertiesAtIndex(src, 0, nil) as? [String: Any] else { return nil }
        let gps = props[kCGImagePropertyGPSDictionary as String] as? [String: Any]
        let hasGPS = (gps?[kCGImagePropertyGPSLatitude as String] != nil && gps?[kCGImagePropertyGPSLongitude as String] != nil)
        let tiff = props[kCGImagePropertyTIFFDictionary as String] as? [String: Any]
        let exif = props[kCGImagePropertyExifDictionary as String] as? [String: Any]
        let software = cleanMeta(tiff?[kCGImagePropertyTIFFSoftware as String])
        let make = cleanMeta(tiff?[kCGImagePropertyTIFFMake as String], max: 40)
        let model = cleanMeta(tiff?[kCGImagePropertyTIFFModel as String], max: 50)
        let camera: String?
        if let m = model, let mk = make { camera = m.lowercased().hasPrefix(mk.lowercased()) ? m : "\(mk) \(m)" }
        else { camera = model ?? make }
        let taken = cleanMeta(exif?[kCGImagePropertyExifDateTimeOriginal as String] ?? tiff?[kCGImagePropertyTIFFDateTime as String], max: 40)
        let dims: String?
        if let w = props[kCGImagePropertyPixelWidth as String] as? Int, let h = props[kCGImagePropertyPixelHeight as String] as? Int, w > 0, h > 0 { dims = "\(w) × \(h)" }
        else { dims = nil }
        return PhotoDetails(hasGPS: hasGPS, software: software, camera: camera, taken: taken, dimensions: dims)
    }

    /// Plain-words metadata outcome when a picture has no readable words or QR code (matches Heed's web photo check).
    static func photoOutcome(_ d: PhotoDetails, fileName: String) -> Outcome {
        var blocks: [Block] = []
        var lines: [String] = []
        if d.hasGPS {
            let b = Block(title: "Location stored in this picture", body: "This picture carries GPS coordinates showing where it was taken. If you plan to share it with someone you don’t fully know, strip location data first — or if someone sent it to you, remember location tags can also be edited or faked.")
            blocks.append(b); lines.append(b.title + ": " + b.body)
        }
        if let sw = d.software {
            let b = Block(title: "Editing or creation software", body: "The file lists “" + sw + "” as the software that saved or edited it. That can be an ordinary phone update or photo editor, and software tags can be edited or stripped.")
            blocks.append(b); lines.append(b.title + ": " + b.body)
        }
        var facts: [String] = []
        if let c = d.camera { facts.append("Camera: " + c) }
        if let t = d.taken { facts.append("Date recorded: " + t) }
        if let dim = d.dimensions { facts.append("Size: " + dim) }
        if !facts.isEmpty {
            let b = Block(title: "Stored picture details", body: facts.joined(separator: " · ") + ". Camera details can be stripped by messaging apps or edited, so missing or present details do not prove a picture is real or computer-made.")
            blocks.append(b); lines.append(b.title + ": " + b.body)
        }
        if blocks.isEmpty {
            blocks.append(Block(title: "No hidden details found", body: "Heed found no readable words, QR code, GPS location, or camera details in this picture. Most messaging apps strip camera details automatically, so an empty result proves nothing either way."))
        }
        let headline = d.hasGPS ? "This picture carries location data" : "Inside this picture (no words or QR code found)"
        let limits = "Heed describes details stored inside the picture file. It cannot tell whether a picture is real or computer-made."
        let summary = "Heed looked at " + FileInspector.clean(fileName) + ":\n" + lines.map { "- " + $0 }.joined(separator: "\n") + "\n(" + headline + " " + limits + ")"
        return Outcome(empty: false, mode: "file", headline: headline, blocks: blocks, limits: limits, summary: lines.isEmpty ? nil : summary)
    }
}
