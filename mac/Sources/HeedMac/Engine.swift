import Foundation
import JavaScriptCore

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

/// Runs the shared Heed engine (the same JavaScript the web page uses) inside Apple's JavaScriptCore.
/// Nothing here opens a network connection, runs what you paste, or saves it.
final class Engine {
    private let context: JSContext

    init?() {
        guard let url = Bundle.main.url(forResource: "engine", withExtension: "js") ?? Bundle.module.url(forResource: "engine", withExtension: "js"),
              let source = try? String(contentsOf: url, encoding: .utf8),
              let context = JSContext() else { return nil }
        context.exceptionHandler = { _, error in NSLog("Heed engine error: %@", error?.toString() ?? "unknown") }
        context.evaluateScript(source)
        self.context = context
    }

    func familyPlan() -> String? {
        context.objectForKeyedSubscript("heedPlanText")?.call(withArguments: [])?.toString()
    }

    struct AfterHelp: Decodable {
        struct Group: Decodable, Identifiable { let when: String; let steps: [String]; var id: String { when } }
        struct Link: Decodable { let text: String; let href: String }
        let title: String, intro: String, groups: [Group], report: Link, elsewhere: String
    }
    func afterHelp() -> AfterHelp? {
        guard let json = context.objectForKeyedSubscript("heedAfterJSON")?.call(withArguments: [])?.toString(), let data = json.data(using: .utf8) else { return nil }
        return try? JSONDecoder().decode(AfterHelp.self, from: data)
    }

    func askNote(summary: String?) -> String? {
        context.objectForKeyedSubscript("heedAskText")?.call(withArguments: [summary ?? ""])?.toString()
    }

    func run(_ text: String) -> Outcome? {
        guard let fn = context.objectForKeyedSubscript("heedRunJSON"),
              let json = fn.call(withArguments: [text])?.toString(),
              let data = json.data(using: .utf8) else { return nil }
        return try? JSONDecoder().decode(Outcome.self, from: data)
    }
}
