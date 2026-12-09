import Darwin
import Foundation
@testable import FerruPlatform
import XCTest

final class ReleaseWorkflowTests: XCTestCase {
    func testRepeatedLocalWorkflows() async throws {
        let clock = ContinuousClock()
        let start = clock.now
        let longRun = ProcessInfo.processInfo.environment["FERRUBLOX_SOAK"] == "1"
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: false)
        defer { try? FileManager.default.removeItem(at: root) }
        let app = root.appendingPathComponent("dev.posho.FerruBlox")
        let profiles = CustomizationEngine(root: app.appendingPathComponent("Customization"))
        let library = ExperienceLibrary(root: app.appendingPathComponent("Library"))
        let archive = PerformanceArchive(support: root)
        let cache = ExperienceMetadataCache(support: root)
        let source = root.appendingPathComponent("fixture.png")
        let png = try XCTUnwrap(Data(base64Encoded: "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR4nGP4PzPxPwAHjQL5TvpVAgAAAABJRU5ErkJggg=="))
        try png.write(to: source)
        let artwork = try profiles.importAsset(kind: .visual, name: "Fixture", from: source)
        await cache.keep(ExperienceMetadata(place: 1, universe: 2, name: "Fixture", creator: nil, fetchedAt: Date()))

        var index = 0
        repeat {
            let place = UInt64(index + 1)
            try autoreleasepool {
                try exerciseProfile(profiles, root: root, artwork: artwork, index: index)
                try exerciseLibrary(library, place: place)
            }
            try await exerciseArchive(archive, root: root)
            let reopened = await cache.values()
            XCTAssertEqual(reopened[1]?.name, "Fixture")

            index += 1
            if longRun {
                if let counters = PerformanceProvider.counters(getpid()) {
                    let elapsed = start.duration(to: clock.now).components.seconds
                    print("SOAK \(elapsed) \(index) \(counters.residentBytes) \(counters.cpuTimeNS)")
                }
                if start.duration(to: clock.now) < .seconds(1_800) { try await Task.sleep(for: .seconds(10)) }
            }
        } while longRun ? start.duration(to: clock.now) < .seconds(1_800) : index < 5

        XCTAssertTrue(try profiles.removeAsset(artwork.id).assets.isEmpty)
    }

    private func exerciseProfile(_ store: CustomizationEngine, root: URL,
                                 artwork: CustomizationEngine.Asset, index: Int) throws {
        let options = CustomizationEngine.Appearance.Bootstrapper.allCases
        let style = CustomizationEngine.Appearance(theme: index.isMultiple(of: 2) ? .light : .dark,
                                                    bootstrapper: options[index % options.count])
        let initial = try store.save(.init(name: "Fixture", appearance: style, fastFlags: "{\"fixture\":1}",
                                           assetIDs: [artwork.id]))
        let backup = try store.backup(initial.id)
        XCTAssertEqual(try store.activate(initial.id).appearance, style)
        XCTAssertEqual(try CustomizationMedia.thumbnail(store.resource(artwork.id), as: .visual).width, 1)

        let file = root.appendingPathComponent("profile.json")
        try store.exportProfile(initial.id, to: file)
        defer { try? FileManager.default.removeItem(at: file) }
        let imported = try store.importProfile(from: file)
        let restored = try store.restore(backup.id)
        XCTAssertEqual(imported.appearance, restored.appearance)
        XCTAssertEqual(imported.fastflags_json, restored.fastflags_json)
        XCTAssertEqual(restored.asset_ids, [artwork.id])
        _ = try store.delete(initial.id)
        _ = try store.delete(imported.id)
        _ = try store.delete(restored.id)
        XCTAssertTrue(try store.deleteBackup(backup.id).backups.isEmpty)
    }

    private func exerciseLibrary(_ library: ExperienceLibrary, place: UInt64) throws {
        let parsed = try ExperienceLibrary.parse("https://www.roblox.com/games/\(place)/fixture")
        XCTAssertEqual(parsed, place)
        _ = try library.favorite(place, enabled: true)
        let collection = try XCTUnwrap(library.createCollection("Fixture").collections.first)
        _ = try library.member(place, of: collection.id, enabled: true)
        _ = try library.history(true)
        let entry = ExperienceLibrary.Entry(place: place, date: Date(), outcome: .cancelled,
                                            playerVerified: false, version: nil)
        XCTAssertEqual(try library.record(entry).history.first?.place_id, place)
        XCTAssertFalse(try library.history(false).history_enabled)
        XCTAssertTrue(try library.clearHistory().history.isEmpty)
        _ = try library.removeCollection(collection.id)
        XCTAssertTrue(try library.favorite(place, enabled: false).favorites.isEmpty)
    }

    private func exerciseArchive(_ archive: PerformanceArchive, root: URL) async throws {
        let points = (0..<5).map { index in
            PerformanceEngine.Point(time: UInt64(index) * 1_000_000_000, cpu: Double(index), rss: 1_024, privateBytes: nil)
        }
        let samples = points.map { LabSample(player: $0, ferrublox: nil, thermal: "nominal", pressure: "normal") }
        let session = try PerformanceSession(title: "Fixture", notes: "", date: Date(), version: "0.1",
                                             intervalSeconds: 1, system: "macOS fixture", samples: samples)
        try await archive.save(session)
        let loaded = try await archive.load()
        XCTAssertEqual(loaded.map(\.id), [session.id])
        XCTAssertEqual(try PerformanceEngine.compare(points, points).duration_seconds.absolute, 0)
        let export = root.appendingPathComponent("session.csv")
        try ConfigurationFiles.writePerformanceExport(Data(session.csv().utf8), to: export)
        defer { try? FileManager.default.removeItem(at: export) }
        try await archive.delete(session.id)
    }
}
