import AppKit
import FerruPlatform
import SwiftUI

struct LaunchWindow: View {
    let language: AppLanguage
    @EnvironmentObject private var launch: LaunchController
    @EnvironmentObject private var state: AppState
    @Environment(\.dismiss) private var dismiss

    private var status: String {
        switch launch.stage {
        case .detecting: return language.text("Buscando Roblox Player…", "Locating Roblox Player…")
        case .validating: return language.text("Verificando la instalación…", "Verifying the installation…")
        case .dispatching: return language.text("Abriendo con macOS…", "Opening with macOS…")
        case .identifying: return language.text("Confirmando el proceso…", "Confirming the process…")
        case nil: return launch.last?.outcome.title(language) ?? language.text("Listo para abrir Roblox.", "Ready to open Roblox.")
        }
    }

    private var version: String? {
        switch launch.stage {
        case .dispatching(let version), .identifying(let version): return version
        default: return state.report?.installations.first(where: { $0.signature == .official })?.version
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 12) {
                Image(nsImage: NSApplication.shared.applicationIconImage)
                    .resizable().frame(width: 48, height: 48).accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 3) {
                    Text("Roblox Player").font(.title2.bold())
                    if let version { Text(version).font(.callout.monospacedDigit()).foregroundStyle(.secondary) }
                }
            }
            Divider()
            HStack(alignment: .center, spacing: 10) {
                if launch.busy { ProgressView().controlSize(.small) }
                Text(status).fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("launch.status")
            }
            HStack {
                Spacer()
                if launch.canCancel {
                    Button(language.text("Cancelar", "Cancel")) { launch.cancel() }
                        .keyboardShortcut(.cancelAction)
                } else if !launch.busy {
                    Button(language.text("Cerrar", "Close")) { dismiss() }
                        .keyboardShortcut(.cancelAction)
                }
            }
        }
        .padding(20)
        .frame(width: 370)
        .task(id: "\(launch.generation)-\(launch.shouldClose)") {
            guard launch.shouldClose else { return }
            do { try await Task.sleep(nanoseconds: 1_650_000_000) } catch { return }
            if launch.shouldClose { dismiss() }
        }
    }
}
