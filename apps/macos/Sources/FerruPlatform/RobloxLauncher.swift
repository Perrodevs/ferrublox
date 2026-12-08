import AppKit
import CFerruBlox
import Foundation
import Security

public enum RobloxLaunchStage: Sendable, Equatable {
    case detecting, validating, dispatching(version: String), identifying(version: String)
}

public enum RobloxLaunchError: String, Error, Sendable {
    case busy, invalidPlaceID, notInstalled, untrusted, conflictingProcess, dispatchFailed, unconfirmed, cancelled
}

public struct RobloxSession: Sendable, Equatable {
    public let pid: Int32
    /// Local diagnostic data. Exclude this value from exported reports.
    public let bundleURL: URL
    public let version: String
}

public struct RobloxLaunchResult: Sendable {
    public let session: RobloxSession
    public let reused: Bool
    /// Seconds from request to confirmation of the player process, measured on a monotonic clock.
    public let duration: TimeInterval
}

struct ObservedPlayer {
    let pid: Int32
    let session: RobloxSession?
    let isRegular: Bool
}

struct PlayerWorkspace {
    var candidates: () -> [URL]
    var installation: (URL) -> RobloxInstallation?
    var processes: () -> [ObservedPlayer]
    var open: (URL, URL?) async throws -> Int32
    var confirmationAttempts = 60

    static let live = Self(
        candidates: {
            RobloxInspector.candidates(running: NSRunningApplication.runningApplications(withBundleIdentifier: RobloxInspector.playerID))
        },
        installation: RobloxInspector.installation(at:),
        processes: {
            observations(NSRunningApplication.runningApplications(withBundleIdentifier: RobloxInspector.playerID))
        },
        open: { bundle, experience in
            let configuration = NSWorkspace.OpenConfiguration()
            configuration.createsNewApplicationInstance = false
            configuration.allowsRunningApplicationSubstitution = false
            configuration.activates = true
            configuration.addsToRecentItems = false
            let application: NSRunningApplication
            if let experience {
                application = try await NSWorkspace.shared.open([experience], withApplicationAt: bundle, configuration: configuration)
            } else {
                application = try await NSWorkspace.shared.openApplication(at: bundle, configuration: configuration)
            }
            guard application.bundleIdentifier == RobloxInspector.playerID,
                  application.bundleURL?.standardizedFileURL.resolvingSymlinksInPath() == bundle else {
                throw RobloxLaunchError.unconfirmed
            }
            return application.processIdentifier
        }
    )

    static func observations(_ apps: [NSRunningApplication]) -> [ObservedPlayer] {
        apps.filter { !$0.isTerminated }.map {
            ObservedPlayer(pid: $0.processIdentifier, session: signedSession($0), isRegular: $0.activationPolicy == .regular)
        }
    }

    private static func signedSession(_ app: NSRunningApplication) -> RobloxSession? {
        guard app.processIdentifier > 0, let url = app.bundleURL?.standardizedFileURL.resolvingSymlinksInPath() else { return nil }
        let attributes = [kSecGuestAttributePid: NSNumber(value: app.processIdentifier)] as CFDictionary
        var guest: SecCode?
        var requirement: SecRequirement?
        guard SecCodeCopyGuestWithAttributes(nil, attributes, [], &guest) == errSecSuccess, let guest,
              SecRequirementCreateWithString(RobloxInspector.publisherRequirement as CFString, [], &requirement) == errSecSuccess,
              let requirement, SecCodeCheckValidity(guest, [], requirement) == errSecSuccess else { return nil }

        // Resolve the kernel's code object back to disk, in addition to checking the AppKit bundle identifier.
        var staticCode: SecStaticCode?
        var path: CFURL?
        guard SecCodeCopyStaticCode(guest, [], &staticCode) == errSecSuccess, let staticCode,
              SecCodeCopyPath(staticCode, [], &path) == errSecSuccess, let path else { return nil }
        let codeURL = (path as URL).standardizedFileURL.resolvingSymlinksInPath()
        let executable = app.executableURL?.standardizedFileURL.resolvingSymlinksInPath()
        guard codeURL == url || (codeURL == executable && codeURL.path.hasPrefix(url.path + "/")),
              !app.isTerminated else { return nil }
        let version = RobloxInspector.readMetadata(at: url)?["CFBundleShortVersionString"] as? String
        return RobloxSession(pid: app.processIdentifier, bundleURL: url, version: version ?? "—")
    }
}

public actor RobloxLauncher {
    private let workspace: PlayerWorkspace
    private var busy = false

    public init() { workspace = .live }
    init(workspace: PlayerWorkspace) { self.workspace = workspace }

    public func activeSession() -> RobloxSession? {
        workspace.processes().first { $0.isRegular && $0.session != nil }?.session
    }

    public func launch(
        placeID: String? = nil,
        progress: @escaping @MainActor @Sendable (RobloxLaunchStage) -> Void
    ) async throws -> RobloxLaunchResult {
        guard !busy else { throw RobloxLaunchError.busy }
        busy = true
        defer { busy = false }
        let start = ProcessInfo.processInfo.systemUptime
        let experience = try placeID.map(Self.experienceURL)
        await progress(.detecting)
        try checkCancellation()
        let candidates = workspace.candidates()
        await progress(.validating)
        try checkCancellation()
        let observed = workspace.processes()
        let visible = observed.filter(\.isRegular)
        guard visible.count <= 1, observed.allSatisfy({ $0.session != nil }) else {
            throw RobloxLaunchError.conflictingProcess
        }
        let existing = visible.first?.session
        // Prefer the actual signed running copy when several versions are installed.
        var seen = Set<URL>()
        let ordered = [existing?.bundleURL].compactMap { $0 } + candidates
        var foundPlayer = false
        var target: RobloxInstallation?
        for candidate in ordered {
            try checkCancellation()
            let url = candidate.standardizedFileURL.resolvingSymlinksInPath()
            guard seen.insert(url).inserted, let install = workspace.installation(url) else { continue }
            foundPlayer = true
            if install.signature == .official {
                target = install
                break
            }
        }
        guard let target else { throw foundPlayer ? RobloxLaunchError.untrusted : .notInstalled }
        guard existing == nil || existing?.bundleURL == target.url else { throw RobloxLaunchError.conflictingProcess }
        try checkCancellation()
        await progress(.dispatching(version: target.version))
        try checkCancellation()
        let pid: Int32
        do { pid = try await workspace.open(target.url, experience) }
        catch let error as RobloxLaunchError { throw error }
        catch { throw RobloxLaunchError.dispatchFailed }
        await progress(.identifying(version: target.version))
        guard pid > 0 else { throw RobloxLaunchError.unconfirmed }

        for attempt in 0..<workspace.confirmationAttempts {
            let current = workspace.processes()
            let regular = current.filter(\.isRegular)
            if let recipient = current.first(where: { $0.pid == pid }),
               recipient.session?.bundleURL != target.url { throw RobloxLaunchError.unconfirmed }
            if let player = regular.first {
                // Roblox can promote its accessory or start a new foreground PID when handling the event.
                guard regular.count == 1, let session = player.session, session.bundleURL == target.url,
                      session.pid == pid || existing?.pid != session.pid else { throw RobloxLaunchError.unconfirmed }
                return RobloxLaunchResult(session: session, reused: existing?.pid == session.pid, duration: ProcessInfo.processInfo.systemUptime - start)
            }
            if attempt + 1 < workspace.confirmationAttempts {
                // After delivery, cancellation cannot undo Launch Services. Finish observing its result.
                await withCheckedContinuation { continuation in
                    DispatchQueue.global().asyncAfter(deadline: .now() + .milliseconds(200)) { continuation.resume() }
                }
            }
        }
        throw RobloxLaunchError.unconfirmed
    }

    private static func experienceURL(_ input: String) throws -> URL {
        guard input.utf8.count <= 19 else { throw RobloxLaunchError.invalidPlaceID }
        let id = Array(input.utf8).withUnsafeBufferPointer { ferrublox_place_id($0.baseAddress, $0.count) }
        guard id > 0, let url = URL(string: "roblox://placeId=\(id)") else { throw RobloxLaunchError.invalidPlaceID }
        return url
    }

    private func checkCancellation() throws {
        if Task.isCancelled { throw RobloxLaunchError.cancelled }
    }
}
