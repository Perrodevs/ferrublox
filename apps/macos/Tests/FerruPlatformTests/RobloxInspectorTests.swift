import Foundation
import XCTest
@testable import FerruPlatform

final class RobloxInspectorTests: XCTestCase {
    private var temporary: URL!

    override func setUpWithError() throws {
        temporary = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: temporary, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try FileManager.default.removeItem(at: temporary)
    }

    func testMissingPlayerAndFFIVersion() {
        let report = RobloxInspector().inspect(candidates: [temporary.appendingPathComponent("absent.app")], isRunning: false)
        XCTAssertTrue(report.installations.isEmpty)
        XCTAssertFalse(report.isRunning)
        XCTAssertEqual(report.engineVersion, "1.0.0-beta.1")
    }

    func testUnrelatedBundleExcludedAndRunningStateIndependent() throws {
        let studio = try makeBundle(id: "com.roblox.RobloxStudio", name: "Studio.app")
        let report = RobloxInspector().inspect(candidates: [studio], isRunning: true)
        XCTAssertTrue(report.installations.isEmpty)
        XCTAssertTrue(report.isRunning)
    }

    func testMetadataArchitecturesAndDeduplication() throws {
        let player = try makeBundle(id: RobloxInspector.playerID, name: "Renamed.app")
        let alias = temporary.appendingPathComponent("alias.app")
        try FileManager.default.createSymbolicLink(at: alias, withDestinationURL: player)
        let report = RobloxInspector().inspect(candidates: [player, player, alias], isRunning: false)
        XCTAssertEqual(report.installations.count, 1)
        let app = try XCTUnwrap(report.installations.first)
        XCTAssertEqual(app.name, "Fixture")
        XCTAssertEqual(app.version, "1.2")
        XCTAssertEqual(app.build, "34")
        XCTAssertEqual(app.architectures, ["arm64"])
        XCTAssertNotEqual(app.signature, .official)
    }

    func testMissingExecutableAndUpdatedMetadata() throws {
        let player = try makeBundle(id: RobloxInspector.playerID, name: "Roblox.app")
        let inspector = RobloxInspector()
        XCTAssertEqual(inspector.inspect(candidates: [player], isRunning: false).installations.first?.build, "34")
        try writeInfo(at: player, id: RobloxInspector.playerID, executable: "../outside", build: "35")
        let app = try XCTUnwrap(inspector.inspect(candidates: [player], isRunning: false).installations.first)
        XCTAssertEqual(app.build, "35")
        XCTAssertEqual(app.architectures, [])
    }

    private func makeBundle(id: String, name: String) throws -> URL {
        let bundle = temporary.appendingPathComponent(name, isDirectory: true)
        let binaries = bundle.appendingPathComponent("Contents/MacOS", isDirectory: true)
        try FileManager.default.createDirectory(at: binaries, withIntermediateDirectories: true)
        try writeInfo(at: bundle, id: id, executable: "Fixture", build: "34")
        // A synthetic little-endian mach_header_64 for ARM64.
        var header = Data([0xcf, 0xfa, 0xed, 0xfe, 0x0c, 0, 0, 1])
        header.append(contentsOf: repeatElement(0, count: 24))
        try header.write(to: binaries.appendingPathComponent("Fixture"))
        return bundle
    }

    private func writeInfo(at bundle: URL, id: String, executable: String, build: String) throws {
        let metadata = [
            "CFBundleIdentifier": id,
            "CFBundleName": "Fixture",
            "CFBundlePackageType": "APPL",
            "CFBundleShortVersionString": "1.2",
            "CFBundleVersion": build,
            "CFBundleExecutable": executable
        ]
        let bytes = try PropertyListSerialization.data(fromPropertyList: metadata, format: .binary, options: 0)
        try bytes.write(to: bundle.appendingPathComponent("Contents/Info.plist"))
    }
}
