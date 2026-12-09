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

    fileprivate var hasValidArchiveData: Bool {
        guard !samples.isEmpty, samples.count <= Self.sampleLimit,
              title.count <= 80, notes.count <= 400 else { return false }
        return Self.matches(playerSummary, points: samples.lazy.map(\.player)) &&
            Self.matches(ferrubloxSummary, points: samples.lazy.compactMap(\.ferrublox))
    }

    private static func matches(_ summary: PerformanceEngine.Summary,
                                points: some Sequence<PerformanceEngine.Point>) -> Bool {
        var count = 0
        var first: UInt64?
        var previous: UInt64?
        var cpuCount = 0
        var rssCount = 0
        var privateCount = 0
        let byteLimit = Double(UInt64.max)
        let cpuLimit = 100 * byteLimit
        for point in points {
            if let previous, point.monotonic_ns <= previous { return false }
            count += 1
            if let value = point.cpu_percent {
                guard (0...cpuLimit).contains(value) else { return false }
                cpuCount += 1
            }
            if point.rss_bytes != nil { rssCount += 1 }
            if point.private_bytes != nil { privateCount += 1 }
            if first == nil { first = point.monotonic_ns }
            previous = point.monotonic_ns
        }
        let duration = Double((previous ?? 0) - (first ?? 0)) / 1e9
        let tolerance = max(1e-9, duration * 1e-12)
        return summary.count == count && summary.duration_seconds >= 0 &&
            abs(summary.duration_seconds - duration) <= tolerance &&
            Self.matches(summary.cpu_percent, count: cpuCount, limit: cpuLimit) &&
            Self.matches(summary.rss_bytes, count: rssCount, limit: byteLimit) &&
            Self.matches(summary.private_bytes, count: privateCount, limit: byteLimit)
    }

    private static func matches(_ statistics: PerformanceEngine.Statistics?, count: Int, limit: Double) -> Bool {
        guard let statistics else { return count == 0 }
        // Floating-point accumulation in the shared engine can round just above its upper bound.
        let range = 0...(limit * (1 + 1e-12))
        return count > 0 && statistics.count == count &&
            range.contains(statistics.mean) && range.contains(statistics.median) && range.contains(statistics.max)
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
    private let support: URL

    public init(support: URL) { self.support = support }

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

    private func openDirectory(create: Bool) throws -> Int32? {
        guard support.isFileURL else { throw Failure.invalid }
        guard let base = DirectoryDescriptor.resolved(support, allowMissing: create) else {
            if !create && errno == ENOENT { return nil }
            throw Failure.invalid
        }
        guard !base.pathComponents.contains(where: { part in
            let name = part.lowercased()
            return name.hasSuffix(".app") || name == "roblox" || name.hasPrefix("com.roblox.")
        }) else { throw Failure.invalid }
        let flags = O_RDONLY | O_DIRECTORY | O_CLOEXEC | O_NOFOLLOW
        let parent = DirectoryDescriptor.open(at: base, create: create)
        if parent < 0 {
            if !create && errno == ENOENT { return nil }
            throw Failure.invalid
        }
        defer { close(parent) }
        let product = "dev.posho.FerruBlox"
        if create, mkdirat(parent, product, 0o700) != 0, errno != EEXIST { throw Failure.invalid }
        let app = openat(parent, product, flags)
        if app < 0 {
            if !create && errno == ENOENT { return nil }
            throw Failure.invalid
        }
        defer { close(app) }
        let name = "Performance"
        if create, mkdirat(app, name, 0o700) != 0, errno != EEXIST { throw Failure.invalid }
        let archive = openat(app, name, flags)
        if archive < 0 {
            if !create && errno == ENOENT { return nil }
            throw Failure.invalid
        }
        return archive
    }

    private func item(_ id: UUID) -> String { id.uuidString + ".json" }

    public func load() throws -> [PerformanceSession] { try history().sessions }

    public func history() throws -> History {
        guard let directory = try openDirectory(create: false) else { return History(sessions: [], unreadable: 0) }
        defer { close(directory) }
        let names = try candidates(in: directory)
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let sessions = names.compactMap { name -> PerformanceSession? in
            guard let data = try? read(name, in: directory),
                  let record = try? decoder.decode(Record.self, from: data),
                  record.schema == 1, item(record.session.id) == name,
                  record.session.hasValidArchiveData else { return nil }
            return record.session
        }
        return History(sessions: sessions.sorted { ($0.date, $0.id.uuidString) > ($1.date, $1.id.uuidString) },
                       unreadable: names.count - sessions.count)
    }

    private func candidates(in directory: Int32) throws -> [String] {
        let reader = fcntl(directory, F_DUPFD_CLOEXEC, 0)
        guard reader >= 0 else { throw Failure.invalid }
        guard let stream = fdopendir(reader) else {
            close(reader)
            throw Failure.invalid
        }
        defer { closedir(stream) }

        var records = [String]()
        while true {
            errno = 0
            guard let entry = readdir(stream) else {
                guard errno == 0 else { throw Failure.invalid }
                return records
            }
            let capacity = Int(entry.pointee.d_namlen) + 1
            let name = withUnsafePointer(to: &entry.pointee.d_name) {
                $0.withMemoryRebound(to: CChar.self, capacity: capacity) { String(validatingUTF8: $0) }
            }
            guard let name, name.hasSuffix(".json"), UUID(uuidString: String(name.dropLast(5))) != nil else { continue }
            guard records.count < Self.sessionLimit else { throw Failure.full }
            records.append(name)
        }
    }

    private func read(_ name: String, in directory: Int32) throws -> Data {
        let fd = openat(directory, name, O_RDONLY | O_CLOEXEC | O_NONBLOCK | O_NOFOLLOW)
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
        guard session.hasValidArchiveData, let directory = try openDirectory(create: true) else { throw Failure.invalid }
        defer { close(directory) }
        let records = try candidates(in: directory)
        let target = item(session.id)
        guard records.contains(target) || records.count < Self.sessionLimit else { throw Failure.full }
        let bytes = try Self.exportJSON(session)
        guard bytes.count <= Self.byteLimit else { throw Failure.invalid }

        let temp = ".session-" + UUID().uuidString
        let fd = openat(directory, temp, O_WRONLY | O_CREAT | O_EXCL | O_CLOEXEC, 0o600)
        guard fd >= 0 else { throw Failure.invalid }
        defer { unlinkat(directory, temp, 0) }
        let handle = FileHandle(fileDescriptor: fd, closeOnDealloc: true)
        defer { try? handle.close() }
        try handle.write(contentsOf: bytes)
        try handle.synchronize()
        guard renameat(directory, temp, directory, target) == 0 else { throw Failure.invalid }
    }

    public func delete(_ id: UUID) throws {
        guard let directory = try openDirectory(create: false) else { throw Failure.invalid }
        defer { close(directory) }
        guard unlinkat(directory, item(id), 0) == 0 else { throw Failure.invalid }
    }
}
