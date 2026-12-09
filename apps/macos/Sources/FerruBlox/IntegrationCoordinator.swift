import AppKit
import Combine
import FerruPlatform
import SwiftUI

@MainActor
final class IntegrationCoordinator: ObservableObject {
    static let menuKey = "phase05.menu"
    private static let presencePreference = "phase05.discord"
    private static let notificationPreference = "phase05.notifications"
    private static let historyKey = "phase05.history"

    @Published var menuEnabled: Bool {
        didSet {
            preferences.set(menuEnabled, forKey: Self.menuKey)
            reconcileMenu()
            reconcileWorkspaceObserver()
        }
    }
    @Published var notificationsEnabled: Bool {
        didSet { preferences.set(notificationsEnabled, forKey: Self.notificationPreference) }
    }
    @Published var historyEnabled: Bool {
        didSet {
            preferences.set(historyEnabled, forKey: Self.historyKey)
            if !historyEnabled { invalidateEvidence() }
        }
    }
    @Published private(set) var discordSettings: DiscordPresenceSettings
    @Published private(set) var discordStatus: DiscordPresenceStatus = .disabled
    @Published private(set) var discordAvailable = false
    @Published private(set) var notificationAccess: NotificationAccess = .unknown
    @Published private(set) var notificationError = false

    private let preferences: UserDefaults
    private var shuttingDown = false
    private var presence: DiscordPresenceController?
    private var presenceSubscription: AnyCancellable?
    private var companion: MenuBarCompanion?
    private var openMainWindow: (() -> Void)?
    private var workspaceObservation: AnyCancellable?
    private var mainWindowVisible = false
    private lazy var notifier = LocalNotifications()
    private(set) lazy var library = LibraryCoordinator()
    private weak var appState: AppState?
    private var playerObservedAt: Date?
    private var knownVersion: String?
    private var language = AppLanguage.system
    private var evidenceGeneration = UUID()
    private var launchEvidence: (entry: String, pid: Int32, start: UInt64)?

    init(preferences: UserDefaults = .standard) {
        self.preferences = preferences
        menuEnabled = preferences.bool(forKey: Self.menuKey)
        notificationsEnabled = preferences.bool(forKey: Self.notificationPreference)
        historyEnabled = preferences.bool(forKey: Self.historyKey)
        discordSettings = preferences.data(forKey: Self.presencePreference)
            .flatMap { try? JSONDecoder().decode(DiscordPresenceSettings.self, from: $0).validatedForStorage } ?? .init()
    }

    func connect(state: AppState, language: AppLanguage, openMainWindow: @escaping () -> Void) {
        self.language = language
        self.openMainWindow = openMainWindow
        companion?.setLanguage(language)
        guard appState !== state else { return }
        appState = state
        state.onInspection = { [weak self] report in self?.observe(report) }
        if let report = state.report { observe(report) }
        reconcileMenu()
        reconcileWorkspaceObserver()
        if discordSettings.enabled { configureDiscord() }
    }

    func setMainWindowVisible(_ visible: Bool) {
        mainWindowVisible = visible
        reconcileWorkspaceObserver()
    }

    func saveDiscord(_ value: DiscordPresenceSettings) {
        discordSettings = value.validatedForStorage
        if let encoded = try? JSONEncoder().encode(discordSettings) { preferences.set(encoded, forKey: Self.presencePreference) }
        reconcileWorkspaceObserver()
        configureDiscord()
    }

    func checkDiscordDesktop() { discordAvailable = DiscordDesktop.isRunning }

    func refreshNotifications() {
        Task { notificationAccess = await notifier.status() }
    }

    func requestNotifications() {
        notificationError = false
        Task {
            do {
                notificationsEnabled = try await notifier.ask()
                notificationAccess = await notifier.status()
            } catch {
                notificationError = true
            }
        }
    }

    var needsPresenceShutdown: Bool { presence != nil }

    func shutdown() async {
        shuttingDown = true
        workspaceObservation = nil
        await presence?.finish()
    }

    func notify(_ kind: FerruNotification) {
        guard notificationsEnabled else { return }
        let l = language.text
        let message: String
        switch kind {
        case .launchError: message = l("Falló una solicitud de lanzamiento. Revisa Diagnóstico.", "A launch request failed. Check Diagnostics.")
        case .recordingEnded: message = l("Terminó la grabación de rendimiento.", "Performance recording ended.")
        case .exportCompleted: message = l("FerruBlox completó una exportación.", "FerruBlox completed an export.")
        case .playerUpdated: message = l("FerruBlox detectó otra versión del Player oficial.", "FerruBlox detected a different version of the official Player.")
        case .integrationError: message = l("Una integración necesita atención.", "An integration needs attention.")
        }
        Task {
            do { try await notifier.send(kind, message: message, enabled: notificationsEnabled) }
            catch { notificationError = true }
        }
    }

    func launchFinished(place: String?, requestedAt: Date, outcome: LaunchOutcome, session: RobloxSession?) {
        if case .failure = outcome { notify(.launchError) }
        guard historyEnabled else { return }
        let value: ExperienceLibrary.Outcome
        switch outcome {
        case .started: value = .started
        case .reused: value = .reused
        case .experience: value = .experience
        case .cancelled: value = .cancelled
        case .failure: value = .failure
        }
        let numeric = place.flatMap { try? ExperienceLibrary.parse($0) }
        let version = session?.version
        let safeVersion = version.flatMap { value -> String? in
            let parts = value.split(separator: ".", omittingEmptySubsequences: false)
            guard value.utf8.count <= 48, !parts.isEmpty,
                  parts.allSatisfy({ !$0.isEmpty && $0.utf8.allSatisfy { (48...57).contains($0) } }) else { return nil }
            return value
        }
        let entry = ExperienceLibrary.Entry(place: numeric, date: requestedAt, outcome: value,
                                            playerVerified: session != nil, version: safeVersion)
        library.record(entry)
        if let session {
            invalidateEvidence()
            let generation = evidenceGeneration
            Task { [weak self] in
                let key = await Task.detached(priority: .utility) {
                    PerformanceProvider.verifiedStart(of: session)
                }.value
                guard let self, historyEnabled, generation == evidenceGeneration, let key else { return }
                launchEvidence = (entry.id, session.pid, key)
            }
        }
    }

    private func invalidateEvidence() {
        evidenceGeneration = UUID()
        launchEvidence = nil
    }

    func evidence(for reading: ProcessPerformanceReading) -> String? {
        guard historyEnabled, let launchEvidence,
              reading.pid == launchEvidence.pid, reading.startUS == launchEvidence.start else { return nil }
        return launchEvidence.entry
    }

    func saved(_ session: PerformanceSession, association: String?) {
        guard historyEnabled, let association else { return }
        library.link(association, to: session.id, milliseconds: UInt64(session.playerSummary.duration_seconds * 1_000))
    }

    func removed(_ session: UUID) {
        // A formerly enabled archive can still have links.
        if historyEnabled || preferences.bool(forKey: "phase05.history.used") {
            library.unlink(session)
        }
    }

    func setHistory(_ value: Bool) {
        library.mutate({ try $0.history(value) }) {
            self.historyEnabled = value
            if value { self.preferences.set(true, forKey: "phase05.history.used") }
        }
    }

    private func observe(_ report: RobloxReport) {
        if report.isRunning {
            if playerObservedAt == nil { playerObservedAt = Date() }
        } else {
            playerObservedAt = nil
            invalidateEvidence()
        }
        if let detected = report.installations.first(where: { $0.signature == .official })?.version {
            if let knownVersion, knownVersion != detected { notify(.playerUpdated) }
            knownVersion = detected
        }
        if discordSettings.enabled { configureDiscord() }
    }

    private func configureDiscord() {
        guard !shuttingDown else { return }
        guard discordSettings.enabled else {
            presence?.stop()
            discordStatus = .disabled
            return
        }
        if presence == nil {
            let controller = DiscordPresenceController()
            presence = controller
            presenceSubscription = controller.$status.removeDuplicates().sink { [weak self] status in
                self?.discordStatus = status
                if status == .failed { self?.notify(.integrationError) }
            }
        }
        checkDiscordDesktop()
        let activity = playerObservedAt.map { DiscordVerifiedActivity(startedAt: $0) }
        presence?.configure(discordSettings, activity: activity)
    }

    private func reconcileMenu() {
        guard menuEnabled, let appState else {
            companion?.remove()
            companion = nil
            return
        }
        guard companion == nil else { return }
        companion = MenuBarCompanion(state: appState, integrations: self) { [weak self] in self?.openMainWindow?() }
        companion?.setLanguage(language)
    }

    private func reconcileWorkspaceObserver() {
        guard !shuttingDown, appState != nil, mainWindowVisible || menuEnabled || discordSettings.enabled else {
            workspaceObservation = nil
            return
        }
        guard workspaceObservation == nil else { return }
        let center = NSWorkspace.shared.notificationCenter
        workspaceObservation = Publishers.Merge3(
            center.publisher(for: NSWorkspace.didLaunchApplicationNotification),
            center.publisher(for: NSWorkspace.didTerminateApplicationNotification),
            center.publisher(for: NSWorkspace.didActivateApplicationNotification)
        ).sink { [weak self] notification in
            guard let application = notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication,
                  let identifier = application.bundleIdentifier,
                  identifier == "com.roblox.RobloxPlayer" || identifier == "com.hnc.Discord" else { return }
            let activation = notification.name == NSWorkspace.didActivateApplicationNotification
            Task { @MainActor [weak self] in
                guard let self, !shuttingDown, workspaceObservation != nil else { return }
                switch identifier {
                case "com.roblox.RobloxPlayer": await appState?.refresh()
                case "com.hnc.Discord" where !activation:
                    if discordSettings.enabled { configureDiscord() }
                    else if mainWindowVisible || menuEnabled { checkDiscordDesktop() }
                default: break
                }
            }
        }
    }
}

@MainActor
final class FerruApplicationLifecycle: NSObject, NSApplicationDelegate {
    weak var integrations: IntegrationCoordinator?

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        guard let integrations, integrations.needsPresenceShutdown else { return .terminateNow }
        Task {
            await integrations.shutdown()
            sender.reply(toApplicationShouldTerminate: true)
        }
        return .terminateLater
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        !UserDefaults.standard.bool(forKey: IntegrationCoordinator.menuKey)
    }
}
