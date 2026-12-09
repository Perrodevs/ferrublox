import Foundation
import XCTest
@testable import FerruPlatform

final class PerformanceEngineTests: XCTestCase {
    func testCPUIncarnationAndPortableComparisonThroughABI() throws {
        let zero = PerformanceEngine.Raw(pid: 17, startID: 9, time: 1_000_000_000, cpu: 1_400_000_000, rss: 123)
        let next = PerformanceEngine.Raw(pid: 17, startID: 9, time: 2_000_000_000, cpu: 1_900_000_000, rss: 300)
        let reused = PerformanceEngine.Raw(pid: 17, startID: 10, time: 3_000_000_000, cpu: 2_200_000_000, rss: 490)
        let first = try PerformanceEngine.point(previous: nil, current: zero)
        let second = try PerformanceEngine.point(previous: zero, current: next)
        let third = try PerformanceEngine.point(previous: next, current: reused)
        XCTAssertNil(first.cpu_percent)
        XCTAssertEqual(second.cpu_percent, 50)
        XCTAssertNil(third.cpu_percent)
        let stats = try PerformanceEngine.summary([first, second, third])
        XCTAssertEqual(stats.count, 3)
        XCTAssertEqual(stats.duration_seconds, 2)
        XCTAssertEqual(stats.rss_bytes?.median, 300)
        XCTAssertEqual(try PerformanceEngine.compare([first, second], [first, second, third]).duration_seconds.absolute, 1)
    }

    func testSaveReloadRenameExportAndRemove() async throws {
        let temporary = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: temporary) }
        let archive = PerformanceArchive(support: temporary)
        let point = PerformanceEngine.Point(time: 0, cpu: nil, rss: 67_108_864, privateBytes: nil)
        var session = try PerformanceSession(title: "Control", notes: "Desktop", date: Date(),
            version: "0.750", intervalSeconds: 2, system: "macOS 27",
            samples: [LabSample(player: point, ferrublox: nil, thermal: "nominal", pressure: "normal")])
        try await archive.save(session)
        let anew = PerformanceArchive(support: temporary)
        let loaded = try await anew.load()
        XCTAssertEqual(loaded.map(\.id), [session.id])
        XCTAssertEqual(loaded.first?.samples.first?.player.rss_bytes, 67_108_864)
        session.title = "Edited"
        try await anew.save(session)
        let renamed = try await anew.load()
        XCTAssertEqual(renamed.first?.title, "Edited")
        let output = try PerformanceArchive.exportJSON(session)
        let json = try XCTUnwrap(JSONSerialization.jsonObject(with: output) as? [String: Any])
        XCTAssertEqual(json["schema"] as? Int, 1)
        XCTAssertFalse(String(decoding: output, as: UTF8.self).contains("start_id"))
        XCTAssertTrue(session.csv().contains("0.0,,67108864,,,,nominal,normal"))
        let url = temporary.appendingPathComponent("session.csv")
        try ConfigurationFiles.writePerformanceExport(Data(session.csv().utf8), to: url)
        XCTAssertThrowsError(try ConfigurationFiles.writePerformanceExport(Data(), to: url))
        try await anew.delete(session.id)
        let empty = try await anew.load()
        XCTAssertTrue(empty.isEmpty)
    }

    func testArchiveRejectsCorruptDerivedDurationAndKeepsValidSessions() async throws {
        let temporary = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: temporary) }
        let archive = PerformanceArchive(support: temporary)
        let point = PerformanceEngine.Point(time: 0, cpu: nil, rss: 45, privateBytes: nil)
        let sample = LabSample(player: point, ferrublox: nil, thermal: "nominal", pressure: "normal")
        let first = try PerformanceSession(title: "First", notes: "", date: Date(), version: "0.748",
            intervalSeconds: 2, system: "Fixture", samples: [sample])
        let second = try PerformanceSession(title: "Second", notes: "", date: Date(), version: "0.748",
            intervalSeconds: 2, system: "Fixture", samples: [sample])
        try await archive.save(first)
        try await archive.save(second)
        let directory = temporary.appendingPathComponent("dev.posho.FerruBlox/Performance")
        let filename = directory.appendingPathComponent(first.id.uuidString + ".json")
        let bytes = try Data(contentsOf: filename)
        var document = try XCTUnwrap(JSONSerialization.jsonObject(with: bytes) as? [String: Any])
        var record = try XCTUnwrap(document["session"] as? [String: Any])
        var summary = try XCTUnwrap(record["playerSummary"] as? [String: Any])
        summary["duration_seconds"] = 1e30
        record["playerSummary"] = summary
        document["session"] = record
        try JSONSerialization.data(withJSONObject: document).write(to: filename, options: .atomic)
        let history = try await archive.history()
        XCTAssertEqual(history.unreadable, 1)
        XCTAssertEqual(history.sessions.map(\.id), [second.id])
        XCTAssertTrue(FileManager.default.fileExists(atPath: filename.path))
    }

    func testArchiveDeleteDoesNotRemoveDirectories() async throws {
        let temporary = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: temporary) }
        let archive = PerformanceArchive(support: temporary)
        let id = UUID()
        let directory = temporary.appendingPathComponent("dev.posho.FerruBlox/Performance/" + id.uuidString + ".json")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let evidence = directory.appendingPathComponent("keep.txt")
        try Data("fixture".utf8).write(to: evidence)
        do {
            try await archive.delete(id)
            XCTFail("Removed a directory instead of a session file")
        } catch PerformanceArchive.Failure.invalid {
            XCTAssertEqual(try Data(contentsOf: evidence), Data("fixture".utf8))
        }
    }

    func testSessionArchiveRejectsLinkedDirectory() async throws {
        let temporary = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let app = temporary.appendingPathComponent("dev.posho.FerruBlox")
        let target = temporary.appendingPathComponent("destination")
        try FileManager.default.createDirectory(at: target, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: temporary) }
        try FileManager.default.createSymbolicLink(at: app, withDestinationURL: target)
        do {
            _ = try await PerformanceArchive(support: temporary).load()
            XCTFail("Accepted an app directory linked to another destination")
        } catch PerformanceArchive.Failure.invalid {
            XCTAssertFalse(FileManager.default.fileExists(atPath: target.appendingPathComponent("Performance").path))
        }
    }
}
