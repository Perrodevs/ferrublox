import AppKit
import FerruPlatform
import SwiftUI

struct LaunchWindow: View {
    let language: AppLanguage
    @EnvironmentObject private var launch: LaunchController
    @EnvironmentObject private var state: AppState
    @Environment(\.dismiss) private var dismiss

    private var version: String? {
        switch launch.stage {
        case .dispatching(let version), .identifying(let version): return version
        default: return state.report?.installations.first(where: { $0.signature == .official })?.version
        }
    }

    var body: some View {
        LaunchProgressView(language: language, stage: launch.stage, outcome: launch.last?.outcome,
                           version: version, canCancel: launch.canCancel,
                           onCancel: launch.cancel, onClose: { dismiss() })
            .task(id: "\(launch.generation)-\(launch.shouldClose)") {
                guard launch.shouldClose else { return }
                do { try await Task.sleep(nanoseconds: 1_650_000_000) } catch { return }
                if launch.shouldClose { dismiss() }
            }
    }
}

struct LaunchProgressView: View {
    let language: AppLanguage
    let stage: RobloxLaunchStage?
    let outcome: LaunchOutcome?
    let version: String?
    let canCancel: Bool
    let onCancel: () -> Void
    let onClose: () -> Void
    @Environment(\.fluent) private var ink

    private var status: String {
        switch stage {
        case .detecting: return language.text("Buscando Roblox Player…", "Locating Roblox Player…")
        case .validating: return language.text("Verificando la instalación…", "Verifying the installation…")
        case .dispatching: return language.text("Abriendo con macOS…", "Opening with macOS…")
        case .identifying: return language.text("Confirmando el proceso…", "Confirming the process…")
        case nil: return outcome?.title(language) ?? language.text("Listo para abrir Roblox.", "Ready to open Roblox.")
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .center) {
                FluentBrand(size: 47)
                Spacer()
                if let version { Text(version).font(.callout.monospacedDigit()).foregroundStyle(ink.muted) }
            }
            FluentCard(title: "Roblox Player") {
                if stage != nil {
                    FluentProgress(text: status)
                        .accessibilityIdentifier("launch.status")
                } else if case .failure = outcome {
                    FluentNotice(text: status, symbol: "exclamationmark.circle", tone: .error)
                        .accessibilityIdentifier("launch.status")
                } else {
                    Text(status).foregroundStyle(ink.muted)
                        .accessibilityIdentifier("launch.status")
                }
            }
            HStack {
                Spacer()
                if canCancel {
                    Button(language.text("Cancelar", "Cancel"), action: onCancel)
                        .keyboardShortcut(.cancelAction)
                } else if stage == nil {
                    Button(language.text("Cerrar", "Close"), action: onClose)
                        .fluentButton(.primary)
                        .keyboardShortcut(.cancelAction)
                }
            }
        }
        .padding(18)
        .frame(width: 408)
        .background(ink.canvas)
    }
}
