import CFerruBlox
import Foundation

/// JSON bridge to the versioned, platform-independent customization format.
public struct CustomizationEngine: Sendable {
    public static let assetLimit = 1_048_576
    public static let profileLimit = 16 * 1_048_576
    public let root: URL

    public init(root: URL) { self.root = root }

    public static var local: Self {
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return Self(root: support.appendingPathComponent("dev.posho.FerruBlox/Customization", isDirectory: true))
    }

    public struct Appearance: Codable, Equatable, Sendable {
        public enum Theme: String, Codable, CaseIterable, Sendable { case system, light, dark }
        public enum Accent: String, Codable, CaseIterable, Sendable { case orange, blue, teal, violet }
        public enum Density: String, Codable, CaseIterable, Sendable { case standard, compact }
        public enum Bootstrapper: String, Codable, CaseIterable, Sendable { case fluent, classic, midnight, minimal, retro }

        public var theme: Theme
        public var accent: Accent
        public var density: Density
        public var reduce_motion: Bool
        public var bootstrapper: Bootstrapper

        public init(theme: Theme = .system, accent: Accent = .orange, density: Density = .standard,
                    reduceMotion: Bool = false, bootstrapper: Bootstrapper = .fluent) {
            self.theme = theme
            self.accent = accent
            self.density = density
            self.reduce_motion = reduceMotion
            self.bootstrapper = bootstrapper
        }
    }

    public enum ResourceKind: String, Codable, CaseIterable, Sendable { case cursor, sound, visual }

    public struct Summary: Decodable, Sendable, Identifiable {
        public let id: String
        public let name: String
        public let preset: Bool
    }

    public struct Profile: Decodable, Sendable, Identifiable {
        public let id: String
        public let name: String
        public let preset: Bool
        public let appearance: Appearance
        public let fastflags_json: String?
        public let asset_ids: [String]
        public let notes: String
    }

    public struct Asset: Decodable, Sendable, Identifiable {
        public let id: String
        public let kind: ResourceKind
        public let name: String
        public let format: String
        public let size: Int
    }

    public struct Backup: Decodable, Sendable, Identifiable {
        public let id: String
        public let name: String
    }

    public struct State: Decodable, Sendable {
        public let active_id: String
        public let profiles: [Summary]
        public let assets: [Asset]
        public let backups: [Backup]
    }

    public struct Failure: Error, Decodable, Sendable {
        public let code: String
        public init(code: String) { self.code = code }
    }

    public struct Edit: Sendable {
        public var name: String
        public var appearance: Appearance
        public var fastFlags: String?
        public var assetIDs: [String]
        public var notes: String

        public init(name: String, appearance: Appearance, fastFlags: String? = nil, assetIDs: [String] = [], notes: String = "") {
            self.name = name
            self.appearance = appearance
            self.fastFlags = fastFlags
            self.assetIDs = assetIDs
            self.notes = notes
        }
    }

    public func state() throws -> State { try request("state") }

    public func profile(_ id: String) throws -> Profile { try request("profile") { $0.id = id } }

    public func save(_ edit: Edit, id: String? = nil) throws -> Profile {
        try request(id == nil ? "create" : "update") {
            $0.id = id
            $0.name = edit.name
            $0.appearance = edit.appearance
            $0.fastflags_json = edit.fastFlags
            $0.asset_ids = edit.assetIDs
            $0.notes = edit.notes
        }
    }

    public func rename(_ id: String, name: String) throws -> Profile {
        try request("rename") { $0.id = id; $0.name = name }
    }

    public func duplicate(_ id: String, name: String) throws -> Profile {
        try request("duplicate") { $0.id = id; $0.name = name }
    }

    public func activate(_ id: String) throws -> Profile { try request("activate") { $0.id = id } }

    public func delete(_ id: String) throws -> State { try request("delete") { $0.id = id } }

    public func reset(_ id: String) throws -> Profile { try request("restore_defaults") { $0.id = id } }

    public func backup(_ id: String) throws -> Backup { try request("backup") { $0.id = id } }

    public func restore(_ id: String) throws -> Profile { try request("restore_backup") { $0.id = id } }

    public func deleteBackup(_ id: String) throws -> State { try request("delete_backup") { $0.id = id } }

    public func removeAsset(_ id: String) throws -> State { try request("delete_asset") { $0.id = id } }

    public func importAsset(kind: ResourceKind, name: String, from url: URL) throws -> Asset {
        let data = try ConfigurationFiles.readBytes(from: url, limit: Self.assetLimit)
        try CustomizationMedia.validate(data, as: kind)
        return try request("import_asset") {
            $0.kind = kind
            $0.name = name
            $0.bytes_hex = Self.hex(data)
        }
    }

    public func resource(_ id: String) throws -> Data {
        let reply: AssetBytes = try request("asset") { $0.id = id }
        return try Self.bytes(reply.bytes_hex)
    }

    public func importProfile(from url: URL) throws -> Profile {
        let data = try ConfigurationFiles.readBytes(from: url, limit: Self.profileLimit)
        guard let json = String(data: data, encoding: .utf8),
              let document = try? JSONDecoder().decode(PortableAssets.self, from: data),
              document.schema == 1, document.assets.count <= 6 else {
            throw Failure(code: "invalid_profile")
        }
        for item in document.assets {
            try CustomizationMedia.validate(Self.bytes(item.bytes_hex), as: item.kind)
        }
        return try request("import_profile") { $0.json = json }
    }

    public func exportProfile(_ id: String, to url: URL) throws {
        let reply: PortableJSON = try request("export_profile") { $0.id = id }
        try ConfigurationFiles.write(Data(reply.json.utf8), to: url, extensions: ["json"], byteLimit: Self.profileLimit)
    }

    private struct PortableJSON: Decodable { let json: String }
    private struct AssetBytes: Decodable { let bytes_hex: String }
    private struct PortableAssets: Decodable {
        let schema: Int
        let assets: [Item]
        struct Item: Decodable {
            let kind: ResourceKind
            let bytes_hex: String
        }
    }

    private struct Command: Encodable {
        let op: String
        let root: String
        var id: String?
        var name: String?
        var appearance: Appearance?
        var fastflags_json: String?
        var asset_ids: [String]?
        var notes: String?
        var kind: ResourceKind?
        var bytes_hex: String?
        var json: String?
    }

    private struct Reply<Value: Decodable>: Decodable {
        let ok: Bool
        let value: Value?
        let error: Failure?
    }

    private func request<Value: Decodable>(_ operation: String, configure: (inout Command) -> Void = { _ in }) throws -> Value {
        var command = Command(op: operation, root: root.path)
        configure(&command)
        let request = try JSONEncoder().encode(command)
        let pointer = request.withUnsafeBytes { bytes in
            ferrublox_customization_request(bytes.bindMemory(to: UInt8.self).baseAddress, bytes.count)
        }
        guard let pointer else { throw Failure(code: "bridge") }
        defer { ferrublox_customization_free(pointer) }
        let data = Data(String(cString: pointer).utf8)
        guard let reply = try? JSONDecoder().decode(Reply<Value>.self, from: data) else { throw Failure(code: "bridge") }
        guard reply.ok, let value = reply.value else { throw reply.error ?? Failure(code: "bridge") }
        return value
    }

    private static func hex(_ data: Data) -> String {
        let symbols = Array("0123456789abcdef".utf8)
        var encoded = [UInt8]()
        encoded.reserveCapacity(data.count * 2)
        for byte in data {
            encoded.append(symbols[Int(byte >> 4)])
            encoded.append(symbols[Int(byte & 0x0F)])
        }
        return String(decoding: encoded, as: UTF8.self)
    }

    private static func bytes(_ hex: String) throws -> Data {
        let length = hex.utf8.count
        guard length.isMultiple(of: 2), length <= assetLimit * 2 else {
            throw Failure(code: "invalid_asset")
        }
        func digit(_ byte: UInt8) -> UInt8? {
            switch byte {
            case 48...57: return byte - 48
            case 97...102: return byte - 87
            default: return nil
            }
        }
        var output = Data(capacity: length / 2)
        var input = hex.utf8.makeIterator()
        while let first = input.next() {
            guard let second = input.next(), let high = digit(first), let low = digit(second) else {
                throw Failure(code: "invalid_asset")
            }
            output.append(high << 4 | low)
        }
        return output
    }
}
