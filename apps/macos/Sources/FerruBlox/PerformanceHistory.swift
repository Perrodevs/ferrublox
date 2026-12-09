import AppKit
import FerruPlatform
import SwiftUI
import UniformTypeIdentifiers

struct PerformanceHistory: View {
    let language: AppLanguage
    @EnvironmentObject private var monitor: PerformanceController
    @State private var selected: PerformanceSession?
    @State private var deleteTarget: PerformanceSession?
    @State private var renameTarget: PerformanceSession?
    @State private var name = ""

    private var t: (String, String) -> String { language.text }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("\(monitor.sessions.count) / \(PerformanceArchive.sessionLimit)")
                    .font(.callout.monospacedDigit()).foregroundStyle(.secondary)
                Spacer()
                Button { monitor.refreshArchive() } label: { Image(systemName: "arrow.clockwise") }
                    .accessibilityLabel(t("Recargar historial", "Reload history"))
                    .accessibilityIdentifier("perf.reload")
            }.padding(.horizontal, 24)
            if monitor.unreadable > 0 {
                Label(t("Archivos de sesión ilegibles", "Unreadable session files") + " · " + String(monitor.unreadable), systemImage: "exclamationmark.circle")
                    .font(.caption).foregroundStyle(.secondary).padding(.horizontal, 24)
            }
            if monitor.sessions.isEmpty {
                Text(t("Las sesiones guardadas aparecerán aquí.", "Saved sessions will appear here."))
                    .foregroundStyle(.secondary).padding(.horizontal, 24)
                Spacer()
            } else {
                List(monitor.sessions) { session in
                    HStack {
                        Button { selected = session } label: {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(session.displayTitle(language)).font(.headline)
                                Text(session.date.formatted(date: .abbreviated, time: .standard) + " · " + labDuration(session.playerSummary.duration_seconds))
                                    .font(.caption).foregroundStyle(.secondary)
                            }.frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
                        }.buttonStyle(.plain).accessibilityIdentifier("perf.session." + session.id.uuidString)
                        Menu {
                            Button(t("Renombrar…", "Rename…")) { name = session.title; renameTarget = session }
                            Button(t("Exportar JSON…", "Export JSON…")) { export(session, csv: false) }
                            Button(t("Exportar CSV…", "Export CSV…")) { export(session, csv: true) }
                            Divider()
                            Button(t("Eliminar…", "Delete…"), role: .destructive) { deleteTarget = session }
                        } label: { Image(systemName: "ellipsis.circle") }
                        .menuStyle(.borderlessButton).fixedSize()
                        .accessibilityLabel(t("Opciones de sesión", "Session options"))
                        .accessibilityIdentifier("perf.menu." + session.id.uuidString)
                    }.padding(.vertical, 5)
                }.listStyle(.inset)
            }
        }.disabled(monitor.busy)
        .alert(t("Nombre de la sesión", "Session name"), isPresented: presentation($renameTarget), presenting: renameTarget) { target in
            TextField(t("Nombre", "Name"), text: $name)
            Button(t("Guardar", "Save")) {
                monitor.rename(target, title: name.trimmingCharacters(in: .whitespacesAndNewlines))
            }
            Button(t("Cancelar", "Cancel"), role: .cancel) {}
        }
        .alert(t("¿Eliminar esta sesión?", "Delete this session?"), isPresented: presentation($deleteTarget), presenting: deleteTarget) { target in
            Button(t("Eliminar", "Delete"), role: .destructive) { monitor.delete(target.id) }
            Button(t("Cancelar", "Cancel"), role: .cancel) {}
        } message: { target in Text(target.displayTitle(language)) }
        .sheet(item: $selected) { session in
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text(session.displayTitle(language)).font(.title2.bold())
                    Spacer()
                    Button(t("Cerrar", "Close")) { selected = nil }.keyboardShortcut(.cancelAction)
                }
                ScrollView {
                    VStack(alignment: .leading, spacing: 10) {
                        PerformanceConditions(session: session, language: language)
                        Divider()
                        ForEach(LabMetric.allCases, id: \.self) { metric in
                            let values = metric == .cpu ? session.playerSummary.cpu_percent : session.playerSummary.rss_bytes
                            Text("Roblox · " + metric.name(language)).font(.headline)
                            if let values {
                                ForEach([("mean", t("Promedio", "Mean"), values.mean), ("median", t("Mediana", "Median"), values.median), ("max", t("Pico", "Peak"), values.max)], id: \.0) { row in
                                    let n = metric == .memory ? row.2 / 1_048_576 : row.2
                                    LabeledContent(row.1, value: n.formatted(.number.precision(.fractionLength(1))) + " " + metric.unit)
                                }
                            } else { Text(t("No disponible", "Unavailable")).foregroundStyle(.secondary) }
                        }
                    }.frame(maxWidth: .infinity, alignment: .leading)
                }
            }.padding(20).frame(width: 420, height: 395)
        }
    }

    private func presentation(_ target: Binding<PerformanceSession?>) -> Binding<Bool> {
        Binding(get: { target.wrappedValue != nil }, set: { if !$0 { target.wrappedValue = nil } })
    }

    private func export(_ session: PerformanceSession, csv: Bool) {
        let panel = NSSavePanel()
        panel.title = csv ? t("Exportar muestras CSV", "Export CSV samples") : t("Exportar sesión JSON", "Export JSON session")
        panel.nameFieldStringValue = "FerruBlox-" + String(session.id.uuidString.prefix(8)) + (csv ? ".csv" : ".json")
        panel.allowedContentTypes = csv ? [.commaSeparatedText] : [.json]
        panel.message = csv ? t("Exporta muestras y estados del sistema.", "Exports samples and system states.") :
            t("Incluye el nombre y las notas que guardaste.", "Includes the name and notes you saved.")
        if panel.runModal() == .OK, let url = panel.url { monitor.export(session, to: url, csv: csv) }
    }
}

extension PerformanceSession {
    func displayTitle(_ language: AppLanguage) -> String {
        title.isEmpty ? language.text("Sesión sin nombre", "Untitled session") : title
    }
}

struct PerformanceConditions: View {
    let session: PerformanceSession
    let language: AppLanguage

    var body: some View {
        let states = { (values: [String]) in Set(values).sorted().map { language.labState($0) }.joined(separator: ", ") }
        LabeledContent("Roblox", value: session.version)
        LabeledContent("macOS", value: session.system)
        LabeledContent(language.text("Intervalo", "Interval"), value: "\(session.intervalSeconds) s")
        LabeledContent(language.text("Muestras", "Samples"), value: String(session.samples.count))
        LabeledContent(language.text("Duración", "Duration"), value: labDuration(session.playerSummary.duration_seconds))
        LabeledContent(language.text("Térmico", "Thermal"), value: states(session.samples.map(\.thermal)))
        LabeledContent(language.text("Presión de memoria", "Memory pressure"), value: states(session.samples.map(\.pressure)))
        if !session.notes.isEmpty { Text(session.notes).textSelection(.enabled) }
    }
}
