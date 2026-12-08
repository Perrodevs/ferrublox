import SwiftUI

struct LaunchPreview: View {
    let language: AppLanguage
    @EnvironmentObject private var state: AppState
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 12) {
                Image(systemName: "macwindow")
                    .font(.system(size: 30, weight: .medium))
                    .foregroundStyle(.orange)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 3) {
                    Text("Roblox Player").font(.title2.bold())
                    Text(language.text("Vista previa", "Preview"))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
            Divider()
            if let report = state.report {
                if let first = report.installations.first {
                    LabeledContent(language.text("Versión", "Version"), value: first.version)
                } else {
                    Text(language.text("Cliente no encontrado", "Client not found"))
                }
            }
            HStack(alignment: .center) {
                Text(language.text("El lanzamiento está pendiente.", "Launching is planned for a later version."))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                Button(language.text("Cerrar", "Close")) { dismiss() }
                    .keyboardShortcut(.cancelAction)
            }
        }
        .padding(20)
        .frame(width: 360)
        .task { if state.report == nil { await state.refresh() } }
    }
}
