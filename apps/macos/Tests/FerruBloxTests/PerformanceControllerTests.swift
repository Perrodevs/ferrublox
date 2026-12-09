@testable import FerruBlox
@testable import FerruPlatform
import XCTest

@MainActor
final class PerformanceControllerTests: XCTestCase {
    func testLiveViewKeepsArchiveUnloadedAndHistoryReleasesIt() async throws {
        let directory = try temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let archive = PerformanceArchive(support: directory)
        let fixture = SampleSource()
        let monitor = controller(archive, source: fixture)
        let series = [LabSample(player: PerformanceEngine.Point(time: 0, cpu: nil, rss: 640_000, privateBytes: nil),
                                ferrublox: nil, thermal: "nominal", pressure: "normal")]
        let saved = try PerformanceSession(title: "Archive fixture", notes: "", date: Date(), version: "Fixture",
                                           intervalSeconds: 1, system: "Fixture", samples: series)
        try await archive.save(saved)

        monitor.setVisible(true)
        try await waitUntil { monitor.latest != nil }
        XCTAssertTrue(monitor.sessions.isEmpty)
        XCTAssertFalse(monitor.busy)

        monitor.setVisible(false)
        monitor.setHistoryVisible(true)
        try await waitUntil { monitor.sessions.count == 1 && !monitor.busy }
        XCTAssertEqual(monitor.sessions.first?.id, saved.id)
        monitor.setHistoryVisible(false)
        XCTAssertTrue(monitor.sessions.isEmpty)

        monitor.setHistoryVisible(true)
        monitor.setHistoryVisible(false)
        try await waitUntil { !monitor.busy }
        XCTAssertTrue(monitor.sessions.isEmpty)
    }

    func testRecordingContinuesOutsideLiveAndEndsWhenFixtureDisappears() async throws {
        let directory = try temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let fixture = SampleSource()
        let monitor = controller(PerformanceArchive(support: directory), source: fixture)
        monitor.interval = 1
        monitor.setVisible(true)
        try await waitUntil { monitor.latest?.player != nil }
        monitor.start()
        try await waitUntil { monitor.captured == 1 }
        monitor.setVisible(false)
        XCTAssertTrue(monitor.live.isEmpty)
        XCTAssertNil(monitor.latest)
        try await waitUntil { monitor.captured == 2 }
        await fixture.disconnect()
        try await waitUntil { monitor.phase == .stopped }
        XCTAssertEqual(monitor.pending?.samples.count, 2)
        XCTAssertEqual(monitor.issue, "playerStopped")
        XCTAssertTrue(monitor.live.isEmpty)
        XCTAssertNil(monitor.pending?.samples.first?.player.cpu_percent)
        XCTAssertNotNil(monitor.pending?.samples.last?.player.cpu_percent)
    }

    private func temporaryDirectory() throws -> URL {
        let path = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: path, withIntermediateDirectories: false)
        return path
    }

    private func controller(_ archive: PerformanceArchive, source: SampleSource) -> PerformanceController {
        PerformanceController(archive: archive, sample: { await source.next() }, stopSampling: {})
    }

    private func waitUntil(_ predicate: () -> Bool) async throws {
        let deadline = ContinuousClock.now + .seconds(4)
        while !predicate() {
            guard ContinuousClock.now < deadline else {
                throw CocoaError(.userCancelled)
            }
            try await Task.sleep(for: .milliseconds(15))
        }
    }

    private actor SampleSource {
        private var ticks: UInt64 = 0
        private var connected = true

        func disconnect() { connected = false }

        func next() -> PerformanceReading {
            ticks += 1
            let player = connected ? ProcessPerformanceReading(pid: 123, startUS: 1,
                                                               cpuTimeNS: ticks * 500_000_000, residentBytes: 1_024_000) : nil
            return PerformanceReading(timestampNS: ticks * 1_000_000_000, player: player,
                                      playerVersion: connected ? "Fixture" : nil, playerState: connected ? "running" : "notRunning",
                                      ferrublox: nil, thermal: "nominal", pressure: "normal")
        }
    }
}
