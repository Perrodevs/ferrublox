import Foundation
@testable import FerruPlatform
import XCTest

final class ExperienceIntegrationTests: XCTestCase {
    private actor TransportFixture {
        private(set) var calls: [URL] = []
        let imageURL: String
        let rateLimit: Bool
        private var holdArtwork: Bool
        private var waitingArtwork: CheckedContinuation<Void, Never>?

        init(imageURL: String = "https://tr.rbxcdn.com/180DAY-MYfixture/150/150/Image/Png/noFilter",
             rateLimit: Bool = false, holdArtwork: Bool = false) {
            self.imageURL = imageURL
            self.rateLimit = rateLimit
            self.holdArtwork = holdArtwork
        }

        func response(_ url: URL, _ limit: Int) async throws -> ExperienceMetadataService.Response {
            calls.append(url)
            if rateLimit { return .init(bytes: Data(), status: 429, retryAfter: "100") }
            switch url.host {
            case "apis.roblox.com":
                XCTAssertEqual(url.path, "/universes/v1/places/654321/universe")
                return json(#"{"universeId":2}"#)
            case "games.roblox.com":
                XCTAssertEqual(url.query, "universeIds=2")
                return json(#"{"data":[{"id":5,"name":"wrong"},{"id":2,"name":"Fi\u202exture","creator":{"name":"Creator"}}]}"#)
            case "thumbnails.roblox.com":
                return json(#"{"data":[{"targetId":2,"state":"Completed","imageUrl":"\#(imageURL)"}]}"#)
            case "tr.rbxcdn.com":
                XCTAssertEqual(limit, 384 * 1024)
                if holdArtwork {
                    await withCheckedContinuation { waitingArtwork = $0 }
                }
                let bytes = Data(base64Encoded: "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR4nGP4PzPxPwAHjQL5TvpVAgAAAABJRU5ErkJggg==")!
                return .init(bytes: bytes, status: 200, retryAfter: nil)
            default:
                XCTFail("Unexpected transport host: \(url.host ?? "")")
                throw URLError(.unsupportedURL)
            }
        }

        func completeArtwork() {
            holdArtwork = false
            waitingArtwork?.resume()
            waitingArtwork = nil
        }

        private func json(_ value: String) -> ExperienceMetadataService.Response {
            .init(bytes: Data(value.utf8), status: 200, retryAfter: nil)
        }
    }

    private actor NotificationsFixture {
        private(set) var permissions = 0
        private(set) var requests = 0
        private(set) var published: [FerruNotification] = []
        private var access: NotificationAccess = .denied
        private var failNext = false

        func setAccess(_ value: NotificationAccess) { access = value }
        func setFailure() { failNext = true }
        func permission() -> NotificationAccess {
            permissions += 1
            return access
        }
        func ask() -> Bool { requests += 1; return access == .authorized }
        func post(_ event: FerruNotification, _ message: String) throws {
            if failNext {
                failNext = false
                throw URLError(.notConnectedToInternet)
            }
            XCTAssertEqual(message, "Generic event")
            published.append(event)
        }
    }

    func testMetadataKeepsMatchedRecordAndRoundTripsDiskDuringOfflineUse() async throws {
        let fixture = TransportFixture()
        let service = ExperienceMetadataService(transport: { try await fixture.response($0, $1) })
        let record = try await service.metadata(654321)
        XCTAssertEqual(record.name, "Fixture")
        XCTAssertEqual(record.creator, "Creator")
        XCTAssertEqual(record.universe, 2)
        XCTAssertFalse(record.isFresh(at: record.fetchedAt.addingTimeInterval(-1)))
        XCTAssertTrue(record.isFresh(at: record.fetchedAt.addingTimeInterval(21_599)))
        XCTAssertFalse(record.isFresh(at: record.fetchedAt.addingTimeInterval(21_600)))
        let calls = await fixture.calls
        XCTAssertEqual(calls.compactMap(\.host), ["apis.roblox.com", "games.roblox.com"])

        let path = FileManager.default.temporaryDirectory.appendingPathComponent("ferruqa-" + UUID().uuidString)
        try FileManager.default.createDirectory(at: path, withIntermediateDirectories: false)
        defer { try? FileManager.default.removeItem(at: path) }
        let disk = ExperienceMetadataCache(support: path)
        await disk.keep(record)
        let reopened = await ExperienceMetadataCache(support: path).values()
        XCTAssertEqual(reopened[654321], record)
        let attributes = try FileManager.default.attributesOfItem(atPath: path.appendingPathComponent("dev.posho.FerruBlox/Metadata/metadata-v1.json").path)
        XCTAssertEqual((attributes[.posixPermissions] as? NSNumber)?.intValue, 0o600)
        let offline = ExperienceMetadataService(transport: { _, _ in throw URLError(.notConnectedToInternet) })
        do { _ = try await offline.metadata(654321); XCTFail("Expected offline") }
        catch { XCTAssertEqual(error as? MetadataFailure, .unavailable) }
    }

    func testArtworkIsDeferredCachedAndRestrictedToApprovedCDN() async throws {
        let fixture = TransportFixture()
        let service = ExperienceMetadataService(transport: { try await fixture.response($0, $1) })
        let first = try await service.artwork(2)
        XCTAssertEqual(first?.width, 1)
        _ = try await service.artwork(2)
        let cached = await fixture.calls
        XCTAssertEqual(cached.compactMap(\.host), ["thumbnails.roblox.com", "tr.rbxcdn.com"])
        await service.releaseArtwork()
        _ = try await service.artwork(2)
        let rerun = await fixture.calls
        XCTAssertEqual(rerun.count, 4)

        let outside = TransportFixture(imageURL: "https://example.invalid/preview.png")
        let outsideService = ExperienceMetadataService(transport: { try await outside.response($0, $1) })
        let blocked = try await outsideService.artwork(2)
        XCTAssertNil(blocked)
        let attempted = await outside.calls
        XCTAssertEqual(attempted.compactMap(\.host), ["thumbnails.roblox.com"])
    }

    func testLeavingLibraryDiscardsArtworkThatWasAlreadyInFlight() async throws {
        let fixture = TransportFixture(holdArtwork: true)
        let service = ExperienceMetadataService(transport: { try await fixture.response($0, $1) })
        let request = Task { try await service.artwork(2) }
        let deadline = ContinuousClock.now + .seconds(2)
        while await fixture.calls.count < 2 && ContinuousClock.now < deadline {
            try await Task.sleep(for: .milliseconds(5))
        }
        let started = await fixture.calls.count
        guard started == 2 else {
            await fixture.completeArtwork()
            _ = try? await request.value
            return XCTFail("The artwork fixture did not reach its CDN request")
        }

        await service.releaseArtwork()
        await fixture.completeArtwork()
        let obsolete = try await request.value
        XCTAssertNil(obsolete)
        let refreshed = try await service.artwork(2)
        XCTAssertEqual(refreshed?.width, 1)
        let calls = await fixture.calls
        XCTAssertEqual(calls.count, 4)
    }

    func testArtworkRejectsUndecodableImageData() async throws {
        let fixture = TransportFixture()
        let service = ExperienceMetadataService { url, limit in
            let response = try await fixture.response(url, limit)
            guard url.host == "tr.rbxcdn.com" else { return response }
            return .init(bytes: response.bytes.prefix(16), status: 200, retryAfter: nil)
        }
        do {
            _ = try await service.artwork(2)
            XCTFail("Expected rejection of unusable image data")
        } catch MetadataFailure.invalidResponse {}
    }

    func testRateLimitedEndpointAvoidsMoreRequestsDuringCooldown() async throws {
        let fixture = TransportFixture(rateLimit: true)
        let service = ExperienceMetadataService(transport: { try await fixture.response($0, $1) })
        for _ in 0..<2 {
            do { _ = try await service.metadata(654321); XCTFail("Expected 429") }
            catch { XCTAssertEqual(error as? MetadataFailure, .rateLimited) }
        }
        let calls = await fixture.calls
        XCTAssertEqual(calls.count, 1)
    }

    func testNotificationsRequireBothControlsAndThrottlePerEvent() async throws {
        let fixture = NotificationsFixture()
        let notifications = LocalNotifications(permission: { await fixture.permission() },
                                               request: { await fixture.ask() },
                                               publish: { try await fixture.post($0, $1) })
        let message = "Generic event"
        let now = Date(timeIntervalSince1970: 500)
        let disabled = try await notifications.send(.launchError, message: message, enabled: false, now: now)
        XCTAssertFalse(disabled)
        let zero = await fixture.permissions
        XCTAssertEqual(zero, 0)
        let denied = try await notifications.send(.launchError, message: message, enabled: true, now: now)
        XCTAssertFalse(denied)
        await fixture.setAccess(.authorized)
        let first = try await notifications.send(.launchError, message: message, enabled: true, now: now)
        let throttled = try await notifications.send(.launchError, message: message, enabled: true, now: now.addingTimeInterval(29))
        let independent = try await notifications.send(.playerUpdated, message: message, enabled: true, now: now.addingTimeInterval(29))
        XCTAssertTrue(first)
        XCTAssertFalse(throttled)
        XCTAssertTrue(independent)
        await fixture.setFailure()
        do {
            _ = try await notifications.send(.integrationError, message: message, enabled: true, now: now)
            XCTFail("Expected simulated publication failure")
        } catch {}
        let retry = try await notifications.send(.integrationError, message: message, enabled: true, now: now)
        XCTAssertTrue(retry)
        let requests = await fixture.requests
        let events = await fixture.published
        XCTAssertEqual(requests, 0)
        XCTAssertEqual(events, [.launchError, .playerUpdated, .integrationError])
    }
}
