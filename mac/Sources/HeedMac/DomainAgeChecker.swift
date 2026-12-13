import Foundation

/// Optional, off-by-default public RDAP domain-age lookup ("How old is this site?").
/// Only runs when the user explicitly turns on the setting AND clicks the button for a link.
/// Never sends cookies, never queries private/local hosts, and never makes a verdict.
struct DomainAgeChecker {
    private static let blockedSuffixes = [".local", ".localhost", ".internal", ".home", ".lan", ".corp", ".arpa", ".invalid", ".example", ".test"]

    static func publicDomain(from url: URL) -> String? {
        guard let scheme = url.scheme?.lowercased(), scheme == "http" || scheme == "https",
              var host = url.host?.lowercased().trimmingCharacters(in: CharacterSet(charactersIn: ".")) else { return nil }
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

    private final class RDAPRedirectGuard: NSObject, URLSessionTaskDelegate {
        private var hops = 0
        func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse, newRequest request: URLRequest, completionHandler: @escaping (URLRequest?) -> Void) {
            hops += 1
            guard hops <= 5,
                  let url = request.url,
                  url.scheme?.lowercased() == "https",
                  let host = url.host,
                  !RedirectTracer.resolvesToPrivate(host) else {
                completionHandler(nil)
                return
            }
            completionHandler(request)
        }
    }

    func lookup(url: URL) async -> String {
        guard let domain = Self.publicDomain(from: url),
              let endpoint = URL(string: "https://rdap.org/domain/" + domain) else {
            return "Heed cannot check registration age for a local, example, or bare-number address."
        }
        let cfg = URLSessionConfiguration.ephemeral
        cfg.timeoutIntervalForRequest = 8
        cfg.timeoutIntervalForResource = 10
        cfg.httpShouldSetCookies = false
        cfg.httpCookieStorage = nil
        cfg.urlCache = nil
        cfg.requestCachePolicy = .reloadIgnoringLocalAndRemoteCacheData
        let guardDelegate = RDAPRedirectGuard()
        let session = URLSession(configuration: cfg, delegate: guardDelegate, delegateQueue: nil)
        defer { session.finishTasksAndInvalidate() }
        var req = URLRequest(url: endpoint)
        req.setValue("application/rdap+json, application/json", forHTTPHeaderField: "Accept")
        req.setValue("Heed/0.1 (on-demand RDAP lookup)", forHTTPHeaderField: "User-Agent")
        do {
            let (bytes, resp) = try await session.bytes(for: req)
            if let http = resp as? HTTPURLResponse, http.statusCode == 404 {
                bytes.task.cancel()
                return "No public registration record was found for \(domain). The domain may be unregistered or its registry does not publish RDAP."
            }
            let maxBytes = 256 * 1024
            var data = Data()
            if resp.expectedContentLength > 0 && resp.expectedContentLength <= Int64(maxBytes) {
                data.reserveCapacity(Int(resp.expectedContentLength))
            }
            for try await byte in bytes {
                data.append(byte)
                if data.count >= maxBytes { bytes.task.cancel(); break }
            }
            if let summary = Self.parseRDAP(data: data, domain: domain) {
                return summary
            }
            return "Heed reached the public registry for \(domain), but no registration date was listed."
        } catch {
            return "Heed could not reach the public RDAP registry right now. Nothing about your message was sent."
        }
    }
}
