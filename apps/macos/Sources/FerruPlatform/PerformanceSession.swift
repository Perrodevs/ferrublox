import Darwin
import Foundation

public struct LabSample: Codable, Identifiable, Sendable {
    public var id: UInt64 { player.monotonic_ns }
    public let player: PerformanceEngine.Point
    public let ferrublox: PerformanceEngine.Point?
    public let thermal: String
    public let pressure: String

    public init(player: PerformanceEngine.Point, ferrublox: PerformanceEngine.Point?, thermal: String, pressure: String) {
        self.player = player
        self.ferrublox = ferrublox
        self.thermal = thermal
        self.pressure = pressure
    }
}

public struct PerformanceSession: Codable, Identifiable, Sendable {
    public static let sampleLimit = 1_800
    public let id: UUID
    public var title: String
    public var notes: String
    public let date: Date
    public let version: String
    public let intervalSeconds: Int
    public let system: String
    public let samples: [LabSample]
    public let playerSummary: PerformanceEngine.Summary
    public let ferrubloxSummary: PerformanceEngine.Summary

    public init(title: String, notes: String, date: Date, version: String, intervalSeconds: Int, system: String, samples: [LabSample]) throws {
        id = UUID()
        self.title = String(title.prefix(80))
        self.notes = String(notes.prefix(400))
        self.date = date
        self.version = version
        self.intervalSeconds = intervalSeconds
        self.system = system
        self.samples = samples
        playerSummary = try PerformanceEngine.summary(samples.map(\.player))
        ferrubloxSummary = try PerformanceEngine.summary(samples.compactMap(\.ferrublox))
    }

    public func csv() -> String {
        var rows = ["elapsed_seconds,player_cpu_percent_of_core,player_rss_bytes,player_private_bytes,ferrublox_cpu_percent_of_core,ferrublox_rss_bytes,system_thermal,system_memory_pressure"]
        rows.reserveCapacity(samples.count + 1)
        for sample in samples {
            let player = sample.player
            let app = sample.ferrublox
            let playerCPU = player.cpu_percent.map { String($0) } ?? ""
            let playerRSS = player.rss_bytes.map { String($0) } ?? ""
            let playerPrivate = player.private_bytes.map { String($0) } ?? ""
            let appCPU = app?.cpu_percent.map { String($0) } ?? ""
            let appRSS = app?.rss_bytes.map { String($0) } ?? ""
            let thermal = ["nominal", "fair", "serious", "critical"].contains(sample.thermal) ? sample.thermal : "unknown"
            let pressure = ["normal", "warning", "critical"].contains(sample.pressure) ? sample.pressure : "unknown"
            let fields: [String] = [String(Double(sample.id) / 1e9), playerCPU, playerRSS, playerPrivate,
                                    appCPU, appRSS, thermal, pressure]
            rows.append(fields.joined(separator: ","))
        }
        return rows.joined(separator: "\n") + "\n"
    }
}

public actor PerformanceArchive {
    public static let sessionLimit = 20
    public static let byteLimit = 2 * 1024 * 1024
    public enum Failure: Error { case full, invalid }
    private let directory: URL

    public init(support: URL) {
        directory = support.appendingPathComponent("dev.posho.FerruBlox/Performance", isDirectory: true)
    }

    public static var local: PerformanceArchive {
        PerformanceArchive(support: FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0])
    }

    public struct History: Sendable {
        public let sessions: [PerformanceSession]
        public let unreadable: Int
    }

    private struct Record: Codable {
        let schema: Int
        let session: PerformanceSession
    }

    public static func exportJSON(_ session: PerformanceSession) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return try encoder.encode(Record(schema: 1, session: session))
    }

    private func createDirectory() throws {
        let app = directory.deletingLastPathComponent()
        let support = app.deletingLastPathComponent().resolvingSymlinksInPath()
        for path in [app, directory] {
            if let values = try? path.resourceValues(forKeys: [.isSymbolicLinkKey, .isDirectoryKey]),
               values.isSymbolicLink == true || values.isDirectory == false { throw Failure.invalid }
        }
        guard !support.pathComponents.contains(where: { part in
            let name = part.lowercased()
            return name.hasSuffix(".app") || name == "roblox" || name.hasPrefix("com.roblox.")
        }) else { throw Failure.invalid }
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true,
                                                attributes: [.posixPermissions: 0o700])
        guard directory.standardizedFileURL.resolvingSymlinksInPath().path
                == support.appendingPathComponent("dev.posho.FerruBlox/Performance").path else { throw Failure.invalid }
    }

    private func item(_ id: UUID) -> URL { directory.appendingPathComponent(id.uuidString + ".json") }

    public func load() throws -> [PerformanceSession] { try history().sessions }

    public func history() throws -> History {
        let urls = try candidates()
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let items = urls.compactMap { url -> PerformanceSession? in
            guard let data = try? read(url),
                  let record = try? decoder.decode(Record.self, from: data),
                  record.schema == 1, !record.session.samples.isEmpty,
                  record.session.samples.count <= PerformanceSession.sampleLimit,
                  item(record.session.id).lastPathComponent == url.lastPathComponent else { return nil }
            return record.session
        }
        return History(sessions: items.sorted { ($0.date, $0.id.uuidString) > ($1.date, $1.id.uuidString) },
                       unreadable: urls.count - items.count)
    }

    private func candidates() throws -> [URL] {
        try createDirectory()
        let urls = try FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil,
                                                               options: [.skipsHiddenFiles])
        let records = urls.filter { $0.pathExtension == "json" && UUID(uuidString: $0.deletingPathExtension().lastPathComponent) != nil }
        guard records.count <= Self.sessionLimit else { throw Failure.full }
        return records
    }

    private func read(_ url: URL) throws -> Data {
        let fd = open(url.path, O_RDONLY | O_CLOEXEC | O_NONBLOCK | O_NOFOLLOW)
        guard fd >= 0 else { throw Failure.invalid }
        let file = FileHandle(fileDescriptor: fd, closeOnDealloc: true)
        defer { try? file.close() }
        var attributes = stat()
        guard fstat(fd, &attributes) == 0, attributes.st_mode & S_IFMT == S_IFREG,
              attributes.st_size <= Self.byteLimit else { throw Failure.invalid }
        let bytes = try file.read(upToCount: Self.byteLimit + 1) ?? Data()
        guard bytes.count <= Self.byteLimit else { throw Failure.invalid }
        return bytes
    }

    public func save(_ session: PerformanceSession) throws {
        let urls = try candidates()
        let target = item(session.id)
        guard urls.contains(where: { $0.lastPathComponent == target.lastPathComponent }) || urls.count < Self.sessionLimit else { throw Failure.full }
        let bytes = try Self.exportJSON(session)
        guard bytes.count <= Self.byteLimit else { throw Failure.invalid }

        let parent = open(directory.path, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC)
        guard parent >= 0 else { throw Failure.invalid }
        defer { close(parent) }
        let temp = ".session-" + UUID().uuidString
        let fd = openat(parent, temp, O_WRONLY | O_CREAT | O_EXCL | O_CLOEXEC, 0o600)
        guard fd >= 0 else { throw Failure.invalid }
        defer { unlinkat(parent, temp, 0) }
        let handle = FileHandle(fileDescriptor: fd, closeOnDealloc: true)
        defer { try? handle.close() }
        try handle.write(contentsOf: bytes)
        try handle.synchronize()
        guard renameat(parent, temp, parent, target.lastPathComponent) == 0 else { throw Failure.invalid }
    }

    public func delete(_ id: UUID) throws {
        guard try candidates().contains(where: { $0.lastPathComponent == item(id).lastPathComponent }) else { throw Failure.invalid }
        try FileManager.default.removeItem(at: item(id))
    }
}
