import Foundation
import Speech
import AVFoundation

/// Writes down what the microphone hears, on this Mac, while it is being said, using Apple's on-device speech engine.
/// Nothing is recorded to disk and nothing is sent anywhere. The words only live in memory until you stop or clear.
/// It writes down WHAT IS SAID. It cannot tell whether a voice is real.
@available(macOS 26.0, *)
final class LiveListener: @unchecked Sendable {
    /// Called on the main thread with everything heard so far.
    var onText: ((String) -> Void)?

    private var analyzer: SpeechAnalyzer?
    private var transcriber: SpeechTranscriber?
    private var continuation: AsyncStream<AnalyzerInput>.Continuation?
    private var engine: AVAudioEngine?
    private var converter: AVAudioConverter?
    private var targetFormat: AVAudioFormat?
    private var resultsTask: Task<Void, Never>?
    private let lock = NSLock()
    private var finalText = ""
    private var volatileText = ""

    private func locked<T>(_ body: () -> T) -> T { lock.lock(); defer { lock.unlock() }; return body() }
    private func words() -> String { locked { (finalText + volatileText).trimmingCharacters(in: .whitespacesAndNewlines) } }
    private func hear(_ text: String, final: Bool) { locked { if final { finalText += text + " "; volatileText = "" } else { volatileText = text } } }

    private func publish() {
        let all = words()
        let callback = onText
        DispatchQueue.main.async { callback?(all) }
    }

    /// Gets Apple's engine ready (the first time, macOS may fetch its English speech data).
    private func prepare() async throws {
        let transcriber = SpeechTranscriber(locale: Locale(identifier: "en-US"), transcriptionOptions: [], reportingOptions: [.volatileResults], attributeOptions: [])
        if let request = try await AssetInventory.assetInstallationRequest(supporting: [transcriber]) { try await request.downloadAndInstall() }
        let analyzer = SpeechAnalyzer(modules: [transcriber])
        targetFormat = await SpeechAnalyzer.bestAvailableAudioFormat(compatibleWith: [transcriber])
        let (stream, continuation) = AsyncStream<AnalyzerInput>.makeStream()
        self.transcriber = transcriber; self.analyzer = analyzer; self.continuation = continuation
        resultsTask = Task { [weak self] in
            do {
                for try await result in transcriber.results {
                    guard let self = self else { return }
                    let text = String(result.text.characters)
                    self.hear(text, final: result.isFinal)
                    self.publish()
                }
            } catch {}
        }
        try await analyzer.start(inputSequence: stream)
    }

    /// Turns what the microphone (or a file) gives into the format Apple's engine wants, then hands it over.
    private func feed(_ buffer: AVAudioPCMBuffer) {
        guard let target = targetFormat, let continuation = continuation else { return }
        var out = buffer
        if buffer.format != target {
            if converter == nil || converter?.inputFormat != buffer.format { converter = AVAudioConverter(from: buffer.format, to: target) }
            guard let converter = converter else { return }
            let capacity = AVAudioFrameCount(Double(buffer.frameLength) * target.sampleRate / buffer.format.sampleRate) + 1024
            guard let converted = AVAudioPCMBuffer(pcmFormat: target, frameCapacity: capacity) else { return }
            var supplied = false
            var error: NSError?
            converter.convert(to: converted, error: &error) { _, status in
                if supplied { status.pointee = .noDataNow; return nil }
                supplied = true; status.pointee = .haveData; return buffer
            }
            if error != nil { return }
            out = converted
        }
        continuation.yield(AnalyzerInput(buffer: out))
    }

    /// Starts listening to the microphone. Only call this after you pressed the button and macOS allowed the microphone.
    func start() async throws {
        try await prepare()
        let engine = AVAudioEngine()
        let input = engine.inputNode
        let format = input.outputFormat(forBus: 0)
        input.installTap(onBus: 0, bufferSize: 4096, format: format) { [weak self] buffer, _ in self?.feed(buffer) }
        engine.prepare()
        try engine.start()
        self.engine = engine
    }

    /// Feeds a sound file through exactly the same path as the microphone (used by the self-test). Returns all the words.
    func transcribe(file url: URL) async throws -> String {
        try await prepare()
        let file = try AVAudioFile(forReading: url)
        let format = file.processingFormat
        while file.framePosition < file.length {
            guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 4096) else { break }
            try file.read(into: buffer, frameCount: 4096)
            feed(buffer)
        }
        await stop()
        return words()
    }

    /// Stops listening and lets the engine finish the last words.
    func stop() async {
        if let engine = engine { engine.inputNode.removeTap(onBus: 0); engine.stop() }
        engine = nil
        continuation?.finish()
        try? await analyzer?.finalizeAndFinishThroughEndOfInput()
        await resultsTask?.value
        continuation = nil
    }
}
