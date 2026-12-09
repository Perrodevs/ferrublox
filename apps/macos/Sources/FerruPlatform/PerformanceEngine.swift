import CFerruBlox
import Foundation

public enum PerformanceEngine {
    public struct Raw: Codable, Sendable {
        public let pid: Int32
        public let start_id: UInt64
        public let monotonic_ns: UInt64
        public let cpu_ns: UInt64?
        public let rss_bytes: UInt64?
        public let private_bytes: UInt64?

        public init(pid: Int32, startID: UInt64, time: UInt64, cpu: UInt64?, rss: UInt64?, privateBytes: UInt64? = nil) {
            self.pid = pid
            start_id = startID
            monotonic_ns = time
            cpu_ns = cpu
            rss_bytes = rss
            private_bytes = privateBytes
        }
    }

    public struct Point: Codable, Sendable, Equatable {
        public let monotonic_ns: UInt64
        public let cpu_percent: Double?
        public let rss_bytes: UInt64?
        public let private_bytes: UInt64?

        public init(time: UInt64, cpu: Double?, rss: UInt64?, privateBytes: UInt64?) {
            monotonic_ns = time
            cpu_percent = cpu
            rss_bytes = rss
            private_bytes = privateBytes
        }

        public func relative(to start: UInt64) -> Point {
            Point(time: monotonic_ns - min(start, monotonic_ns), cpu: cpu_percent, rss: rss_bytes, privateBytes: private_bytes)
        }
    }

    public struct Statistics: Codable, Sendable {
        public let count: Int
        public let mean, median, max: Double
    }

    public struct Summary: Codable, Sendable {
        public let duration_seconds: Double
        public let count: Int
        public let cpu_percent, rss_bytes, private_bytes: Statistics?
    }

    public struct Delta: Decodable, Sendable {
        public let absolute: Double
        public let percent: Double?
    }

    public struct Differences: Decodable, Sendable {
        public let mean, median, max: Delta
    }

    public struct Comparison: Decodable, Sendable {
        public let duration_seconds: Delta
        public let cpu_percent, rss_bytes, private_bytes: Differences?
    }

    private struct Request: Encodable {
        let op: String
        var previous, current: Raw?
        var points, baseline, candidate: [Point]?
    }

    private struct Envelope<T: Decodable>: Decodable {
        let ok: Bool
        let data: T?
    }

    public enum Failure: Error { case unavailable }

    public static func point(previous: Raw?, current: Raw) throws -> Point {
        try request(Request(op: "sample", previous: previous, current: current))
    }

    public static func summary(_ points: [Point]) throws -> Summary {
        try request(Request(op: "summary", points: points))
    }

    public static func compare(_ baseline: [Point], _ candidate: [Point]) throws -> Comparison {
        try request(Request(op: "compare", baseline: baseline, candidate: candidate))
    }

    private static func request<T: Decodable>(_ command: Request) throws -> T {
        let bytes = try JSONEncoder().encode(command)
        let response = bytes.withUnsafeBytes { buffer in
            ferrublox_performance_request(buffer.bindMemory(to: UInt8.self).baseAddress, buffer.count)
        }
        guard let response else { throw Failure.unavailable }
        defer { ferrublox_performance_free(response) }
        let data = Data(bytes: response, count: strlen(response))
        let envelope = try JSONDecoder().decode(Envelope<T>.self, from: data)
        guard envelope.ok, let value = envelope.data else { throw Failure.unavailable }
        return value
    }
}
