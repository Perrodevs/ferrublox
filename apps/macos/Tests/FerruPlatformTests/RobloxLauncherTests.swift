import Foundation
import XCTest
@testable import FerruPlatform

private final class FakePlayer {
    let url = URL(fileURLWithPath: "/Applications/Roblox.app", isDirectory: true)
    var installed = true
    var signature = RobloxSignature.official
    var players = [ObservedPlayer]()
    var sent = [(bundle: URL, experience: URL?)]()
    var handler: (() async throws -> Int32)?

    func observed(_ pid: Int32, regular: Bool = true) -> ObservedPlayer {
        ObservedPlayer(pid: pid, session: RobloxSession(pid: pid, bundleURL: url, version: "1"), isRegular: regular)
    }

    var workspace: PlayerWorkspace {
        PlayerWorkspace(
            candidates: { [self.url] },
            installation: { _ in
                guard self.installed else { return nil }
                return RobloxInstallation(url: self.url, name: "Roblox", version: "1", build: "2", architectures: ["arm64"], signature: self.signature)
            },
            processes: { self.players },
            open: { bundle, experience in
                self.sent.append((bundle, experience))
                if let handler = self.handler { return try await handler() }
                self.players = [self.observed(123)]
                return 123
            },
            confirmationAttempts: 1
        )
    }
}

private actor DispatchGate {
    var entered = false
    var continuation: CheckedContinuation<Void, Never>?

    func hold() async {
        entered = true
        await withCheckedContinuation { continuation = $0 }
    }

    func release() {
        continuation?.resume()
    }
}

final class RobloxLauncherTests: XCTestCase {
    func testHomeTargetsOfficialBundleAndConfirmsPID() async throws {
        let world = FakePlayer()
        let launcher = RobloxLauncher(workspace: world.workspace)
        let result = try await launcher.launch { _ in }
        XCTAssertEqual(result.session.pid, 123)
        XCTAssertFalse(result.reused)
        XCTAssertGreaterThanOrEqual(result.duration, 0)
        XCTAssertEqual(world.sent.count, 1)
        XCTAssertEqual(world.sent.first?.bundle, world.url)
        XCTAssertNil(world.sent.first?.experience)
        world.players = []
        let active = await launcher.activeSession()
        XCTAssertNil(active)
    }

    func testRunningSessionReceivesCanonicalExperience() async throws {
        let world = FakePlayer()
        world.players = [world.observed(123)]
        let result = try await RobloxLauncher(workspace: world.workspace).launch(placeID: "0001818") { _ in }
        XCTAssertTrue(result.reused)
        XCTAssertEqual(world.sent.first?.experience?.absoluteString, "roblox://placeId=1818")
        XCTAssertEqual(world.sent.first?.bundle, world.url)
    }

    func testInvalidRequestsAndUntrustedBundleNeverDispatch() async {
        let world = FakePlayer()
        let launcher = RobloxLauncher(workspace: world.workspace)
        for input in ["", "-3", "roblox://placeId=4", "3&foo=4", "9223372036854775808"] {
            await expect(.invalidPlaceID) { _ = try await launcher.launch(placeID: input) { _ in } }
        }
        world.installed = false
        await expect(.notInstalled) { _ = try await launcher.launch { _ in } }
        world.installed = true
        world.signature = .validOtherPublisher
        await expect(.untrusted) { _ = try await launcher.launch { _ in } }
        XCTAssertTrue(world.sent.isEmpty)
    }

    func testUnverifiedProcessBlocksDispatchAndResult() async {
        let world = FakePlayer()
        let unknown = ObservedPlayer(pid: 7, session: nil, isRegular: true)
        world.players = [unknown]
        let launcher = RobloxLauncher(workspace: world.workspace)
        await expect(.conflictingProcess) { _ = try await launcher.launch { _ in } }
        XCTAssertTrue(world.sent.isEmpty)
        world.players = []
        world.handler = {
            world.players = [unknown]
            return 7
        }
        await expect(.unconfirmed) { _ = try await launcher.launch { _ in } }
    }

    func testAccessoryIsInactiveAndHandoffConfirmsRegularReplacement() async throws {
        let world = FakePlayer()
        world.players = [world.observed(9, regular: false)]
        let launcher = RobloxLauncher(workspace: world.workspace)
        let initialSession = await launcher.activeSession()
        XCTAssertNil(initialSession)
        world.handler = { 9 }
        await expect(.unconfirmed) { _ = try await launcher.launch { _ in } }
        world.handler = {
            world.players = [world.observed(9, regular: false), world.observed(10)]
            return 9
        }
        let result = try await launcher.launch { _ in }
        XCTAssertEqual(result.session.pid, 10)
        XCTAssertFalse(result.reused)
    }

    func testCancelBeforeDeliveryAndRecoverFollowingDispatchError() async throws {
        let world = FakePlayer()
        let launcher = RobloxLauncher(workspace: world.workspace)
        let request = Task {
            try await launcher.launch { stage in
                if stage == .validating { withUnsafeCurrentTask { $0?.cancel() } }
            }
        }
        await expect(.cancelled) { _ = try await request.value }
        XCTAssertTrue(world.sent.isEmpty)
        world.handler = { throw NSError(domain: "private.example", code: 123) }
        await expect(.dispatchFailed) { _ = try await launcher.launch { _ in } }
        world.handler = nil
        let result = try await launcher.launch { _ in }
        XCTAssertEqual(result.session.pid, 123)
    }

    func testOverlappingRequestIsRejectedDuringSystemHandoff() async throws {
        let world = FakePlayer()
        let gate = DispatchGate()
        world.handler = {
            await gate.hold()
            world.players = [world.observed(123)]
            return 123
        }
        let launcher = RobloxLauncher(workspace: world.workspace)
        let request = Task { try await launcher.launch { _ in } }
        while !(await gate.entered) { await Task.yield() }
        await expect(.busy) { _ = try await launcher.launch { _ in } }
        await gate.release()
        _ = try await request.value
        XCTAssertEqual(world.sent.count, 1)
    }

    private func expect(_ expected: RobloxLaunchError, _ action: () async throws -> Void) async {
        do {
            try await action()
            XCTFail("Expected \(expected)")
        } catch {
            XCTAssertEqual(error as? RobloxLaunchError, expected)
        }
    }
}
