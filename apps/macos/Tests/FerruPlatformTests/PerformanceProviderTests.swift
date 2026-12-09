import Darwin
import Foundation
import XCTest
@testable import FerruPlatform

final class PerformanceProviderTests: XCTestCase {
    func testAppleSiliconTimebaseAndOverflow() {
        XCTAssertEqual(PerformanceProvider.nanoseconds(48_000, numerator: 125, denominator: 3), 2_000_000)
        XCTAssertEqual(PerformanceProvider.nanoseconds(.max, numerator: 3, denominator: 3), .max)
        XCTAssertNil(PerformanceProvider.nanoseconds(.max, numerator: 3, denominator: 1))
        XCTAssertNil(PerformanceProvider.nanoseconds(3, numerator: 1, denominator: 0))
    }

    func testResidentBytesAndCPUTimeFromThisProcess() throws {
        let first = try XCTUnwrap(PerformanceProvider.counters(getpid()))
        XCTAssertGreaterThan(first.residentBytes, 0)
        XCTAssertGreaterThan(first.startUS, 0)
        XCTAssertGreaterThan(first.cpuTimeNS, 0)
        let second = try XCTUnwrap(PerformanceProvider.counters(getpid()))
        XCTAssertEqual(first.startUS, second.startUS)
        XCTAssertGreaterThanOrEqual(second.cpuTimeNS, first.cpuTimeNS)
        XCTAssertNil(PerformanceProvider.counters(-1))
    }

    func testUnavailableAndAbsentAreDistinct() async {
        let absent = PerformanceProvider(regularPIDs: { [] }, verifiedSession: { _ in nil }, readProcess: { _ in nil })
        let unknown = PerformanceProvider(regularPIDs: { [17] }, verifiedSession: { _ in nil }, readProcess: { _ in nil })
        let a = await absent.sample()
        let b = await unknown.sample()
        XCTAssertEqual(a.playerState, "notRunning")
        XCTAssertEqual(b.playerState, "unavailable")
        XCTAssertNil(a.player)
        XCTAssertNil(b.player)
        await absent.stop()
        await unknown.stop()
    }

    func testRejectsRecycledProcessEvenFollowingSigningCheck() async {
        var epoch: UInt64 = 100
        let provider = PerformanceProvider(regularPIDs: { [17] }, verifiedSession: { _ in
            RobloxSession(pid: 17, bundleURL: URL(fileURLWithPath: "/Applications/Roblox.app"), version: "example")
        }, readProcess: { pid in
            epoch += 1
            return ProcessPerformanceReading(pid: pid, startUS: epoch, cpuTimeNS: 3, residentBytes: 4)
        })
        let reading = await provider.sample()
        XCTAssertEqual(reading.playerState, "unavailable")
        XCTAssertNil(reading.player)
        await provider.stop()
    }

    func testVerifiedPlayerVersionAndSystemPressure() async throws {
        let provider = PerformanceProvider(regularPIDs: { [17] }, verifiedSession: { _ in
            RobloxSession(pid: 17, bundleURL: URL(fileURLWithPath: "/Applications/Roblox.app"), version: "example")
        }, readProcess: { pid in
            ProcessPerformanceReading(pid: pid, startUS: 100, cpuTimeNS: 3, residentBytes: 4)
        })
        let reading = await provider.sample()
        XCTAssertEqual(reading.playerState, "running")
        XCTAssertEqual(reading.player?.pid, 17)
        XCTAssertEqual(reading.playerVersion, "example")
        XCTAssertEqual(reading.ferrublox?.pid, getpid())
        XCTAssertGreaterThan(reading.timestampNS, 0)
        XCTAssertEqual(PerformanceProvider.level(.warning), "warning")
        XCTAssertEqual(PerformanceProvider.level([.normal, .warning]), "unknown")
        await provider.stop()
        let resumed = await provider.sample()
        XCTAssertEqual(resumed.player?.startUS, reading.player?.startUS)
        await provider.stop()
    }
}
