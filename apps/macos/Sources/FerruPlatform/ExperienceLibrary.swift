import CFerruBlox
import Foundation

public struct ExperienceLibrary: Sendable {
    public typealias PlaceID = UInt64
    public let root: URL

    public init(root: URL) { self.root = root }

    public static var local: Self {
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return .init(root: support.appendingPathComponent("dev.posho.FerruBlox/Library", isDirectory: true))
    }

    public struct Favorite: Codable, Identifiable, Sendable {
        public let place_id: PlaceID
        public let added_ms: UInt64
        public var id: PlaceID { place_id }
    }

    public struct Collection: Codable, Identifiable, Sendable {
        public let id: String
        public let name: String
        public let place_ids: [PlaceID]
    }

    public enum Outcome: String, Codable, Sendable {
        case started, reused, experience, cancelled, failure
    }

    public struct Entry: Codable, Identifiable, Sendable {
        public let id: String
        public let place_id: PlaceID?
        public let date_ms: UInt64
        public let outcome: Outcome
        public let player_verified: Bool
        public let version: String?
        public let duration_ms: UInt64?
        public let performance_id: String?

        public init(id: UUID = UUID(), place: PlaceID?, date: Date, outcome: Outcome,
                    playerVerified: Bool, version: String?) {
            self.id = id.uuidString.lowercased()
            place_id = place
            date_ms = UInt64(max(date.timeIntervalSince1970 * 1_000, 0))
            self.outcome = outcome
            player_verified = playerVerified
            self.version = version
            duration_ms = nil
            performance_id = nil
        }
    }

    public struct State: Codable, Sendable {
        public let favorites: [Favorite]
        public let collections: [Collection]
        public let history_enabled: Bool
        public let history: [Entry]
    }

    public struct Failure: Error, Decodable, Sendable {
        public let code: String
    }

    public static func parse(_ input: String) throws -> PlaceID {
        let value: Parsed = try request(Command(op: "parse", input: input))
        return value.place_id
    }

    public static func page(_ id: PlaceID) -> URL {
        // Input is numeric. Never open the original pasted URL, query or slug.
        URL(string: "https://www.roblox.com/games/\(id)")!
    }

    public func state() throws -> State { try change("state") }
    public func favorite(_ id: PlaceID, enabled: Bool) throws -> State {
        try change("favorite") { $0.place_id = id; $0.enabled = enabled }
    }
    public func createCollection(_ name: String) throws -> State {
        try change("create_collection") { $0.name = name }
    }
    public func renameCollection(_ id: String, name: String) throws -> State {
        try change("rename_collection") { $0.id = id; $0.name = name }
    }
    public func removeCollection(_ id: String) throws -> State {
        try change("remove_collection") { $0.id = id }
    }
    public func member(_ place: PlaceID, of collection: String, enabled: Bool) throws -> State {
        try change("collection_member") { $0.id = collection; $0.place_id = place; $0.enabled = enabled }
    }
    public func history(_ enabled: Bool) throws -> State {
        try change("set_history") { $0.enabled = enabled }
    }
    public func record(_ entry: Entry) throws -> State {
        try change("record") { $0.entry = entry }
    }
    public func removeHistory(_ id: String) throws -> State {
        try change("remove_history") { $0.id = id }
    }
    public func clearHistory() throws -> State { try change("clear_history") }
    public func associate(_ id: String, session: UUID, milliseconds: UInt64) throws -> State {
        try change("associate_performance") {
            $0.id = id
            $0.performance_id = session.uuidString.lowercased()
            $0.duration_ms = milliseconds
        }
    }
    public func disassociate(_ session: UUID) throws -> State {
        try change("disassociate_performance") { $0.performance_id = session.uuidString.lowercased() }
    }

    private struct Parsed: Decodable { let place_id: PlaceID }
    private struct Reply<Value: Decodable>: Decodable {
        let ok: Bool
        let value: Value?
        let error: Failure?
    }

    private struct Command: Encodable {
        var op: String
        var root: String?
        var input: String?
        var id: String?
        var name: String?
        var place_id: PlaceID?
        var enabled: Bool?
        var entry: Entry?
        var performance_id: String?
        var duration_ms: UInt64?
    }

    private func change(_ operation: String, configure: (inout Command) -> Void = { _ in }) throws -> State {
        var command = Command(op: operation, root: root.path)
        configure(&command)
        return try Self.request(command)
    }

    private static func request<Value: Decodable>(_ command: Command) throws -> Value {
        let request = try JSONEncoder().encode(command)
        let raw = request.withUnsafeBytes { bytes in
            ferrublox_library_request(bytes.bindMemory(to: UInt8.self).baseAddress, bytes.count)
        }
        guard let raw else { throw Failure(code: "bridge") }
        defer { ferrublox_library_free(raw) }
        let bytes = Data(String(cString: raw).utf8)
        let reply = try JSONDecoder().decode(Reply<Value>.self, from: bytes)
        guard reply.ok, let value = reply.value else { throw reply.error ?? Failure(code: "bridge") }
        return value
    }
}
