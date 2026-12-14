import Foundation
import Speech
import AVFoundation
import ScreenCaptureKit
import CoreMedia

/// Common interface for Apple's on-device speech engines (SpeechAnalyzer on macOS 26+, SFSpeechRecognizer on macOS 13–25).
protocol SpeechListener: AnyObject {
    var onText: ((String) -> Void)? { get set }
    var onLevel: ((Float) -> Void)? { get set }
    var onStopped: (() -> Void)? { get set }
    func start() async throws
    func startCallAudio() async throws
    func transcribe(file url: URL) async throws -> String
    func stop() async
}

enum SpeechError: Error {
    case permissionDenied
    case onDeviceUnavailable
    case noDisplay
}

enum SpeechEngine {
    static let localeOptions: [(id: String, name: String)] = [
        ("en-US", "English (US)"),
        ("en-GB", "English (UK)"),
        ("es-ES", "Spanish (Spain)"),
        ("es-MX", "Spanish (Mexico)"),
        ("fr-FR", "French"),
        ("de-DE", "German")
    ]
    static var supportsOnDevice: Bool {
        if #available(macOS 26.0, *) { return true }
        return SFSpeechRecognizer(locale: Locale(identifier: "en-US"))?.supportsOnDeviceRecognition == true
    }
    static func make(localeId: String = "en-US") -> any SpeechListener {
        let loc = Locale(identifier: localeId.isEmpty ? "en-US" : localeId)
        if #available(macOS 26.0, *) { return LiveListener(locale: loc) }
        return LegacyListener(locale: loc)
    }
    /// Computes a normalized 0...1 perceptual audio level from an AVAudioPCMBuffer (for the live mic meter).
    static func audioLevel(from buffer: AVAudioPCMBuffer) -> Float {
        let frames = Int(buffer.frameLength)
        guard frames > 0 else { return 0 }
        let stride = max(1, frames / 256)
        var sumSq: Double = 0
        var count = 0
        if let floats = buffer.floatChannelData?[0] {
            var i = 0
            while i < frames {
                let s = Double(floats[i])
                sumSq += s * s
                count += 1
                i += stride
            }
        } else if let ints = buffer.int16ChannelData?[0] {
            var i = 0
            while i < frames {
                let s = Double(ints[i]) / 32768.0
                sumSq += s * s
                count += 1
                i += stride
            }
        }
        guard count > 0 else { return 0 }
        let rms = sqrt(sumSq / Double(count))
        let db = 20.0 * log10(max(rms, 1e-6))
        let norm = (db + 55.0) / 47.0
        return Float(min(max(norm, 0), 1))
    }
}

/// Writes down what the microphone hears, on this Mac, while it is being said, using Apple's on-device speech engine.
/// Nothing is recorded to disk and nothing is sent anywhere. The words only live in memory until you stop or clear.
/// It writes down WHAT IS SAID. It cannot tell whether a voice is real.
@available(macOS 26.0, *)
final class LiveListener: SpeechListener, @unchecked Sendable {
    private let locale: Locale
    init(locale: Locale = Locale(identifier: "en-US")) { self.locale = locale }
    /// Called on the main thread with everything heard so far.
    var onText: ((String) -> Void)?
    /// Called on the main thread (~20 Hz) with normalized 0...1 live audio level.
    var onLevel: ((Float) -> Void)?
    private var lastLevelAt: CFAbsoluteTime = 0

    private func reportLevel(_ buffer: AVAudioPCMBuffer) {
        let now = CFAbsoluteTimeGetCurrent()
        let shouldEmit: Bool = locked {
            if now - lastLevelAt < 0.05 { return false }
            lastLevelAt = now; return true
        }
        guard shouldEmit else { return }
        let level = SpeechEngine.audioLevel(from: buffer)
        let cb = onLevel
        DispatchQueue.main.async { cb?(level) }
    }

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
    private var cancelled = false
    /// Cap file transcription at 5 minutes (same as the web page), so a long video file never stalls the app.
    static let maxFileSeconds: Double = 300

    private func locked<T>(_ body: () -> T) -> T { lock.lock(); defer { lock.unlock() }; return body() }
    private func isCancelled() -> Bool { locked { cancelled } }
    private func words() -> String { locked { (finalText + volatileText).trimmingCharacters(in: .whitespacesAndNewlines) } }
    private func hear(_ text: String, final: Bool) { locked { if final { finalText += text + " "; volatileText = "" } else { volatileText = text } } }

    private func publish() {
        let all = words()
        let callback = onText
        DispatchQueue.main.async { callback?(all) }
    }

    /// Gets Apple's engine ready (the first time, macOS may fetch its English speech data).
    private func prepare() async throws {
        if isCancelled() { throw CancellationError() }
        let transcriber = SpeechTranscriber(locale: locale, transcriptionOptions: [], reportingOptions: [.volatileResults], attributeOptions: [])
        if let request = try await AssetInventory.assetInstallationRequest(supporting: [transcriber]) { try await request.downloadAndInstall() }
        if isCancelled() { throw CancellationError() }
        let analyzer = SpeechAnalyzer(modules: [transcriber])
        targetFormat = await SpeechAnalyzer.bestAvailableAudioFormat(compatibleWith: [transcriber])
        if isCancelled() { throw CancellationError() }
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
        if isCancelled() { await stop(); throw CancellationError() }
    }

    /// Turns what the microphone (or a file) gives into the format Apple's engine wants, then hands it over.
    private func feed(_ buffer: AVAudioPCMBuffer, emitLevel: Bool = false) {
        if emitLevel { reportLevel(buffer) }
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
        do {
            try await prepare()
            let engine = AVAudioEngine()
            let input = engine.inputNode
            let format = input.outputFormat(forBus: 0)
            input.installTap(onBus: 0, bufferSize: 4096, format: format) { [weak self] buffer, _ in self?.feed(buffer, emitLevel: true) }
            engine.prepare()
            if isCancelled() { input.removeTap(onBus: 0); await stop(); throw CancellationError() }
            try engine.start()
            self.engine = engine
            if isCancelled() { await stop(); throw CancellationError() }
        } catch {
            await stop()
            throw error
        }
    }

    /// Feeds a sound file through exactly the same path as the microphone (used by the self-test). Returns all the words.
    func transcribe(file url: URL) async throws -> String {
        do {
            let file = try AVAudioFile(forReading: url)
            try await prepare()
            let format = file.processingFormat
            let maxFrames = AVAudioFramePosition(format.sampleRate * Self.maxFileSeconds)
            let limit = min(file.length, maxFrames > 0 ? maxFrames : file.length)
            while file.framePosition < limit && !isCancelled() {
                guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 4096) else { break }
                try file.read(into: buffer, frameCount: 4096)
                if buffer.frameLength == 0 { break }
                feed(buffer)
            }
            await stop()
            return words()
        } catch {
            await stop()
            throw error
        }
    }

    private var callStream: SCStream?
    private var callOutput: CallAudioOutput?
    /// Called if macOS stops the sound capture itself, so Heed never keeps saying it is listening when it is not.
    var onStopped: (() -> Void)?

    /// Writes down the sound that plays on this Mac (for example the other person on a call). It does not use the microphone.
    /// Needs Screen Recording permission. The sound is turned into words in memory and is never saved or sent.
    func startCallAudio() async throws {
        do {
            try await prepare()
            let content = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: false)
            if isCancelled() { await stop(); throw CancellationError() }
            guard let display = content.displays.first else { throw NSError(domain: "Heed", code: 1, userInfo: [NSLocalizedDescriptionKey: "No display"]) }
            let config = SCStreamConfiguration()
            config.capturesAudio = true
            config.excludesCurrentProcessAudio = true
            config.sampleRate = 48000; config.channelCount = 2
            config.width = 2; config.height = 2
            config.minimumFrameInterval = CMTime(value: 1, timescale: 1)
            let output = CallAudioOutput({ [weak self] buffer in self?.feed(buffer, emitLevel: true) }, stopped: { [weak self] in self?.onStopped?() })
            let stream = SCStream(filter: SCContentFilter(display: display, excludingApplications: [], exceptingWindows: []), configuration: config, delegate: output)
            try stream.addStreamOutput(output, type: .audio, sampleHandlerQueue: DispatchQueue(label: "heed.call-audio"))
            try stream.addStreamOutput(output, type: .screen, sampleHandlerQueue: DispatchQueue(label: "heed.call-audio.idle"))
            if isCancelled() { await stop(); throw CancellationError() }
            try await stream.startCapture()
            callStream = stream; callOutput = output
            if isCancelled() { await stop(); throw CancellationError() }
        } catch {
            await stop()
            throw error
        }
    }

    /// Stops listening and lets the engine finish the last words.
    func stop() async {
        locked { cancelled = true }
        if let engine = engine { engine.inputNode.removeTap(onBus: 0); engine.stop() }
        engine = nil
        if let stream = callStream { try? await stream.stopCapture(); callStream = nil; callOutput = nil }
        let cb = onLevel
        DispatchQueue.main.async { cb?(0) }
        continuation?.finish()
        try? await analyzer?.finalizeAndFinishThroughEndOfInput()
        await resultsTask?.value
        continuation = nil; analyzer = nil; transcriber = nil; resultsTask = nil
    }
}

/// On-device speech fallback for macOS 13–25 using Apple's SFSpeechRecognizer with requiresOnDeviceRecognition = true.
/// Never sends audio off this Mac; if on-device recognition is unavailable, fails cleanly rather than using the cloud.
final class LegacyListener: SpeechListener, @unchecked Sendable {
    private let locale: Locale
    init(locale: Locale = Locale(identifier: "en-US")) { self.locale = locale }
    var onText: ((String) -> Void)?
    var onLevel: ((Float) -> Void)?
    var onStopped: (() -> Void)?
    private var lastLevelAt: CFAbsoluteTime = 0

    private func reportLevel(_ buffer: AVAudioPCMBuffer) {
        let now = CFAbsoluteTimeGetCurrent()
        let shouldEmit: Bool = locked {
            if now - lastLevelAt < 0.05 { return false }
            lastLevelAt = now; return true
        }
        guard shouldEmit else { return }
        let level = SpeechEngine.audioLevel(from: buffer)
        let cb = onLevel
        DispatchQueue.main.async { cb?(level) }
    }

    private var recognizer: SFSpeechRecognizer?
    private var request: SFSpeechAudioBufferRecognitionRequest?
    private var task: SFSpeechRecognitionTask?
    private var engine: AVAudioEngine?
    private var callStream: SCStream?
    private var callOutput: CallAudioOutput?
    private let lock = NSLock()
    private var latestText = ""
    private var cancelled = false
    static let maxFileSeconds: Double = 300

    private func locked<T>(_ body: () -> T) -> T { lock.lock(); defer { lock.unlock() }; return body() }
    private func isCancelled() -> Bool { locked { cancelled } }

    private static func authorizeSpeech() async -> Bool {
        let current = SFSpeechRecognizer.authorizationStatus()
        if current == .authorized { return true }
        if current == .denied || current == .restricted { return false }
        return await withCheckedContinuation { cont in
            SFSpeechRecognizer.requestAuthorization { status in cont.resume(returning: status == .authorized) }
        }
    }

    private func prepare() async throws -> (SFSpeechRecognizer, SFSpeechAudioBufferRecognitionRequest) {
        if isCancelled() { throw CancellationError() }
        guard await Self.authorizeSpeech() else { throw SpeechError.permissionDenied }
        if isCancelled() { throw CancellationError() }
        guard let rec = SFSpeechRecognizer(locale: locale) ?? SFSpeechRecognizer(locale: Locale(identifier: "en-US")), rec.supportsOnDeviceRecognition else {
            throw SpeechError.onDeviceUnavailable
        }
        let req = SFSpeechAudioBufferRecognitionRequest()
        req.requiresOnDeviceRecognition = true
        req.shouldReportPartialResults = true
        self.recognizer = rec
        self.request = req
        return (rec, req)
    }

    private func beginTask(recognizer: SFSpeechRecognizer, request: SFSpeechAudioBufferRecognitionRequest) {
        task = recognizer.recognitionTask(with: request) { [weak self] result, _ in
            guard let self = self, let result = result else { return }
            let words = result.bestTranscription.formattedString.trimmingCharacters(in: .whitespacesAndNewlines)
            self.locked { self.latestText = words }
            let callback = self.onText
            DispatchQueue.main.async { callback?(words) }
        }
    }

    func start() async throws {
        do {
            let (rec, req) = try await prepare()
            beginTask(recognizer: rec, request: req)
            let engine = AVAudioEngine()
            let input = engine.inputNode
            let format = input.outputFormat(forBus: 0)
            input.installTap(onBus: 0, bufferSize: 4096, format: format) { [weak self, weak req] buffer, _ in
                self?.reportLevel(buffer)
                req?.append(buffer)
            }
            engine.prepare()
            if isCancelled() { input.removeTap(onBus: 0); await stop(); throw CancellationError() }
            try engine.start()
            self.engine = engine
            if isCancelled() { await stop(); throw CancellationError() }
        } catch {
            await stop()
            throw error
        }
    }

    func startCallAudio() async throws {
        do {
            let (rec, req) = try await prepare()
            beginTask(recognizer: rec, request: req)
            let content = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: false)
            if isCancelled() { await stop(); throw CancellationError() }
            guard let display = content.displays.first else { throw SpeechError.noDisplay }
            let config = SCStreamConfiguration()
            config.capturesAudio = true
            config.excludesCurrentProcessAudio = true
            config.sampleRate = 48000; config.channelCount = 2
            config.width = 2; config.height = 2
            config.minimumFrameInterval = CMTime(value: 1, timescale: 1)
            let output = CallAudioOutput({ [weak self, weak req] buffer in
                self?.reportLevel(buffer)
                req?.append(buffer)
            }, stopped: { [weak self] in self?.onStopped?() })
            let stream = SCStream(filter: SCContentFilter(display: display, excludingApplications: [], exceptingWindows: []), configuration: config, delegate: output)
            try stream.addStreamOutput(output, type: .audio, sampleHandlerQueue: DispatchQueue(label: "heed.call-audio"))
            try stream.addStreamOutput(output, type: .screen, sampleHandlerQueue: DispatchQueue(label: "heed.call-audio.idle"))
            if isCancelled() { await stop(); throw CancellationError() }
            try await stream.startCapture()
            callStream = stream; callOutput = output
            if isCancelled() { await stop(); throw CancellationError() }
        } catch {
            await stop()
            throw error
        }
    }

    func transcribe(file url: URL) async throws -> String {
        do {
            let file = try AVAudioFile(forReading: url)
            let (rec, req) = try await prepare()
            let format = file.processingFormat
            let maxFrames = AVAudioFramePosition(format.sampleRate * Self.maxFileSeconds)
            let limit = min(file.length, maxFrames > 0 ? maxFrames : file.length)
            let heard: String = try await withCheckedThrowingContinuation { cont in
                var done = false
                let finish: (Result<String, Error>) -> Void = { [weak self] outcome in
                    guard let self = self else { return }
                    let shouldResume = self.locked {
                        if done { return false }
                        done = true; return true
                    }
                    if shouldResume { cont.resume(with: outcome) }
                }
                self.task = rec.recognitionTask(with: req) { [weak self] result, error in
                    if let result = result {
                        let words = result.bestTranscription.formattedString.trimmingCharacters(in: .whitespacesAndNewlines)
                        self?.locked { self?.latestText = words }
                        if result.isFinal { finish(.success(words)) }
                    } else if let error = error {
                        let soFar = self?.locked { self?.latestText ?? "" } ?? ""
                        finish(soFar.isEmpty ? .failure(error) : .success(soFar))
                    }
                }
                do {
                    while file.framePosition < limit && !self.isCancelled() {
                        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 4096) else { break }
                        try file.read(into: buffer, frameCount: 4096)
                        if buffer.frameLength == 0 { break }
                        req.append(buffer)
                    }
                    req.endAudio()
                } catch {
                    req.endAudio()
                    finish(.failure(error))
                }
            }
            await stop()
            return heard
        } catch {
            await stop()
            throw error
        }
    }

    func stop() async {
        locked { cancelled = true }
        if let engine = engine { engine.inputNode.removeTap(onBus: 0); engine.stop() }
        engine = nil
        if let stream = callStream { try? await stream.stopCapture(); callStream = nil; callOutput = nil }
        let cb = onLevel
        DispatchQueue.main.async { cb?(0) }
        request?.endAudio()
        task?.finish()
        request = nil; task = nil; recognizer = nil
    }
}

/// Receives the Mac's sound from ScreenCaptureKit and hands it on as ordinary audio buffers.
final class CallAudioOutput: NSObject, SCStreamOutput, SCStreamDelegate {
    private let handler: (AVAudioPCMBuffer) -> Void
    private let stopped: () -> Void
    init(_ handler: @escaping (AVAudioPCMBuffer) -> Void, stopped: @escaping () -> Void) { self.handler = handler; self.stopped = stopped }
    func stream(_ stream: SCStream, didStopWithError error: Error) { stopped() }
    func stream(_ stream: SCStream, didOutputSampleBuffer sampleBuffer: CMSampleBuffer, of type: SCStreamOutputType) {
        guard type == .audio, sampleBuffer.isValid, let fd = CMSampleBufferGetFormatDescription(sampleBuffer),
              let asbd = CMAudioFormatDescriptionGetStreamBasicDescription(fd) else { return }
        var desc = asbd.pointee
        guard let format = AVAudioFormat(streamDescription: &desc) else { return }
        let frames = AVAudioFrameCount(CMSampleBufferGetNumSamples(sampleBuffer))
        guard frames > 0, let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frames) else { return }
        buffer.frameLength = frames
        guard CMSampleBufferCopyPCMDataIntoAudioBufferList(sampleBuffer, at: 0, frameCount: Int32(frames), into: buffer.mutableAudioBufferList) == noErr else { return }
        handler(buffer)
    }
}
