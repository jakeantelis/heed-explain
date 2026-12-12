import Foundation
import AppKit
import Vision

/// Reads a picture on this Mac with Apple's Vision framework: first a QR code, then the words in it.
/// Nothing leaves the Mac, nothing is saved, and no download or permission is needed.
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
}
