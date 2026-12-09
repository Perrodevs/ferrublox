import Foundation
import ImageIO
import UniformTypeIdentifiers

public struct ExperienceMetadata: Codable, Sendable, Equatable {
    public let place: UInt64
    public let universe: UInt64
    public let name: String
    public let creator: String?
    public let fetchedAt: Date

    public func isFresh(at now: Date = Date()) -> Bool {
        let age = now.timeIntervalSince(fetchedAt)
        return age >= 0 && age < 6 * 3_600
    }
}

public enum MetadataFailure: Error, Equatable {
    case notFound, unavailable, invalidResponse, rateLimited
}

public actor ExperienceMetadataService {
    public struct Response: Sendable {
        let bytes: Data
        let status: Int
        let retryAfter: String?
    }

    private struct Universe: Decodable { let universeId: UInt64? }
    private struct Games: Decodable {
        struct Item: Decodable {
            struct Creator: Decodable { let name: String? }
            let id: UInt64
            let name: String
            let creator: Creator?
        }
        let data: [Item]
    }

    private struct Icons: Decodable {
        struct Item: Decodable {
            let targetId: UInt64
            let state: String
            let imageUrl: URL?
        }
        let data: [Item]
    }

    private let transport: @Sendable (URL, Int) async throws -> Response
    private let requestSpacing: TimeInterval
    private var nextRequest = Date.distantPast
    private var cooldown = Date.distantPast
    private var artworkGeneration = UUID()
    private var previews: [UInt64: (image: CGImage, date: Date)] = [:]

    public init() {
        let client = PublicMetadataHTTP()
        transport = { try await client.fetch($0, limit: $1) }
        requestSpacing = 0.45
    }

    // A fixed transport makes offline, timeout and throttling cases deterministic.
    init(spacing: TimeInterval = 0, transport: @escaping @Sendable (URL, Int) async throws -> Response) {
        self.transport = transport
        requestSpacing = spacing
    }

    public func metadata(_ place: UInt64) async throws -> ExperienceMetadata {
        guard (1...UInt64(Int64.max)).contains(place) else { throw MetadataFailure.notFound }
        let response: Universe = try await json(URL(string: "https://apis.roblox.com/universes/v1/places/\(place)/universe")!)
        guard let universe = response.universeId, universe > 0, universe <= UInt64(Int64.max) else {
            throw MetadataFailure.notFound
        }
        let games: Games = try await json(URL(string: "https://games.roblox.com/v1/games?universeIds=\(universe)")!)
        guard let item = games.data.first(where: { $0.id == universe }),
              let name = Self.label(item.name) else { throw MetadataFailure.notFound }
        return ExperienceMetadata(place: place, universe: universe, name: name,
                                  creator: item.creator?.name.flatMap(Self.label), fetchedAt: Date())
    }

    public func artwork(_ universe: UInt64) async throws -> CGImage? {
        guard (1...UInt64(Int64.max)).contains(universe) else { return nil }
        if let cached = previews[universe], (0..<1_800).contains(Date().timeIntervalSince(cached.date)) {
            return cached.image
        }
        let generation = artworkGeneration
        let endpoint = "https://thumbnails.roblox.com/v1/games/icons?universeIds=\(universe)&size=150x150&format=Png&isCircular=false"
        let icons: Icons = try await json(URL(string: endpoint)!)
        guard let icon = icons.data.first(where: { $0.targetId == universe && $0.state == "Completed" }),
              let url = icon.imageUrl, Self.isApprovedCDN(url) else { return nil }
        let bytes = try await fetch(url, limit: 384 * 1024)
        try Task.checkCancellation()
        guard generation == artworkGeneration else { return nil }
        guard let source = CGImageSourceCreateWithData(bytes as CFData, [kCGImageSourceShouldCache: false] as CFDictionary),
              let kind = CGImageSourceGetType(source) as String?,
              [UTType.png.identifier, UTType.jpeg.identifier, UTType.webP.identifier].contains(kind),
              CGImageSourceGetCount(source) == 1,
              CGImageSourceGetStatus(source) == .statusComplete,
              CGImageSourceGetStatusAtIndex(source, 0) == .statusComplete,
              let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
              let width = properties[kCGImagePropertyPixelWidth] as? Int, (1...1024).contains(width),
              let height = properties[kCGImagePropertyPixelHeight] as? Int, (1...1024).contains(height) else {
            throw MetadataFailure.invalidResponse
        }
        guard let image = CGImageSourceCreateThumbnailAtIndex(source, 0, [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceThumbnailMaxPixelSize: 160,
            kCGImageSourceShouldCacheImmediately: true
        ] as CFDictionary) else { throw MetadataFailure.invalidResponse }
        if previews.count >= 12, let old = previews.min(by: { $0.value.date < $1.value.date })?.key {
            previews[old] = nil
        }
        previews[universe] = (image, Date())
        return image
    }

    public func releaseArtwork() {
        artworkGeneration = UUID()
        previews.removeAll()
    }

    static func isApprovedCDN(_ url: URL) -> Bool {
        guard let parts = URLComponents(url: url, resolvingAgainstBaseURL: false),
              parts.scheme == "https", parts.host == "tr.rbxcdn.com",
              parts.port == nil, parts.user == nil, parts.password == nil, parts.fragment == nil,
              parts.query == nil, parts.path.hasPrefix("/"), parts.path.utf8.count <= 300 else { return false }
        return true
    }

    static func label(_ value: String) -> String? {
        let safe = value.unicodeScalars.filter { !CharacterSet.controlCharacters.contains($0) && $0.properties.generalCategory != .format }
        let string = String(String.UnicodeScalarView(safe.prefix(120))).trimmingCharacters(in: .whitespacesAndNewlines)
        return string.isEmpty ? nil : string
    }

    private func json<Value: Decodable>(_ url: URL) async throws -> Value {
        let bytes = try await fetch(url, limit: 128 * 1024)
        guard let payload = try? JSONDecoder().decode(Value.self, from: bytes) else { throw MetadataFailure.invalidResponse }
        return payload
    }

    private func fetch(_ url: URL, limit: Int) async throws -> Data {
        try Task.checkCancellation()
        let now = Date()
        guard now >= cooldown else { throw MetadataFailure.rateLimited }
        let start = max(now, nextRequest)
        // No unbounded queue when a view rapidly changes selection.
        guard start.timeIntervalSince(now) < 3 else { throw MetadataFailure.rateLimited }
        nextRequest = start.addingTimeInterval(requestSpacing)
        if start > now { try await Task.sleep(for: .seconds(start.timeIntervalSince(now))) }
        try Task.checkCancellation()
        guard Date() >= cooldown else { throw MetadataFailure.rateLimited }
        let response: Response
        do { response = try await transport(url, limit) }
        catch is CancellationError { throw CancellationError() }
        catch let failure as MetadataFailure { throw failure }
        catch {
            try Task.checkCancellation()
            throw MetadataFailure.unavailable
        }
        try Task.checkCancellation()
        switch response.status {
        case 200...299:
            guard response.bytes.count <= limit else { throw MetadataFailure.invalidResponse }
            return response.bytes
        case 404: throw MetadataFailure.notFound
        case 429:
            let seconds = response.retryAfter.flatMap(TimeInterval.init).flatMap { $0.isFinite ? $0 : nil } ?? 60
            cooldown = Date().addingTimeInterval(min(max(seconds, 5), 900))
            throw MetadataFailure.rateLimited
        default: throw MetadataFailure.unavailable
        }
    }
}

private final class PublicMetadataHTTP: NSObject, URLSessionTaskDelegate, @unchecked Sendable {
    private let session: URLSession

    override init() {
        let options = URLSessionConfiguration.ephemeral
        options.httpShouldSetCookies = false
        options.httpCookieStorage = nil
        options.urlCredentialStorage = nil
        options.urlCache = nil
        options.requestCachePolicy = .reloadIgnoringLocalCacheData
        options.timeoutIntervalForRequest = 6
        options.timeoutIntervalForResource = 9
        options.httpMaximumConnectionsPerHost = 2
        session = URLSession(configuration: options)
        super.init()
    }

    func fetch(_ url: URL, limit: Int) async throws -> ExperienceMetadataService.Response {
        let (stream, response) = try await session.bytes(for: URLRequest(url: url), delegate: self)
        defer { stream.task.cancel() }
        guard let response = response as? HTTPURLResponse else { throw MetadataFailure.invalidResponse }
        let status = response.statusCode
        let retryAfter = response.value(forHTTPHeaderField: "Retry-After")
        guard (200...299).contains(status) else {
            return .init(bytes: Data(), status: status, retryAfter: retryAfter)
        }
        guard response.expectedContentLength < 0 || response.expectedContentLength <= Int64(limit) else {
            throw MetadataFailure.invalidResponse
        }
        return try await withTaskCancellationHandler {
            var data = Data()
            for try await byte in stream {
                guard data.count < limit else { throw MetadataFailure.invalidResponse }
                data.append(byte)
            }
            return .init(bytes: data, status: status, retryAfter: retryAfter)
        } onCancel: {
            stream.task.cancel()
        }
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
                    newRequest request: URLRequest, completionHandler: @escaping @Sendable (URLRequest?) -> Void) {
        completionHandler(nil)
    }

    deinit { session.invalidateAndCancel() }
}
