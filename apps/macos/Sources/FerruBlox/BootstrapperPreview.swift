import FerruPlatform
import SwiftUI

enum BootstrapperSample: String, CaseIterable, Identifiable {
    case detection, validation, dispatch, identification, success, failure, cancelled

    var id: Self { self }

    var stage: RobloxLaunchStage? {
        switch self {
        case .detection: return .detecting
        case .validation: return .validating
        case .dispatch: return .dispatching(version: Self.version)
        case .identification: return .identifying(version: Self.version)
        case .success, .failure, .cancelled: return nil
        }
    }

    var outcome: LaunchOutcome? {
        switch self {
        case .success: return .started
        case .failure: return .failure(.untrusted)
        case .cancelled: return .cancelled
        case .detection, .validation, .dispatch, .identification: return nil
        }
    }

    var canCancel: Bool { self == .detection || self == .validation }
    static let version = "0.0.0"

    func title(_ language: AppLanguage) -> String {
        switch self {
        case .detection: return language.text("Detección", "Detection")
        case .validation: return language.text("Verificación", "Verification")
        case .dispatch: return language.text("Apertura", "Opening")
        case .identification: return language.text("Confirmación", "Confirmation")
        case .success: return language.text("Completado", "Completed")
        case .failure: return "Error"
        case .cancelled: return language.text("Cancelado", "Cancelled")
        }
    }
}

struct BootstrapperPreview: View {
    let language: AppLanguage
    let theme: BootstrapperTheme
    var reduceMotion = false
    @State private var sample: BootstrapperSample = .validation
    @Environment(\.dismiss) private var dismiss
    @Environment(\.fluent) private var ink

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(theme.title(language)).font(.title2.weight(.semibold)).accessibilityAddTraits(.isHeader)
                    Text(theme.detail(language)).font(.caption).foregroundStyle(ink.muted)
                }
                Spacer()
                Button(language.text("Listo", "Done")) { dismiss() }
                    .keyboardShortcut(.cancelAction)
            }
            Text(language.text("Ensayo local con datos de ejemplo.", "Local preview with sample data."))
                .font(.caption)
                .foregroundStyle(ink.muted)
            FluentChoice(title: language.text("Estado simulado", "Simulated state"), selection: $sample) {
                ForEach(BootstrapperSample.allCases) { state in
                    Text(state.title(language)).tag(state)
                }
            }
            .accessibilityIdentifier("launch.preview.state")
            LaunchProgressView(language: language, stage: sample.stage, outcome: sample.outcome,
                               version: BootstrapperSample.version, canCancel: sample.canCancel,
                               onCancel: { sample = .cancelled }, onClose: { dismiss() },
                               theme: theme, reduceMotion: reduceMotion, isSimulation: true)
                .fluentSurface(ink.canvas, border: ink.border)
        }
        .padding(18)
        .frame(width: theme.panelWidth + 36)
        .background(ink.canvas)
        .accessibilityIdentifier("launch.preview")
    }
}
