import Foundation

/// Optional, off-by-default public RDAP domain-age lookup ("How old is this site?").
/// Only runs when the user explicitly turns on the setting AND clicks the button for a link.
/// Never sends cookies, never queries private/local hosts, and never makes a verdict.
struct DomainAgeChecker {
    private static let blockedSuffixes = [".local", ".localhost", ".internal", ".home", ".lan", ".corp", ".arpa", ".invalid", ".example", ".test"]

    static func publicDomain(from url: URL) -> String? {
        let normalized = Model.normalizedWebURL(url)
        guard let scheme = normalized.scheme?.lowercased(), scheme == "http" || scheme == "https",
              var host = normalized.host?.lowercased().trimmingCharacters(in: CharacterSet(charactersIn: ".")),
              !RedirectTracer.hasUnsafeHostChars(host) else { return nil }
        if host.hasPrefix("www.") { host = String(host.dropFirst(4)) }
        guard host.contains("."), !host.contains(":"), host.range(of: #"^\d+(\.\d+){3}$"#, options: .regularExpression) == nil else { return nil }
        if host == "localhost" || blockedSuffixes.contains(where: { host.hasSuffix($0) }) { return nil }
        guard host.range(of: #"^[a-z0-9.-]{3,253}$"#, options: .regularExpression) != nil else { return nil }
        let parts = host.split(separator: ".")
        guard parts.count >= 2 else { return nil }
        // Keep common two-part public suffixes (co.uk, com.au, org.uk, etc.) intact.
        let last2 = parts.suffix(2).joined(separator: ".")
        let twoPart = Set(["co.uk", "org.uk", "ac.uk", "gov.uk", "com.au", "net.au", "org.au", "co.nz", "co.jp", "com.br", "com.mx", "co.in"])
        if parts.count >= 3 && twoPart.contains(last2) {
            return parts.suffix(3).joined(separator: ".")
        }
        return last2
    }

    static func parseRDAP(data: Data, domain: String, now: Date = Date()) -> String? {
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let events = json["events"] as? [[String: Any]] else { return nil }
        let reg = events.first { (($0["eventAction"] as? String) ?? "").lowercased() == "registration" }
        guard let rawDate = reg?["eventDate"] as? String else { return nil }
        let f1 = ISO8601DateFormatter(); f1.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        let f2 = ISO8601DateFormatter(); f2.formatOptions = [.withInternetDateTime]
        let f3 = DateFormatter(); f3.locale = Locale(identifier: "en_US_POSIX"); f3.timeZone = TimeZone(secondsFromGMT: 0); f3.dateFormat = "yyyy-MM-dd"
        guard let date = f1.date(from: rawDate) ?? f2.date(from: rawDate) ?? f3.date(from: String(rawDate.prefix(10))) else { return nil }
        let dayFmt = DateFormatter(); dayFmt.locale = Locale(identifier: "en_US_POSIX"); dayFmt.timeZone = TimeZone(secondsFromGMT: 0); dayFmt.dateFormat = "yyyy-MM-dd"
        let dateStr = dayFmt.string(from: date)
        let days = max(0, Int(now.timeIntervalSince(date) / 86_400))
        if days < 30 {
            let age = days == 0 ? "today" : (days == 1 ? "1 day ago" : "\(days) days ago")
            return "\(domain) was registered \(age) (\(dateStr)). Brand-new sites are often used for short-lived look-alike pages. Verify on an official site you already know."
        }
        if days < 180 {
            let months = max(1, days / 30)
            return "\(domain) was registered about \(months) \(months == 1 ? "month" : "months") ago (\(dateStr)). Relatively new — check the real company on a site you already know."
        }
        let years = max(1, days / 365)
        return "\(domain) was registered on \(dateStr) (about \(years) \(years == 1 ? "year" : "years") ago). Older sites can still be taken over, so age alone never proves a site is genuine."
    }

    func lookup(url: URL) async -> String {
        guard let domain = Self.publicDomain(from: url),
              let endpoint = URL(string: "https://rdap.org/domain/" + domain) else {
            return "Heed cannot check registration age for a local, example, or bare-number address."
        }
        let maxBytes = 256 * 1024
        var current = endpoint
        for _ in 0..<6 {
            guard current.scheme?.lowercased() == "https",
                  (current.port ?? 443) == 443,
                  let host = current.host else {
                return "Heed could not reach the public RDAP registry right now. Nothing about your message was sent."
            }
            guard case .ok(let ips) = RedirectTracer.resolvePublicAddresses(host) else {
                return "Heed could not reach the public RDAP registry right now. Nothing about your message was sent."
            }
            var resp: RedirectTracer.PinnedHTTPResponse?
            for ip in ips.prefix(2) {
                resp = await RedirectTracer.pinnedRequest(
                    url: current,
                    ip: ip,
                    headers: [
                        ("Accept", "application/rdap+json, application/json"),
                        ("User-Agent", "Heed/0.1 (on-demand RDAP lookup)")
                    ],
                    readBody: true,
                    maxBodyBytes: maxBytes,
                    timeout: 8,
                    allowedPorts: [443]
                )
                if resp != nil { break }
            }
            guard let http = resp else {
                return "Heed could not reach the public RDAP registry right now. Nothing about your message was sent."
            }
            if (300..<400).contains(http.statusCode),
               let loc = http.headers["location"],
               let next = URL(string: Model.normalizeWebURLString(loc), relativeTo: current)?.absoluteURL {
                guard next.scheme?.lowercased() == "https", (next.port ?? 443) == 443 else {
                    return "Heed could not reach the public RDAP registry right now. Nothing about your message was sent."
                }
                current = next
                continue
            }
            if http.statusCode == 404 {
                return "No public registration record was found for \(domain). The domain may be unregistered or its registry does not publish RDAP."
            }
            if (200..<300).contains(http.statusCode), let summary = Self.parseRDAP(data: http.body, domain: domain) {
                return summary
            }
            return "Heed reached the public registry for \(domain), but no registration date was listed."
        }
        return "Heed could not reach the public RDAP registry right now. Nothing about your message was sent."
    }
}
