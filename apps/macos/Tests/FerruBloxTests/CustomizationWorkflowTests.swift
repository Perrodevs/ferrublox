@testable import FerruBlox
import FerruPlatform
import XCTest

@MainActor
final class CustomizationWorkflowTests: XCTestCase {
    func testStagingEmptyProfileDraftBeforeOpeningEditorPreservesSavedDocument() async throws {
        let support = try temporarySupport()
        defer { try? FileManager.default.removeItem(at: support) }
        let flags = ConfigurationEngine(store: support.appendingPathComponent("dev.posho.FerruBlox/Config"))
        let revision = try flags.state().revision
        let saved = try flags.save("{\"saved\":true}", expected: revision)
        let session = FastFlagsSession(engine: flags)

        XCTAssertTrue(session.stageProfileDraft("{}"))
        session.open { _ in }
        let deadline = ContinuousClock.now + .seconds(2)
        while session.busy && ContinuousClock.now < deadline { try await Task.sleep(for: .milliseconds(12)) }
        XCTAssertFalse(session.busy)
        XCTAssertEqual(session.document, "{}")
        XCTAssertEqual(session.pendingJSON, "{}")
        XCTAssertEqual(try flags.state(), saved)
    }

    func testActivatingPortableAppearanceDoesNotChangeSavedFastFlags() throws {
        let support = try temporarySupport()
        defer { try? FileManager.default.removeItem(at: support) }
        let flags = ConfigurationEngine(store: support.appendingPathComponent("dev.posho.FerruBlox/Config"))
        let expected = try flags.save("{\"old\":true}", expected: flags.state().revision)
        let library = CustomizationEngine(root: support.appendingPathComponent("dev.posho.FerruBlox/Customization"))
        let style = CustomizationEngine.Appearance(theme: .dark, accent: .violet, density: .compact,
                                                   reduceMotion: true, bootstrapper: .retro)
        let profile = try library.save(.init(name: "Fixture", appearance: style, fastFlags: "{\"new\":true}"))
        XCTAssertEqual(try library.activate(profile.id).appearance, style)
        XCTAssertEqual(try library.state().active_id, profile.id)
        XCTAssertEqual(try flags.state(), expected)
    }

    private func temporarySupport() throws -> URL {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: false)
        return directory
    }
}
