import Foundation

public struct ConnectivityResult: Sendable {
    public let dnsMilliseconds: Double?
    public let requestMilliseconds: Double
    public let statusCode: Int?
    public let failure: String?
}

public enum ConnectivityProbe {
    public static let endpoint = URL(string: "https://clientsettingscdn.roblox.com/v2/client-version/MacPlayer")!
    public static let statusPage = URL(string: "https://status.roblox.com/")!

    /// A single credential-free request per user action.
    public static func check() async -> ConnectivityResult {
        let cfg = URLSessionConfiguration.ephemeral
        cfg.httpCookieStorage = nil
        cfg.httpShouldSetCookies = false
        cfg.urlCredentialStorage = nil
        cfg.urlCache = nil
        cfg.requestCachePolicy = .reloadIgnoringLocalCacheData
        cfg.timeoutIntervalForRequest = 8
        cfg.timeoutIntervalForResource = 10
        let delegate = ProbeDelegate()
        let session = URLSession(configuration: cfg, delegate: delegate, delegateQueue: nil)
        defer { session.finishTasksAndInvalidate() }
        let start = ProcessInfo.processInfo.systemUptime
        var request = URLRequest(url: endpoint)
        request.httpMethod = "HEAD"
        do {
            let (_, response) = try await session.data(for: request)
            let status = (response as? HTTPURLResponse)?.statusCode
            return ConnectivityResult(dnsMilliseconds: delegate.dnsMilliseconds,
                requestMilliseconds: (ProcessInfo.processInfo.systemUptime - start) * 1_000,
                statusCode: status, failure: status.map { (200...299).contains($0) } == true ? nil : "http")
        } catch {
            let code = (error as? URLError)?.code
            let failure: String
            switch code {
            case .cannotFindHost, .dnsLookupFailed: failure = "dns"
            case .secureConnectionFailed, .serverCertificateUntrusted, .serverCertificateHasBadDate,
                 .serverCertificateHasUnknownRoot, .serverCertificateNotYetValid: failure = "tls"
            case .timedOut: failure = "timeout"
            case .notConnectedToInternet, .networkConnectionLost: failure = "offline"
            default: failure = "transport"
            }
            return ConnectivityResult(dnsMilliseconds: delegate.dnsMilliseconds,
                requestMilliseconds: (ProcessInfo.processInfo.systemUptime - start) * 1_000,
                statusCode: nil, failure: failure)
        }
    }
}

private final class ProbeDelegate: NSObject, URLSessionTaskDelegate, @unchecked Sendable {
    private let lock = NSLock()
    private var dns: Double?

    var dnsMilliseconds: Double? { lock.withLock { dns } }

    func urlSession(_ session: URLSession, task: URLSessionTask, didFinishCollecting metrics: URLSessionTaskMetrics) {
        let transaction = metrics.transactionMetrics.first
        guard let start = transaction?.domainLookupStartDate, let end = transaction?.domainLookupEndDate else { return }
        let milliseconds = end.timeIntervalSince(start) * 1_000
        guard milliseconds >= 0 else { return }
        lock.withLock { dns = milliseconds }
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
                    newRequest request: URLRequest, completionHandler: @escaping (URLRequest?) -> Void) {
        completionHandler(nil)
    }
}
