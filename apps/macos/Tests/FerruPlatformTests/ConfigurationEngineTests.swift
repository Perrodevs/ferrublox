import Foundation
import XCTest
@testable import FerruPlatform

final class ConfigurationEngineTests: XCTestCase {
    private var root: URL!
    private var engine: ConfigurationEngine!

    override func setUpWithError() throws {
        root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        engine = ConfigurationEngine(store: root.appendingPathComponent("dev.posho.FerruBlox/Config"))
    }

    override func tearDownWithError() throws {
        try FileManager.default.removeItem(at: root)
    }

    func testBridgeDraftConflictAndRestore() throws {
        let baseline = try engine.state()
        XCTAssertFalse(baseline.exists)
        let original = #"{"Unlisted":{"raw":184467440737095516160}}"#
        let first = try engine.save(original, expected: baseline.revision)
        let edited = try engine.edit(first.json, key: "FFlagDebugSkyGray", value: .boolean(true))
        XCTAssertTrue(edited.contains("184467440737095516160"))
        let preview = try engine.compare(base: first.json, json: edited)
        XCTAssertEqual(preview.map(\.key), ["FFlagDebugSkyGray"])
        XCTAssertEqual(preview.first?.after, "true")
        let second = try engine.save(edited, expected: first.revision)
        XCTAssertThrowsError(try engine.save("{}", expected: first.revision)) {
            XCTAssertEqual(($0 as? ConfigurationEngine.Failure)?.code, "external_change")
        }
        let backup = try XCTUnwrap(engine.backups().first { $0.revision == first.revision })
        let restored = try engine.restore(id: backup.id, expected: second.revision)
        XCTAssertEqual(restored.json, first.json)
    }

    func testPreviewDoesNotRoundOrHideNestedValues() throws {
        let change = try XCTUnwrap(engine.compare(
            base: #"{"Unlisted":{"scalar":184467440737095516160}}"#,
            json: #"{"Unlisted":{"scalar":184467440737095516161}}"#
        ).first)
        XCTAssertEqual(change.before, #"{"scalar":184467440737095516160}"#)
        XCTAssertEqual(change.after, #"{"scalar":184467440737095516161}"#)
    }

    func testBridgeCatalogAndTypedValidation() throws {
        let catalog = try engine.catalog()
        XCTAssertFalse(catalog.entries.isEmpty)
        let entry = try XCTUnwrap(catalog.entries.first { $0.id == "FFlagDebugSkyGray" })
        XCTAssertEqual(entry.type, "boolean")
        XCTAssertEqual(entry.compatibility, "experimental")
        XCTAssertThrowsError(try engine.parse(#"{"FFlagDebugSkyGray":12}"#)) {
            XCTAssertEqual(($0 as? ConfigurationEngine.Failure)?.code, "invalid_type")
        }
    }

    func testExplicitExportNeverOverwritesOrTouchesAppBundle() throws {
        let local = root.appendingPathComponent("draft.json")
        try ConfigurationFiles.write("{}", to: local)
        XCTAssertEqual(try ConfigurationFiles.read(from: local), "{}")
        XCTAssertThrowsError(try ConfigurationFiles.write(#"{"other":true}"#, to: local))
        let bundle = root.appendingPathComponent("Example.app")
        try FileManager.default.createDirectory(at: bundle, withIntermediateDirectories: false)
        let alias = root.appendingPathComponent("alias")
        try FileManager.default.createSymbolicLink(at: alias, withDestinationURL: bundle)
        XCTAssertThrowsError(try ConfigurationFiles.write("{}", to: alias.appendingPathComponent("draft.json")))
        XCTAssertEqual(try ConfigurationFiles.read(from: local), "{}")
    }
}
