@testable import FerruBlox
import FerruPlatform
import XCTest

final class BootstrapperThemeTests: XCTestCase {
    func testThemeIdentifiersRoundTripAndDisplayDistinctNames() {
        let keys = ["fluent", "classic", "midnight", "minimal", "retro"]
        XCTAssertEqual(BootstrapperTheme.allCases.map(\.rawValue), keys)
        XCTAssertEqual(Set(BootstrapperTheme.allCases.map { $0.title(.es) }).count, keys.count)
        for key in keys {
            XCTAssertEqual(BootstrapperTheme(rawValue: key)?.rawValue, key)
        }
    }

    func testPreviewStagesHaveNoOutcomeAndCanCancelOnlyBeforeDispatch() {
        XCTAssertEqual(BootstrapperSample.detection.stage, .detecting)
        XCTAssertEqual(BootstrapperSample.validation.stage, .validating)
        XCTAssertEqual(BootstrapperSample.dispatch.stage, .dispatching(version: BootstrapperSample.version))
        XCTAssertEqual(BootstrapperSample.identification.stage, .identifying(version: BootstrapperSample.version))
        XCTAssertEqual(BootstrapperSample.allCases.filter(\.canCancel), [.detection, .validation])
        for sample in BootstrapperSample.allCases where sample.stage != nil {
            XCTAssertNil(sample.outcome)
        }
    }

    func testCompletedPreviewsHaveOutcomesAndNoLiveStage() {
        let expected: [(BootstrapperSample, String)] = [
            (.success, "Roblox opened"),
            (.failure, "An official copy of Roblox Player could not be verified."),
            (.cancelled, "Launch cancelled")
        ]
        for (sample, label) in expected {
            XCTAssertNil(sample.stage)
            XCTAssertEqual(sample.outcome?.title(.en), label)
        }
    }
}
