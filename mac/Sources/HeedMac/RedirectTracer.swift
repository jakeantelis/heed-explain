import Foundation
import Darwin

/// Follows a link's redirects one step at a time so you can see where it leads, without opening the page.
/// Only runs when you press the button. No cookies, no scripts, no page content kept, short timeout, at most 8 stops.
/// This does contact the site (from your Mac), which is why it is off until switched on in Setup.
final class RedirectTracer: NSObject, URLSessionTaskDelegate, URLSessionDataDelegate {
    private lazy var session: URLSession = {
        let config = URLSessionConfiguration.ephemeral
        config.httpCookieStorage = nil
        config.httpShouldSetCookies = false
        config.urlCache = nil
        config.timeoutIntervalForRequest = 5
        config.timeoutIntervalForResource = 8
        config.httpAdditionalHeaders = ["User-Agent": "Mozilla/5.0 (Macintosh) Heed-link-look"]
        return URLSession(configuration: config, delegate: self, delegateQueue: nil)
    }()

    private static func isPrivateIPv4(_ a: UInt8, _ b: UInt8, _ c: UInt8, _ d: UInt8) -> Bool {
        a == 0 || a == 10 || a == 127 || a >= 224 || (a == 169 && b == 254) || (a == 172 && (16...31).contains(b)) || (a == 192 && b == 168) || (a == 100 && (64...127).contains(b))
    }

    private static func isPrivateIPv6(_ b: [UInt8]) -> Bool {
        guard b.count == 16 else { return true }
        let zeros12 = b[0..<12].allSatisfy { $0 == 0 }
        if zeros12 {
            // :: (unspecified), ::1 (loopback), or deprecated IPv4-compatible ::a.b.c.d
            if b[12] == 0 && b[13] == 0 && b[14] == 0 && (b[15] == 0 || b[15] == 1) { return true }
            return isPrivateIPv4(b[12], b[13], b[14], b[15])
        }
        // IPv4-mapped ::ffff:a.b.c.d
        if b[0..<10].allSatisfy({ $0 == 0 }) && b[10] == 0xff && b[11] == 0xff {
            return isPrivateIPv4(b[12], b[13], b[14], b[15])
        }
        if (b[0] & 0xfe) == 0xfc { return true }                   // fc00::/7 unique local
        if b[0] == 0xfe && (b[1] & 0xc0) == 0x80 { return true }   // fe80::/10 link-local
        if b[0] == 0xff { return true }                            // ff00::/8 multicast
        return false
    }

    /// A link must not be able to make Heed knock on this Mac or on things on the home network.
    static func isPrivate(_ host: String) -> Bool {
        var h = host.lowercased().trimmingCharacters(in: CharacterSet(charactersIn: "[]."))
        if let pct = h.firstIndex(of: "%") { h = String(h[..<pct]) }
        if h.contains(":") {
            var addr = in6_addr()
            guard inet_pton(AF_INET6, h, &addr) == 1 else { return true }
            let bytes = withUnsafeBytes(of: &addr) { Array($0) }
            return isPrivateIPv6(bytes)
        }
        if !h.contains(".") || h.hasSuffix(".local") || h.hasSuffix(".localhost") || h.hasSuffix(".internal") || h.hasSuffix(".home.arpa") { return true }
        let parts = h.split(separator: ".")
        if parts.last?.first?.isNumber != true { return false }
        // Anything ending in a number is an address. Only an ordinary public one is followed.
        let n = parts.compactMap { Int($0) }
        guard n.count == 4, parts.count == 4, !parts.contains(where: { $0.count > 1 && $0.hasPrefix("0") }), n.allSatisfy({ (0...255).contains($0) }) else { return true }
        return isPrivateIPv4(UInt8(n[0]), UInt8(n[1]), UInt8(n[2]), UInt8(n[3]))
    }

    /// Resolves a hostname via DNS and returns true if the literal host OR any resolved IP is private/local.
    /// Prevents DNS-rebinding / nip.io SSRF where a public hostname resolves to 127.0.0.1 or a LAN router.
    static func resolvesToPrivate(_ host: String) -> Bool {
        if isPrivate(host) { return true }
        let clean = host.lowercased().trimmingCharacters(in: CharacterSet(charactersIn: "[]."))
        var hints = addrinfo()
        hints.ai_family = AF_UNSPEC
        hints.ai_socktype = SOCK_STREAM
        var res: UnsafeMutablePointer<addrinfo>?
        guard getaddrinfo(clean, nil, &hints, &res) == 0, let first = res else { return false }
        defer { freeaddrinfo(first) }
        var cur: UnsafeMutablePointer<addrinfo>? = first
        while let node = cur {
            if let sa = node.pointee.ai_addr {
                if node.pointee.ai_family == AF_INET {
                    let sin = sa.withMemoryRebound(to: sockaddr_in.self, capacity: 1) { $0.pointee }
                    let bytes = withUnsafeBytes(of: sin.sin_addr) { Array($0) }
                    if bytes.count == 4 && isPrivateIPv4(bytes[0], bytes[1], bytes[2], bytes[3]) { return true }
                } else if node.pointee.ai_family == AF_INET6 {
                    let sin6 = sa.withMemoryRebound(to: sockaddr_in6.self, capacity: 1) { $0.pointee }
                    let bytes = withUnsafeBytes(of: sin6.sin6_addr) { Array($0) }
                    if isPrivateIPv6(bytes) { return true }
                }
            }
            cur = node.pointee.ai_next
        }
        return false
    }

    func trace(_ start: URL) async -> [String] {
        defer { session.finishTasksAndInvalidate() }
        var stops: [String] = []
        var current = start
        for _ in 0..<8 {
            guard let scheme = current.scheme?.lowercased(), scheme == "http" || scheme == "https", let host = current.host else { break }
            if Self.resolvesToPrivate(host) { stops.append(host + " (a local address, not followed)"); break }
            stops.append(host)
            var request = URLRequest(url: current)
            request.httpMethod = "GET"
            request.setValue("bytes=0-0", forHTTPHeaderField: "Range")
            guard let (bytes, response) = try? await session.bytes(for: request), let http = response as? HTTPURLResponse else { stops.append("(could not reach it)"); break }
            bytes.task.cancel() // Inspect response headers only; never buffer response body bytes.
            if (300..<400).contains(http.statusCode), let loc = http.value(forHTTPHeaderField: "Location"), let next = URL(string: loc, relativeTo: current)?.absoluteURL {
                current = next
            } else { break }
        }
        return stops
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse, newRequest request: URLRequest, completionHandler: @escaping (URLRequest?) -> Void) {
        completionHandler(nil) // never follow on its own; we read each stop ourselves
    }
}
