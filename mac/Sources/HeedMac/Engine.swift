import Foundation
import JavaScriptCore
import os

struct Block: Decodable, Identifiable {
    let title: String
    let body: String
    let learn: String?
    let phrases: [String]?
    init(title: String, body: String, learn: String? = nil, phrases: [String]? = nil) { self.title = title; self.body = body; self.learn = learn; self.phrases = phrases }
    var id: String { title + body }
}

struct Outcome: Decodable {
    let empty: Bool
    let mode: String
    let headline: String?
    let blocks: [Block]?
    let limits: String?
    let summary: String?
}

/// What the shared zip lister found: the names' details and the notes about them.
struct ZipOutcome: Decodable {
    let headline: String
    let flagged: Int
    let facts: [[String]]
    let notes: [String]
    let limits: String
}

/// Runs the shared Heed engine (the same JavaScript the web page uses) inside Apple's JavaScriptCore.
/// Nothing here opens a network connection, runs what you paste, or saves it.
final class Engine {
    private static let log = Logger(subsystem: "com.stillsentry.heed", category: "engine")
    private let context: JSContext
    private let lock = NSRecursiveLock()

    init?() {
        guard let url = Bundle.main.url(forResource: "engine", withExtension: "js") ?? Bundle.module.url(forResource: "engine", withExtension: "js"),
              let source = try? String(contentsOf: url, encoding: .utf8),
              let context = JSContext() else { return nil }
        context.exceptionHandler = { _, error in
            let msg = error?.toString() ?? "unknown"
            Self.log.error("Heed engine error: \(msg, privacy: .private)")
        }
        context.evaluateScript(source)
        self.context = context
    }

    private func locked<T>(_ body: () -> T) -> T { lock.lock(); defer { lock.unlock() }; return body() }

    func familyPlan() -> String? {
        locked { context.objectForKeyedSubscript("heedPlanText")?.call(withArguments: [])?.toString() }
    }

    struct AfterHelp: Decodable {
        struct Group: Decodable, Identifiable { let when: String; let steps: [String]; var id: String { when } }
        struct Link: Decodable { let text: String; let href: String }
        let title: String, intro: String, groups: [Group], report: Link, elsewhere: String
    }
    func afterHelp() -> AfterHelp? {
        locked {
            guard let json = context.objectForKeyedSubscript("heedAfterJSON")?.call(withArguments: [])?.toString(), let data = json.data(using: .utf8) else { return nil }
            return try? JSONDecoder().decode(AfterHelp.self, from: data)
        }
    }

    func askNote(summary: String?) -> String? {
        locked { context.objectForKeyedSubscript("heedAskText")?.call(withArguments: [summary ?? ""])?.toString() }
    }

    /// Lists the names inside a zip from the end of the file. Nothing is unpacked.
    func zip(tail: Data, size: Int) -> ZipOutcome? {
        locked {
            guard let text = String(data: tail, encoding: .isoLatin1),
                  let json = context.objectForKeyedSubscript("heedZipJSON")?.call(withArguments: [text, size])?.toString(),
                  let data = json.data(using: .utf8) else { return nil }
            return try? JSONDecoder().decode(ZipOutcome.self, from: data)
        }
    }

    /// Only a yes or no, for the opt-in copied-text nudge.
    func nudge(_ text: String) -> Bool {
        locked { context.objectForKeyedSubscript("heedNudge")?.call(withArguments: [text])?.toBool() ?? false }
    }

    func run(_ text: String, forced: String? = nil) -> Outcome? {
        locked {
            guard let fn = context.objectForKeyedSubscript("heedRunJSON"),
                  let json = fn.call(withArguments: forced != nil ? [text, forced!] : [text])?.toString(),
                  let data = json.data(using: .utf8) else { return nil }
            return try? JSONDecoder().decode(Outcome.self, from: data)
        }
    }
}
