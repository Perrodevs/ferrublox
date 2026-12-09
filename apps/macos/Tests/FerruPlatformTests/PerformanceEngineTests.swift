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
