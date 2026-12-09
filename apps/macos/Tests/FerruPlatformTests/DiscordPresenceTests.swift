import Foundation
import XCTest
@testable import FerruPlatform

final class DiscordPresenceTests: XCTestCase {
    private let fixtureID = "123456789012345678"

    func testCodecAndAcknowledgements() throws {
        let body = Data(#"{"v":1,"client_id":"123456789012345678"}"#.utf8)
        let frame = DiscordIPCFrame(opcode: .handshake, payload: body)
        XCTAssertEqual(Array(frame.data.prefix(8)), [0, 0, 0, 0, UInt8(body.count), 0, 0, 0])
        let (opcode, length) = try DiscordIPCFrame.header(Data(frame.data.prefix(8)))
        XCTAssertEqual(opcode, .handshake)
        XCTAssertEqual(length, body.count)
        XCTAssertThrowsError(try DiscordIPCFrame.header(Data([1, 0, 0, 0, 1, 0, 1, 0])))
        XCTAssertThrowsError(try DiscordIPCFrame.header(Data([5, 0, 0, 0, 0, 0, 0, 0])))
        XCTAssertThrowsError(try DiscordIPCFrame.header(Data([1, 0, 0, 0])))

        let ready = try decode(#"{"cmd":"DISPATCH","evt":"READY","data":{"user":{"id":"fixture-account"}}}"#)
        let accepted = try decode(#"{"cmd":"SET_ACTIVITY","evt":null,"nonce":"fixture-1","data":{}}"#)
        let rejected = try decode(#"{"cmd":"SET_ACTIVITY","evt":"ERROR","nonce":"fixture-1"}"#)
        XCTAssertTrue(ready.isReady)
        XCTAssertFalse(ready.acknowledges("fixture-1"))
        XCTAssertTrue(accepted.acknowledges("fixture-1"))
        XCTAssertFalse(accepted.acknowledges("fixture-2"))
        XCTAssertFalse(rejected.acknowledges("fixture-1"))
    }

    func testDefaultsSendOnlyGenericActivity() throws {
        let start = Date(timeIntervalSince1970: 1_700_000_001)
        let activity = DiscordVerifiedActivity(startedAt: start, experience: try confirmedExperience())
        let payload = DiscordPresencePayload(settings: .init(), activity: activity)
        let object = try dictionary(payload)
        XCTAssertEqual(Set(object.keys), ["details"])
        XCTAssertEqual(object["details"] as? String, "Roblox Player detectado")
    }

    func testConfirmedPublicFieldsRequireIndependentConsent() throws {
        let start = Date(timeIntervalSince1970: 1_700_000_001)
        let activity = DiscordVerifiedActivity(startedAt: start, experience: try confirmedExperience())
        var settings = DiscordPresenceSettings(
            shareName: true, shareDuration: true, shareImage: true, shareLink: true,
            useGeneric: false, customStatus: "Explorando"
        )
        let publicPayload = DiscordPresencePayload(settings: settings, activity: activity)
        let object = try dictionary(publicPayload)
        XCTAssertEqual(object["details"] as? String, "Aventura pública")
        XCTAssertEqual(object["state"] as? String, "Explorando")
        XCTAssertEqual((object["timestamps"] as? [String: Int64])?["start"], 1_700_000_001)
        XCTAssertEqual((object["assets"] as? [String: String])?["large_image"], "https://tr.rbxcdn.com/fixture-icon")
        XCTAssertEqual((object["buttons"] as? [[String: String]])?.first?["url"], "https://www.roblox.com/games/1234")

        settings.shareName = false
        settings.shareDuration = false
        settings.shareImage = false
        settings.shareLink = false
        let minimal = try dictionary(DiscordPresencePayload(settings: settings, activity: activity))
        XCTAssertEqual(Set(minimal.keys), ["details", "state"])

        settings.useGeneric = true
        settings.shareName = true
        settings.shareImage = true
        settings.shareLink = true
        let generic = try dictionary(DiscordPresencePayload(settings: settings, activity: activity))
        XCTAssertEqual(Set(generic.keys), ["details", "state"])
        XCTAssertEqual(generic["details"] as? String, "Roblox Player detectado")
    }

    func testUnconfirmedOrSensitiveFieldsAreExcluded() throws {
        let settings = DiscordPresenceSettings(
            shareName: true, shareDuration: true, shareImage: true, shareLink: true,
            useGeneric: false, customStatus: "https://www.roblox.com/share?code=private"
        )
        let absent = DiscordPresencePayload(settings: settings, activity: .init())
        XCTAssertEqual(Set(try dictionary(absent).keys), ["details"])
        let date = Date(timeIntervalSince1970: 1_900_000_000)
        let harmfulImages = [
            "https://example.com/asset",
            "https://notrbxcdn.com/asset/abc",
            "https://tr.rbxcdn.com/asset?token=fixture",
            "https://tr.rbxcdn.com/#fixture",
            "https://fixture@tr.rbxcdn.com/asset",
            "http://tr.rbxcdn.com/asset",
            "https://tr.rbxcdn.com/%2e%2e/asset"
        ]
        for image in harmfulImages {
            let experience = DiscordConfirmedExperience(placeID: UInt64.max, name: "test@test.test", imageURL: URL(string: image))
            let payload = DiscordPresencePayload(
                settings: settings, activity: .init(startedAt: date, experience: experience),
                now: Date(timeIntervalSince1970: 1_800_000_000)
            )
            XCTAssertEqual(Set(try dictionary(payload).keys), ["details"])
        }
    }

    func testPersistenceSanitizesValuesBeforeEncoding() throws {
        let invalid = DiscordPresenceSettings(
            enabled: true, applicationID: "not-an-application-id", customStatus: "ID privado 123456789012345678"
        )
        let stored = try dictionary(invalid.validatedForStorage)
        XCTAssertTrue(try XCTUnwrap(stored["enabled"] as? Bool))
        XCTAssertEqual(stored["applicationID"] as? String, "")
        XCTAssertEqual(stored["customStatus"] as? String, "")

        let valid = DiscordPresenceSettings(applicationID: "  \(fixtureID) ", customStatus: " Explorando  ")
        XCTAssertEqual(valid.validatedForStorage.applicationID, fixtureID)
        XCTAssertEqual(valid.validatedForStorage.customStatus, "Explorando")
    }

    func testClearUsesExplicitNullAndFerruBloxProcessID() throws {
        let command = DiscordIPCActivityRequest(args: .init(pid: 123, activity: nil), nonce: "fixture")
        let object = try dictionary(command)
        let args = try XCTUnwrap(object["args"] as? [String: Any])
        XCTAssertEqual(Set(args.keys), ["pid", "activity"])
        XCTAssertEqual(args["pid"] as? Int, 123)
        XCTAssertTrue(args["activity"] is NSNull)
    }

    @MainActor
    func testExplicitConsentAndVerifiedProcessAreRequired() async {
        let transport = FixtureDiscordTransport()
        let controller = DiscordPresenceController(transport: transport)
        controller.configure(.init(applicationID: fixtureID), activity: .init())
        XCTAssertEqual(controller.status, .disabled)
        controller.configure(.init(enabled: true, applicationID: "https://example.com"), activity: .init())
        XCTAssertEqual(controller.status, .requiresApplicationID)
        controller.configure(.init(enabled: true, applicationID: fixtureID), activity: nil)
        XCTAssertEqual(controller.status, .waitingForPlayer)
        controller.configure(.init(enabled: true, applicationID: fixtureID, hideActivity: true), activity: .init())
        XCTAssertEqual(controller.status, .hidden)
        let events = await transport.events
        XCTAssertFalse(events.contains(.connect(fixtureID)))
        XCTAssertFalse(events.contains(.publish))
    }

    @MainActor
    func testPublishIsVisibleOnlyAfterAcknowledgementAndHideClears() async throws {
        let transport = FixtureDiscordTransport(blockPublishing: true)
        let controller = DiscordPresenceController(transport: transport)
        var settings = DiscordPresenceSettings(enabled: true, applicationID: fixtureID)
        controller.configure(settings, activity: .init())
        try await eventually { await transport.events.contains(.publish) }
        XCTAssertEqual(controller.status, .connected)
        await transport.acknowledgePublication()
        try await eventually { controller.status == .publishing }

        settings.hideActivity = true
        controller.configure(settings, activity: .init())
        try await eventually { await transport.events.last == .close }
        let events = await transport.events
        XCTAssertEqual(events, [.connect(fixtureID), .publish, .clear, .close])
        XCTAssertEqual(controller.status, .hidden)
    }

    @MainActor
    func testCancellingAnInFlightConnectionPreventsPublication() async throws {
        let transport = FixtureDiscordTransport(blockConnecting: true)
        let controller = DiscordPresenceController(transport: transport)
        controller.configure(.init(enabled: true, applicationID: fixtureID), activity: .init())
        try await eventually { await transport.events == [.connect(self.fixtureID)] }
        XCTAssertEqual(controller.status, .connecting)
        controller.stop()
        await transport.acknowledgeConnection()
        try await eventually { await transport.events.last == .close }
        let events = await transport.events
        XCTAssertEqual(events, [.connect(fixtureID), .close])
        XCTAssertEqual(controller.status, .disabled)
    }

    @MainActor
    func testConnectionFailureWaitsAndRetriesWhileEnabled() async throws {
        let transport = FixtureDiscordTransport(connectionFailures: 1)
        let controller = DiscordPresenceController(transport: transport, retryDelays: [120_000_000])
        controller.configure(.init(enabled: true, applicationID: fixtureID), activity: .init())
        try await eventually { controller.status == .unavailable }
        let whileWaiting = await transport.events
        XCTAssertEqual(whileWaiting, [.connect(fixtureID), .close])
        try await eventually { controller.status == .publishing }
        controller.stop()
        try await eventually { await transport.events.last == .close }
        let final = await transport.events
        XCTAssertEqual(final, [.connect(fixtureID), .close, .connect(fixtureID), .publish, .clear, .close])
    }

    private func confirmedExperience() throws -> DiscordConfirmedExperience {
        .init(placeID: 1234, name: "Aventura pública",
              imageURL: try XCTUnwrap(URL(string: "https://tr.rbxcdn.com/fixture-icon")))
    }

    private func decode(_ json: String) throws -> DiscordIPCEnvelope {
        try JSONDecoder().decode(DiscordIPCEnvelope.self, from: Data(json.utf8))
    }

    private func dictionary(_ value: some Encodable) throws -> [String: Any] {
        try XCTUnwrap(JSONSerialization.jsonObject(with: JSONEncoder().encode(value)) as? [String: Any])
    }

    @MainActor
    private func eventually(
        file: StaticString = #filePath, line: UInt = #line, _ condition: () async -> Bool
    ) async throws {
        for _ in 0..<100 {
            if await condition() { return }
            try await Task.sleep(nanoseconds: 10_000_000)
        }
        XCTFail("No se observó el estado simulado esperado", file: file, line: line)
    }
}

private actor FixtureDiscordTransport: DiscordPresenceTransport {
    enum Event: Equatable { case connect(String), publish, clear, close }

    private(set) var events: [Event] = []
    private let blockPublishing: Bool
    private let blockConnecting: Bool
    private var pendingPublication: CheckedContinuation<Void, Never>?
    private var pendingConnection: CheckedContinuation<Void, Never>?
    private var connectionFailures: Int

    init(blockPublishing: Bool = false, blockConnecting: Bool = false, connectionFailures: Int = 0) {
        self.blockPublishing = blockPublishing
        self.blockConnecting = blockConnecting
        self.connectionFailures = connectionFailures
    }

    func connect(applicationID: String) async throws {
        events.append(.connect(applicationID))
        if connectionFailures > 0 {
            connectionFailures -= 1
            throw DiscordIPCError.unavailable
        }
        if blockConnecting { await withCheckedContinuation { pendingConnection = $0 } }
    }

    func setPresence(_ payload: DiscordPresencePayload?) async throws {
        events.append(payload == nil ? .clear : .publish)
        if payload != nil && blockPublishing { await withCheckedContinuation { pendingPublication = $0 } }
    }

    func check() async throws {}

    func disconnect() async { events.append(.close) }

    func acknowledgePublication() {
        pendingPublication?.resume()
        pendingPublication = nil
    }

    func acknowledgeConnection() {
        pendingConnection?.resume()
        pendingConnection = nil
    }
}
