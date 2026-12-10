import AppKit
import FerruPlatform
import Network
import SwiftUI

enum LaunchOutcome {
    case started, reused, experience, cancelled, failure(RobloxLaunchError)

    func title(_ l: AppLanguage) -> String {
        switch self {
        case .started: return l.text("Roblox abierto", "Roblox opened")
        case .reused: return l.text("Sesión existente activada", "Existing session activated")
        case .experience: return l.text("Experiencia enviada a Roblox", "Experience sent to Roblox")
        case .cancelled: return l.text("Lanzamiento cancelado", "Launch cancelled")
        case .failure(let error): return error.message(l)
        }
    }
}

extension RobloxLaunchError {
    func message(_ l: AppLanguage) -> String {
        switch self {
        case .busy: return l.text("Ya hay una apertura en curso.", "A launch is already in progress.")
        case .invalidPlaceID: return l.text("Escribe un Place ID válido usando sólo dígitos.", "Enter a valid Place ID using digits only.")
        case .notInstalled: return l.text("Instala Roblox Player desde Roblox y vuelve a intentar.", "Install Roblox Player from Roblox and try again.")
        case .untrusted: return l.text("No se pudo verificar una copia oficial de Roblox Player.", "An official copy of Roblox Player could not be verified.")
        case .conflictingProcess: return l.text("Hay otra copia de Roblox activa. Ciérrala y vuelve a intentar.", "Another copy of Roblox is active. Close it and try again.")
        case .dispatchFailed: return l.text("macOS no pudo abrir el cliente. Intenta abrir Roblox desde Finder.", "macOS could not open the client. Try opening Roblox from Finder.")
        case .unconfirmed: return l.text("No se pudo confirmar el proceso de Roblox. Revisa si se abrió antes de reintentar.", "The Roblox process could not be confirmed. Check whether it opened before trying again.")
        case .cancelled: return l.text("Lanzamiento cancelado.", "Launch cancelled.")
        }
    }
}

struct LaunchRecord {
    let outcome: LaunchOutcome
    let duration: TimeInterval
    let pid: Int32?
}

enum NetworkCheck {
    case idle, checking, available, unavailable, unknown

    func title(_ l: AppLanguage) -> String {
        switch self {
        case .idle: return l.text("Sin comprobar", "Not checked")
        case .checking: return l.text("Comprobando…", "Checking…")
        case .available: return l.text("Ruta de red disponible", "Network path available")
        case .unavailable: return l.text("Sin ruta de red disponible", "No network path available")
        case .unknown: return l.text("Estado indeterminado", "Undetermined")
        }
    }
}

@MainActor
final class LaunchController: ObservableObject {
    @Published private(set) var stage: RobloxLaunchStage?
    @Published private(set) var last: LaunchRecord?
    @Published private(set) var failures: [RobloxLaunchError] = []
    @Published private(set) var generation = 0
    @Published private(set) var network = NetworkCheck.idle

    private let launcher = RobloxLauncher()
    private var task: Task<Void, Never>?
    private var networkMonitor: NWPathMonitor?

    var busy: Bool { stage != nil }
    var canCancel: Bool {
        switch stage {
        case .detecting, .validating: return true
        default: return false
        }
    }
    var shouldClose: Bool {
        guard !busy, let last else { return false }
        switch last.outcome {
        case .failure: return false
        default: return true
        }
    }

    func start(place: String?, state: AppState, integrations: IntegrationCoordinator? = nil) {
        guard task == nil else { return }
        generation += 1
        stage = .detecting
        let requestedAt = Date()
        let started = ProcessInfo.processInfo.systemUptime
        task = Task { [self] in
            do {
                let result = try await launcher.launch(placeID: place) { next in
                    self.stage = next
                }
                let outcome: LaunchOutcome = place != nil ? .experience : (result.reused ? .reused : .started)
                last = LaunchRecord(outcome: outcome, duration: result.duration, pid: result.session.pid)
                integrations?.launchFinished(place: place, requestedAt: requestedAt, outcome: outcome, session: result.session)
            } catch {
                let failure = error as? RobloxLaunchError ?? .dispatchFailed
                let cancelled = failure == .cancelled || error is CancellationError
                if !cancelled {
                    failures = Array(([failure] + failures).prefix(5))
                }
                let outcome: LaunchOutcome = cancelled ? .cancelled : .failure(failure)
                last = LaunchRecord(outcome: outcome, duration: ProcessInfo.processInfo.systemUptime - started, pid: nil)
                integrations?.launchFinished(place: place, requestedAt: requestedAt, outcome: outcome, session: nil)
            }
            stage = nil
            task = nil
            await state.refresh()
        }
    }

    func cancel() { if canCancel { task?.cancel() } }

    func checkNetwork() {
        guard networkMonitor == nil else { return }
        let monitor = NWPathMonitor()
        networkMonitor = monitor
        network = .checking
        monitor.pathUpdateHandler = { [weak self, weak monitor] path in
            let status = path.status
            Task { @MainActor in
                guard let self, let monitor, self.networkMonitor === monitor else { return }
                self.finishNetwork(status == .satisfied ? .available : (status == .unsatisfied ? .unavailable : .unknown))
            }
        }
        monitor.start(queue: DispatchQueue(label: "dev.posho.FerruBlox.network-check"))
        Task { [weak self, weak monitor] in
            try? await Task.sleep(nanoseconds: 2_000_000_000)
            guard let self, let monitor, self.networkMonitor === monitor else { return }
            self.finishNetwork(.unknown)
        }
    }

    private func finishNetwork(_ result: NetworkCheck) {
        networkMonitor?.cancel()
        networkMonitor = nil
        network = result
    }

    // Only typed outcomes, reviewed vocabulary and numeric official versions are exported.
    func anonymized(report: RobloxReport?, language: AppLanguage) -> String {
        let l = language
        let engine = report?.engineVersion ?? RobloxInspector.engineVersion
        var lines = ["FerruBlox \(engine) · macOS ARM64"]
        if let report {
            lines.append(l.text("Instalaciones", "Installations") + " · " + String(report.installations.count))
            lines.append(l.text("Sesión activa", "Active session") + " · " + String(report.isRunning))
            for app in report.installations {
                let knownVersion = app.version.utf8.count <= 48 && !app.version.isEmpty &&
                    app.version.utf8.allSatisfy { (48...57).contains($0) || $0 == 46 }
                let version = app.signature == .official && knownVersion ? app.version : "—"
                lines.append([version, app.architectureText(l), app.signature.description(l)].joined(separator: " · "))
            }
        }
        if let last {
            lines.append(last.outcome.title(l) + " · " + String(Int(last.duration * 1000)) + " ms")
        }
        for failure in failures { lines.append(failure.message(l)) }
        lines.append(network.title(l))
        return lines.joined(separator: "\n")
    }
}
