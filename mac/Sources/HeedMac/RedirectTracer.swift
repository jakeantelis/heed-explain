import Foundation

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

    func trace(_ start: URL) async -> [String] {
        defer { session.finishTasksAndInvalidate() }
        var stops: [String] = []
        var current = start
        for _ in 0..<8 {
            guard let scheme = current.scheme?.lowercased(), scheme == "http" || scheme == "https", let host = current.host else { break }
            stops.append(host)
            var request = URLRequest(url: current)
            request.httpMethod = "GET"
            request.setValue("bytes=0-0", forHTTPHeaderField: "Range")
            guard let (_, response) = try? await session.data(for: request), let http = response as? HTTPURLResponse else { stops.append("(could not reach it)"); break }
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
