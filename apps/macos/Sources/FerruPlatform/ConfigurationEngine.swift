import CFerruBlox
import Foundation

public struct ConfigurationEngine: Sendable {
    public static let maxDocumentBytes = 1_048_576
    public let store: URL

    public init(store: URL) {
        self.store = store
    }

    public static var local: Self {
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return Self(store: support.appendingPathComponent("dev.posho.FerruBlox/Config", isDirectory: true))
    }

    public struct Draft: Codable, Equatable, Sendable {
        public let revision: String
        public let json: String
        public let exists: Bool
        public let valid: Bool
    }

    public struct Backup: Decodable, Identifiable, Sendable {
        public let id: String
        public let created_ms: UInt64
        public let revision: String
        public var date: Date { Date(timeIntervalSince1970: Double(created_ms) / 1000) }
    }

    public struct Failure: Error, Decodable, Sendable {
        public let code: String
    }

    public struct Catalog: Decodable, Sendable {
        public let version: String
        public let entries: [Entry]
    }

    public struct Entry: Decodable, Identifiable, Sendable {
        public let id: String
        public let type: String
        public let category: String
        public let name: String
        public let name_en: String
        public let description: String
        public let description_en: String
        public let source: URL
        public let verified: String
        public let compatibility: String
        public let evidence: String
        public let evidence_en: String
        public let restart: Bool?
    }

    public struct Change: Identifiable, Sendable {
        public var id: String { key }
        public let key: String
        public let kind: String
        public let before: String?
        public let after: String?
    }

    public enum Value: Encodable, Sendable {
        case boolean(Bool), integer(Int64), string(String)

        public func encode(to encoder: Encoder) throws {
            var container = encoder.singleValueContainer()
            switch self {
            case .boolean(let value): try container.encode(value)
            case .integer(let value): try container.encode(value)
            case .string(let value): try container.encode(value)
            }
        }
    }

    private struct Request: Encodable {
        let op: String
        var store: String?
        var expected: String?
        var json: String?
        var base: String?
        var id: String?
        var key: String?
        var value: Value?
    }

    private struct Envelope<Payload: Decodable>: Decodable {
        let ok: Bool
        let data: Payload?
        let error: Failure?
    }

    private struct TextPayload: Decodable { let json: String }
    private struct BackupPayload: Decodable { let backups: [Backup] }

    public func state() throws -> Draft { try request(Request(op: "state", store: store.path)) }
    public func catalog() throws -> Catalog { try request(Request(op: "catalog")) }
    public func parse(_ json: String) throws -> String {
        try request(Request(op: "parse", json: json), as: TextPayload.self).json
    }
    public func export(_ json: String) throws -> String {
        try request(Request(op: "export", json: json), as: TextPayload.self).json
    }
    public func edit(_ json: String, key: String, value: Value?) throws -> String {
        try request(Request(op: "edit", json: json, key: key, value: value), as: TextPayload.self).json
    }
    public func save(_ json: String, expected: String) throws -> Draft {
        try request(Request(op: "save", store: store.path, expected: expected, json: json))
    }
    public func backups() throws -> [Backup] {
        try request(Request(op: "backups", store: store.path), as: BackupPayload.self).backups
    }
    public func backup(expected: String) throws -> [Backup] {
        try request(Request(op: "backup", store: store.path, expected: expected), as: BackupPayload.self).backups
    }
    public func restore(id: String, expected: String) throws -> Draft {
        try request(Request(op: "restore", store: store.path, expected: expected, id: id))
    }
    public func compare(base: String, json: String) throws -> [Change] {
        let payload = try request(Request(op: "compare", json: json, base: base), as: ChangePayload.self)
        return payload.changes.map {
            Change(key: $0.key, kind: $0.kind, before: preview($0.before_json), after: preview($0.after_json))
        }
    }

    private func preview(_ json: String?) -> String? {
        guard let json else { return nil }
        return json.count > 400 ? String(json.prefix(400)) + "…" : json
    }

    private struct ChangePayload: Decodable {
        let changes: [EntryChange]
        struct EntryChange: Decodable {
            let key: String
            let kind: String
            let before_json: String?
            let after_json: String?
        }
    }

    private func request<T: Decodable>(_ command: Request, as type: T.Type = T.self) throws -> T {
        let envelope = try decode(Envelope<T>.self, raw(command))
        guard envelope.ok, let result = envelope.data else { throw envelope.error ?? Failure(code: "bridge") }
        return result
    }

    private func decode<T: Decodable>(_ type: T.Type, _ data: Data) throws -> T {
        do { return try JSONDecoder().decode(type, from: data) }
        catch { throw Failure(code: "bridge") }
    }

    private func raw(_ command: Request) throws -> Data {
        let inputs = [command.json, command.base].compactMap { $0 }
        guard inputs.allSatisfy({ $0.utf8.count <= Self.maxDocumentBytes }) else {
            throw Failure(code: "too_large")
        }
        let bytes = try JSONEncoder().encode(command)
        let result = bytes.withUnsafeBytes { data in
            ferrublox_config_request(data.bindMemory(to: UInt8.self).baseAddress, data.count)
        }
        guard let result else { throw Failure(code: "bridge") }
        defer { ferrublox_config_free(result) }
        return Data(String(cString: result).utf8)
    }
}
