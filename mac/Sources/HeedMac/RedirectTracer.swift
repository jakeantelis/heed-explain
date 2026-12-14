import Foundation
import Darwin
import Network
import Security

/// Follows a link's redirects one step at a time so you can see where it leads, without opening the page.
/// Only runs when you press the button. No cookies, no scripts, no page content kept, short timeout, at most 8 stops.
/// Connects directly to the DNS-validated public IP via Apple's Network framework (zero second DNS lookup / zero DNS-rebinding TOCTOU).
/// This does contact the site (from your Mac), which is why it is off until switched on in Setup.
final class RedirectTracer {
    enum ResolvedIP: Equatable {
        case ipv4(String)
        case ipv6(String)

        var nwHost: NWEndpoint.Host? {
            switch self {
            case .ipv4(let s): return IPv4Address(s).map { .ipv4($0) }
            case .ipv6(let s): return IPv6Address(s).map { .ipv6($0) }
            }
        }
    }

    enum DNSCheck { case ok, local, unreachable }
    enum DNSResolution { case ok([ResolvedIP]), local, unreachable }

    struct PinnedHTTPResponse {
        let statusCode: Int
        let headers: [String: String]
        let body: Data
    }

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
        // IPv4-mapped ::ffff:a.b.c.d or IPv4-translated ::ffff:0:a.b.c.d
        if b[0..<10].allSatisfy({ $0 == 0 }) && b[10] == 0xff && b[11] == 0xff {
            return isPrivateIPv4(b[12], b[13], b[14], b[15])
        }
        if b[0..<8].allSatisfy({ $0 == 0 }) && b[8] == 0xff && b[9] == 0xff && b[10] == 0 && b[11] == 0 {
            return isPrivateIPv4(b[12], b[13], b[14], b[15])
        }
        // NAT64 well-known prefix 64:ff9b::/96 and local-use 64:ff9b:1::/48
        if b[0] == 0x00 && b[1] == 0x64 && b[2] == 0xff && b[3] == 0x9b {
            if b[4] == 0 && b[5] == 1 { return true }
            if b[4..<12].allSatisfy({ $0 == 0 }) { return isPrivateIPv4(b[12], b[13], b[14], b[15]) }
        }
        if (b[0] & 0xfe) == 0xfc { return true }                   // fc00::/7 unique local
        if b[0] == 0xfe && (b[1] & 0xc0) == 0x80 { return true }   // fe80::/10 link-local
        if b[0] == 0xff { return true }                            // ff00::/8 multicast
        if b[0] == 0x20 && b[1] == 0x02 { return true }            // 2002::/16 6to4 (embeds IPv4)
        if b[0] == 0x20 && b[1] == 0x01 && b[2] == 0x00 && b[3] == 0x00 { return true } // 2001::/32 Teredo
        return false
    }

    /// Rejects ASCII control characters (including NUL `\0` or percent-encoded `%00`, CR/LF, DEL), whitespace,
    /// and percent-encoding in hostnames so C APIs (`getaddrinfo`, TLS SNI) can never truncate a hostname at a NUL byte.
    static func hasUnsafeHostChars(_ host: String) -> Bool {
        if host.isEmpty { return true }
        if host.unicodeScalars.contains(where: { $0.value <= 0x20 || $0.value == 0x7f }) { return true }
        if host.contains("%") {
            if let decoded = host.removingPercentEncoding,
               decoded.unicodeScalars.contains(where: { $0.value <= 0x20 || $0.value == 0x7f }) {
                return true
            }
            if !host.contains(":") { return true }
        }
        return false
    }

    /// A link must not be able to make Heed knock on this Mac or on things on the home network.
    static func isPrivate(_ host: String) -> Bool {
        if hasUnsafeHostChars(host) { return true }
        var h = host.lowercased().trimmingCharacters(in: CharacterSet(charactersIn: "[]."))
        if let pct = h.firstIndex(of: "%") { h = String(h[..<pct]) }
        if h.contains(":") {
            var addr = in6_addr()
            guard inet_pton(AF_INET6, h, &addr) == 1 else { return true }
            let bytes = withUnsafeBytes(of: &addr) { Array($0) }
            return isPrivateIPv6(bytes)
        }
        if !h.contains(".") || h.hasSuffix(".local") || h.hasSuffix(".localhost") || h.hasSuffix(".localdomain") || h.hasSuffix(".internal") || h.hasSuffix(".home") || h.hasSuffix(".lan") || h.hasSuffix(".corp") || h.hasSuffix(".home.arpa") { return true }
        let parts = h.split(separator: ".")
        if parts.last?.first?.isNumber != true { return false }
        // Anything ending in a number is an address. Only an ordinary public one is followed.
        let n = parts.compactMap { Int($0) }
        guard n.count == 4, parts.count == 4, !parts.contains(where: { $0.count > 1 && $0.hasPrefix("0") }), n.allSatisfy({ (0...255).contains($0) }) else { return true }
        return isPrivateIPv4(UInt8(n[0]), UInt8(n[1]), UInt8(n[2]), UInt8(n[3]))
    }

    /// Resolves a hostname via DNS, rejects if ANY returned address is private/local (fail-closed),
    /// and returns the exact validated public IP literals so connections bind directly without re-resolving DNS.
    static func resolvePublicAddresses(_ host: String) -> DNSResolution {
        if hasUnsafeHostChars(host) || isPrivate(host) { return .local }
        let clean = host.lowercased().trimmingCharacters(in: CharacterSet(charactersIn: "[]."))
        var hints = addrinfo()
        hints.ai_family = AF_UNSPEC
        hints.ai_socktype = SOCK_STREAM
        var res: UnsafeMutablePointer<addrinfo>?
        guard getaddrinfo(clean, nil, &hints, &res) == 0, let first = res else { return .unreachable }
        defer { freeaddrinfo(first) }
        var ips: [ResolvedIP] = []
        var cur: UnsafeMutablePointer<addrinfo>? = first
        while let node = cur {
            if let sa = node.pointee.ai_addr {
                if node.pointee.ai_family == AF_INET {
                    var sin = sa.withMemoryRebound(to: sockaddr_in.self, capacity: 1) { $0.pointee }
                    let bytes = withUnsafeBytes(of: sin.sin_addr) { Array($0) }
                    if bytes.count == 4 && isPrivateIPv4(bytes[0], bytes[1], bytes[2], bytes[3]) { return .local }
                    var buf = [CChar](repeating: 0, count: Int(INET_ADDRSTRLEN))
                    if inet_ntop(AF_INET, &sin.sin_addr, &buf, socklen_t(INET_ADDRSTRLEN)) != nil {
                        let ip = ResolvedIP.ipv4(String(cString: buf))
                        if !ips.contains(ip) { ips.append(ip) }
                    }
                } else if node.pointee.ai_family == AF_INET6 {
                    var sin6 = sa.withMemoryRebound(to: sockaddr_in6.self, capacity: 1) { $0.pointee }
                    let bytes = withUnsafeBytes(of: sin6.sin6_addr) { Array($0) }
                    if isPrivateIPv6(bytes) { return .local }
                    var buf = [CChar](repeating: 0, count: Int(INET6_ADDRSTRLEN))
                    if inet_ntop(AF_INET6, &sin6.sin6_addr, &buf, socklen_t(INET6_ADDRSTRLEN)) != nil {
                        let ip = ResolvedIP.ipv6(String(cString: buf))
                        if !ips.contains(ip) { ips.append(ip) }
                    }
                }
            }
            cur = node.pointee.ai_next
        }
        return ips.isEmpty ? .unreachable : .ok(ips)
    }

    /// Resolves a hostname via DNS and classifies it as public (`ok`), private/local (`local`), or failed (`unreachable`, fail-closed).
    static func resolveStatus(_ host: String) -> DNSCheck {
        switch resolvePublicAddresses(host) {
        case .ok: return .ok
        case .local: return .local
        case .unreachable: return .unreachable
        }
    }

    /// Fail-closed check: returns true if host is private/local OR fails DNS resolution.
    static func resolvesToPrivate(_ host: String) -> Bool {
        resolveStatus(host) != .ok
    }

    /// Decodes HTTP/1.1 chunked transfer-encoding up to `limit` bytes.
    static func decodeChunked(_ data: Data, limit: Int) -> Data {
        var out = Data()
        var idx = data.startIndex
        let crlf = Data([0x0d, 0x0a])
        while idx < data.endIndex && out.count < limit {
            guard let lineEnd = data.range(of: crlf, in: idx..<data.endIndex) else { break }
            let sizeStr = String(decoding: data[idx..<lineEnd.lowerBound], as: UTF8.self)
                .split(separator: ";").first.map(String.init)?
                .trimmingCharacters(in: .whitespaces) ?? ""
            guard let chunkLen = Int(sizeStr, radix: 16), chunkLen >= 0 else { break }
            idx = lineEnd.upperBound
            if chunkLen == 0 { break }
            let avail = min(chunkLen, data.endIndex - idx)
            let take = min(avail, limit - out.count)
            out.append(data[idx..<(idx + take)])
            idx += avail
            if idx + 2 <= data.endIndex && data[idx] == 0x0d && data[idx + 1] == 0x0a { idx += 2 }
        }
        return out
    }

    /// Parses raw HTTP/1.1 response header bytes into status code and lowercased header map.
    static func parseHTTPHeaders(_ headerData: Data) -> (statusCode: Int, headers: [String: String])? {
        let text = String(decoding: headerData, as: UTF8.self)
        let lines = text.replacingOccurrences(of: "\r", with: "").split(separator: "\n", omittingEmptySubsequences: false)
        guard let statusLine = lines.first else { return nil }
        let parts = statusLine.split(separator: " ")
        guard parts.count >= 2, parts[0].uppercased().hasPrefix("HTTP/"), let code = Int(parts[1]) else { return nil }
        var map: [String: String] = [:]
        for line in lines.dropFirst() {
            guard let colon = line.firstIndex(of: ":") else { continue }
            let k = String(line[..<colon]).trimmingCharacters(in: .whitespaces).lowercased()
            let v = String(line[line.index(after: colon)...]).trimmingCharacters(in: .whitespaces)
            if !k.isEmpty && map[k] == nil { map[k] = v }
        }
        return (code, map)
    }

    static let allowedTracePorts: Set<Int> = [80, 443, 8080, 8443]

    /// Performs a single HTTP/1.1 GET directly to a pre-validated public IP literal with explicit TLS SNI and Host header.
    /// Never performs DNS resolution inside Network.framework, eliminating DNS-rebinding TOCTOU.
    static func pinnedRequest(
        url: URL,
        ip: ResolvedIP,
        headers: [(String, String)],
        readBody: Bool,
        maxBodyBytes: Int,
        timeout: TimeInterval = 6,
        allowedPorts: Set<Int> = allowedTracePorts
    ) async -> PinnedHTTPResponse? {
        guard let scheme = url.scheme?.lowercased(), scheme == "http" || scheme == "https",
              let rawHost = url.host, !rawHost.isEmpty,
              let nwHost = ip.nwHost else { return nil }
        let isTLS = (scheme == "https")
        let portInt = url.port ?? (isTLS ? 443 : 80)
        guard allowedPorts.contains(portInt), portInt > 0 && portInt <= 65535, let nwPort = NWEndpoint.Port(rawValue: UInt16(portInt)) else { return nil }

        let cleanHost = rawHost.trimmingCharacters(in: CharacterSet(charactersIn: "[]"))
        guard !hasUnsafeHostChars(cleanHost) else { return nil }
        let comps = URLComponents(url: url, resolvingAgainstBaseURL: false)
        let reqPath = (comps?.percentEncodedPath.isEmpty == false ? comps!.percentEncodedPath : "/")
        let reqQuery = comps?.percentEncodedQuery.map { "?" + $0 } ?? ""
        let target = reqPath + reqQuery
        guard !target.unicodeScalars.contains(where: { $0.value < 0x20 || $0.value == 0x7f }) else { return nil }

        let isDefaultPort = (isTLS && portInt == 443) || (!isTLS && portInt == 80)
        let hostForHeader = cleanHost.contains(":") ? "[\(cleanHost)]" : cleanHost
        let hostHeader = isDefaultPort ? hostForHeader : "\(hostForHeader):\(portInt)"

        var reqLines = [
            "GET \(target) HTTP/1.1",
            "Host: \(hostHeader)",
            "Connection: close",
            "Accept-Encoding: identity"
        ]
        for (k, v) in headers {
            guard !k.contains("\r"), !k.contains("\n"), !v.contains("\r"), !v.contains("\n") else { continue }
            reqLines.append("\(k): \(v)")
        }
        let reqData = Data((reqLines.joined(separator: "\r\n") + "\r\n\r\n").utf8)

        let params: NWParameters
        if isTLS {
            let tls = NWProtocolTLS.Options()
            // Pin TLS SNI + certificate hostname verification to the real hostname while connecting to the validated IP literal.
            sec_protocol_options_set_tls_server_name(tls.securityProtocolOptions, cleanHost)
            params = NWParameters(tls: tls, tcp: NWProtocolTCP.Options())
        } else {
            params = NWParameters(tls: nil, tcp: NWProtocolTCP.Options())
        }

        let conn = NWConnection(host: nwHost, port: nwPort, using: params)
        let queue = DispatchQueue(label: "heed.pinned-http.\(UUID().uuidString)")

        final class RequestState: @unchecked Sendable {
            var done = false
            var buffer = Data()
            var headerEndOffset: Int?
            var parsedHeader: (statusCode: Int, headers: [String: String])?
        }
        let state = RequestState()

        return await withCheckedContinuation { continuation in
            let maxHeaderBytes = 32 * 1024
            let headerSep = Data([0x0d, 0x0a, 0x0d, 0x0a])

            let timer = DispatchWorkItem {
                if !state.done {
                    state.done = true
                    conn.cancel()
                    continuation.resume(returning: nil)
                }
            }

            func finish(_ response: PinnedHTTPResponse?) {
                guard !state.done else { return }
                state.done = true
                timer.cancel()
                conn.cancel()
                continuation.resume(returning: response)
            }

            @Sendable func buildFinalResponse() -> PinnedHTTPResponse? {
                guard let hdr = state.parsedHeader, let bodyStart = state.headerEndOffset else { return nil }
                let rawBody = bodyStart < state.buffer.endIndex ? Data(state.buffer[bodyStart..<state.buffer.endIndex]) : Data()
                let te = hdr.headers["transfer-encoding"]?.lowercased() ?? ""
                let finalBody = te.contains("chunked") ? Self.decodeChunked(rawBody, limit: maxBodyBytes) : Data(rawBody.prefix(maxBodyBytes))
                return PinnedHTTPResponse(statusCode: hdr.statusCode, headers: hdr.headers, body: finalBody)
            }

            func receiveNext() {
                conn.receive(minimumIncompleteLength: 1, maximumLength: 16_384) { chunk, _, isComplete, error in
                    if state.done { return }
                    if let chunk = chunk, !chunk.isEmpty {
                        state.buffer.append(chunk)
                    }
                    if state.headerEndOffset == nil {
                        if let sepRange = state.buffer.range(of: headerSep) {
                            state.headerEndOffset = sepRange.upperBound
                            state.parsedHeader = Self.parseHTTPHeaders(Data(state.buffer[state.buffer.startIndex..<sepRange.lowerBound]))
                            guard let hdr = state.parsedHeader else { finish(nil); return }
                            if !readBody {
                                finish(PinnedHTTPResponse(statusCode: hdr.statusCode, headers: hdr.headers, body: Data()))
                                return
                            }
                        } else if state.buffer.count > maxHeaderBytes {
                            finish(nil)
                            return
                        }
                    }
                    if let bodyStart = state.headerEndOffset, let hdr = state.parsedHeader {
                        let bodyLen = state.buffer.count - bodyStart
                        if bodyLen >= maxBodyBytes {
                            finish(buildFinalResponse())
                            return
                        }
                        if let clStr = hdr.headers["content-length"], let cl = Int(clStr), cl >= 0, bodyLen >= cl {
                            finish(buildFinalResponse())
                            return
                        }
                        if hdr.headers["transfer-encoding"]?.lowercased().contains("chunked") == true {
                            let bodySlice = state.buffer[bodyStart..<state.buffer.endIndex]
                            let endMark = Data([0x0d, 0x0a, 0x30, 0x0d, 0x0a, 0x0d, 0x0a])
                            let emptyMark = Data([0x30, 0x0d, 0x0a, 0x0d, 0x0a])
                            if bodySlice.range(of: endMark) != nil || bodySlice.starts(with: emptyMark) {
                                finish(buildFinalResponse())
                                return
                            }
                        }
                    }
                    if isComplete || error != nil {
                        finish(state.parsedHeader != nil ? buildFinalResponse() : nil)
                        return
                    }
                    receiveNext()
                }
            }

            conn.stateUpdateHandler = { connState in
                if state.done { return }
                switch connState {
                case .ready:
                    conn.send(content: reqData, completion: .contentProcessed { err in
                        if err != nil { finish(nil); return }
                        receiveNext()
                    })
                case .failed, .cancelled:
                    finish(state.parsedHeader != nil ? buildFinalResponse() : nil)
                default:
                    break
                }
            }

            queue.asyncAfter(deadline: .now() + timeout, execute: timer)
            conn.start(queue: queue)
        }
    }

    func trace(_ start: URL) async -> [String] {
        var stops: [String] = []
        var current = Model.normalizedWebURL(start)
        for _ in 0..<8 {
            guard let scheme = current.scheme?.lowercased(), scheme == "http" || scheme == "https", let host = current.host else { break }
            let portInt = current.port ?? (scheme == "https" ? 443 : 80)
            guard Self.allowedTracePorts.contains(portInt) else {
                stops.append(host + " (non-standard port, not followed)")
                return stops
            }
            let ips: [ResolvedIP]
            switch Self.resolvePublicAddresses(host) {
            case .local: stops.append(host + " (a local address, not followed)"); return stops
            case .unreachable: stops.append(host); stops.append("(could not reach it)"); return stops
            case .ok(let resolved): ips = resolved
            }
            stops.append(host)
            var resp: PinnedHTTPResponse?
            for ip in ips.prefix(2) {
                resp = await Self.pinnedRequest(
                    url: current,
                    ip: ip,
                    headers: [
                        ("User-Agent", "Mozilla/5.0 (Macintosh) Heed-link-look"),
                        ("Range", "bytes=0-0")
                    ],
                    readBody: false,
                    maxBodyBytes: 0,
                    timeout: 6
                )
                if resp != nil { break }
            }
            guard let http = resp else { stops.append("(could not reach it)"); break }
            if (300..<400).contains(http.statusCode),
               let loc = http.headers["location"],
               let next = URL(string: Model.normalizeWebURLString(loc), relativeTo: current)?.absoluteURL {
                current = next
            } else { break }
        }
        return stops
    }
}
