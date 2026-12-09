import AppKit
import Combine
import Foundation

public struct DiscordPresenceSettings: Codable, Equatable, Sendable {
    public var enabled: Bool
    public var applicationID: String
    public var shareName: Bool
    public var shareDuration: Bool
    public var shareImage: Bool
    public var shareLink: Bool
    public var useGeneric: Bool
    public var hideActivity: Bool
    public var customStatus: String

    public init(
        enabled: Bool = false,
        applicationID: String = "",
        shareName: Bool = false,
        shareDuration: Bool = false,
        shareImage: Bool = false,
        shareLink: Bool = false,
        useGeneric: Bool = true,
        hideActivity: Bool = false,
        customStatus: String = ""
    ) {
        self.enabled = enabled
        self.applicationID = applicationID
        self.shareName = shareName
        self.shareDuration = shareDuration
        self.shareImage = shareImage
        self.shareLink = shareLink
        self.useGeneric = useGeneric
        self.hideActivity = hideActivity
        self.customStatus = customStatus
    }

    public var validatedForStorage: Self {
        var settings = self
        settings.applicationID = DiscordPresenceValidation.applicationID(applicationID) ?? ""
        settings.customStatus = DiscordPresenceValidation.publicText(customStatus) ?? ""
        return settings
    }
}

public struct DiscordConfirmedExperience: Equatable, Sendable {
    fileprivate let placeID: UInt64
    fileprivate let name: String
    fileprivate let imageURL: URL?

    public init(placeID: UInt64, name: String, imageURL: URL? = nil) {
        self.placeID = placeID
        self.name = name
        self.imageURL = imageURL
    }
}

public struct DiscordVerifiedActivity: Equatable, Sendable {
    fileprivate let startedAt: Date?
    fileprivate let experience: DiscordConfirmedExperience?

    public init(startedAt: Date? = nil, experience: DiscordConfirmedExperience? = nil) {
        self.startedAt = startedAt
        self.experience = experience
    }
}

public enum DiscordPresenceStatus: Equatable, Sendable {
    case disabled
    case requiresApplicationID
    case waitingForPlayer
    case hidden
    case connecting
    case connected
    case publishing
    case unavailable
    case failed
}

public enum DiscordDesktop {
    public static var isRunning: Bool {
        NSRunningApplication.runningApplications(withBundleIdentifier: "com.hnc.Discord")
            .contains { !$0.isTerminated }
    }
}

struct DiscordPresencePayload: Encodable, Equatable, Sendable {
    struct Timestamps: Encodable, Equatable, Sendable { let start: Int64 }

    struct Assets: Encodable, Equatable, Sendable {
        let largeImage: String
        enum CodingKeys: String, CodingKey { case largeImage = "large_image" }
    }

    struct Button: Encodable, Equatable, Sendable {
        let label: String
        let url: String
    }

    let details: String
    let state: String?
    let timestamps: Timestamps?
    let assets: Assets?
    let buttons: [Button]?

    init(settings: DiscordPresenceSettings, activity: DiscordVerifiedActivity, now: Date = Date()) {
        let experience = settings.useGeneric ? nil : activity.experience
        let name = experience.flatMap { DiscordPresenceValidation.publicText($0.name) }
        details = settings.shareName ? (name ?? "Roblox Player detectado") : "Roblox Player detectado"
        state = DiscordPresenceValidation.publicText(settings.customStatus)

        if settings.shareDuration, let start = activity.startedAt,
           start.timeIntervalSince1970 >= 0, start <= now,
           let seconds = Int64(exactly: start.timeIntervalSince1970.rounded(.down)) {
            timestamps = Timestamps(start: seconds)
        } else {
            timestamps = nil
        }

        if settings.shareImage, let url = experience?.imageURL, Self.isPublicImage(url) {
            assets = Assets(largeImage: url.absoluteString)
        } else {
            assets = nil
        }

        if settings.shareLink, let id = experience?.placeID, id > 0, id <= UInt64(Int64.max) {
            buttons = [Button(label: "Ver página pública", url: "https://www.roblox.com/games/\(id)")]
        } else {
            buttons = nil
        }
    }

    private static func isPublicImage(_ url: URL) -> Bool {
        guard let parts = URLComponents(url: url, resolvingAgainstBaseURL: false),
              parts.scheme == "https", let host = parts.host?.lowercased(),
              host == "rbxcdn.com" || host.hasSuffix(".rbxcdn.com"),
              parts.user == nil, parts.password == nil, parts.port == nil,
              parts.query == nil, parts.fragment == nil, parts.percentEncodedPath.utf8.count <= 192,
              parts.percentEncodedPath.range(of: #"^/[a-zA-Z0-9_/-]+(?:\.(?:png|jpeg|jpg|webp))?$"#, options: .regularExpression) != nil
        else { return false }
        return true
    }
}

private enum DiscordPresenceValidation {
    static func applicationID(_ input: String) -> String? {
        let id = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard (17...20).contains(id.utf8.count), id.utf8.allSatisfy({ (48...57).contains($0) }),
              UInt64(id) != nil, id.first != "0"
        else { return nil }
        return id
    }

    static func publicText(_ input: String) -> String? {
        let value = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !value.isEmpty, value.utf8.count <= 96,
              !value.unicodeScalars.contains(where: CharacterSet.controlCharacters.contains),
              !value.contains("://"), !value.contains("@"),
              value.range(of: #"(?:[A-Za-z0-9-]+\.)+[A-Za-z]{2,}|[A-Za-z0-9_-]{24,}|[0-9]{15,}"#,
                          options: .regularExpression) == nil
        else { return nil }
        return value
    }
}

protocol DiscordPresenceTransport: Sendable {
    func connect(applicationID: String) async throws
    func setPresence(_ payload: DiscordPresencePayload?) async throws
    func check() async throws
    func disconnect() async
}

@MainActor
public final class DiscordPresenceController: ObservableObject {
    @Published public private(set) var status: DiscordPresenceStatus = .disabled

    private enum Plan: Equatable {
        case idle(DiscordPresenceStatus)
        case active(applicationID: String, DiscordPresencePayload)
    }

    private let transport: any DiscordPresenceTransport
    private let pollDelay: UInt64
    private let retryDelays: [UInt64]
    private var desired: Plan = .idle(.disabled)
    private var worker: Task<Void, Never>?
    private var timer: Task<Void, Error>?
    private var connectedID: String?
    private var submitted: DiscordPresencePayload?
    private var needsClear = false

    public convenience init() {
        self.init(transport: DiscordIPCTransport())
    }

    init(
        transport: any DiscordPresenceTransport,
        pollDelay: UInt64 = 2_000_000_000,
        retryDelays: [UInt64] = [2, 4, 8, 16, 30].map { $0 * 1_000_000_000 }
    ) {
        self.transport = transport
        self.pollDelay = pollDelay
        self.retryDelays = retryDelays
    }

    public func configure(_ settings: DiscordPresenceSettings, activity: DiscordVerifiedActivity?) {
        update(Self.plan(settings, activity: activity))
    }

    public func stop() {
        update(.idle(.disabled))
    }

    public func finish() async {
        stop()
        // Allow an ACK for removal while bounding the application quit delay.
        for _ in 0..<30 {
            guard worker != nil else { return }
            try? await Task.sleep(for: .milliseconds(50))
        }
    }

    private static func plan(_ settings: DiscordPresenceSettings, activity: DiscordVerifiedActivity?) -> Plan {
        guard settings.enabled else { return .idle(.disabled) }
        guard !settings.hideActivity else { return .idle(.hidden) }
        guard let id = DiscordPresenceValidation.applicationID(settings.applicationID) else {
            return .idle(.requiresApplicationID)
        }
        guard let activity else { return .idle(.waitingForPlayer) }
        return .active(applicationID: id, DiscordPresencePayload(settings: settings, activity: activity))
    }

    private func update(_ plan: Plan) {
        guard desired != plan else { return }
        desired = plan
        if case .idle(let status) = plan { self.status = status }
        timer?.cancel()
        if worker == nil { worker = Task { await self.run() } }
    }

    private func run() async {
        defer { worker = nil }
        var failures = 0
        var previousPlan: Plan?
        while !Task.isCancelled {
            let plan = desired
            if previousPlan != plan { failures = 0 }
            previousPlan = plan
            switch plan {
            case .idle(let idleStatus):
                await disconnect()
                if desired != plan { continue }
                status = idleStatus
                return

            case .active(let id, let payload):
                do {
                    if connectedID != id {
                        if connectedID != nil { await disconnect() }
                        guard desired == plan else { continue }
                        status = .connecting
                        try await transport.connect(applicationID: id)
                        connectedID = id
                        guard desired == plan else { continue }
                        status = .connected
                    }
                    if submitted != payload {
                        needsClear = true
                        try await transport.setPresence(payload)
                        submitted = payload
                    } else {
                        try await transport.check()
                    }
                    guard desired == plan else { continue }
                    status = .publishing
                    failures = 0
                    await wait(pollDelay)
                } catch {
                    await disconnect()
                    guard desired == plan else { continue }
                    status = (error as? DiscordIPCError) == .unavailable ? .unavailable : .failed
                    let delay = retryDelays[min(failures, retryDelays.count - 1)]
                    failures = min(failures + 1, retryDelays.count - 1)
                    await wait(delay)
                }
            }
        }
        await disconnect()
    }

    private func wait(_ nanoseconds: UInt64) async {
        let sleeper = Task { try await Task.sleep(nanoseconds: nanoseconds) }
        timer = sleeper
        _ = await sleeper.result
        timer = nil
    }

    private func disconnect() async {
        if needsClear { try? await transport.setPresence(nil) }
        await transport.disconnect()
        connectedID = nil
        submitted = nil
        needsClear = false
    }
}
