import FerruPlatform
import SwiftUI

struct PerformanceCompare: View {
    let language: AppLanguage
    let sessions: [PerformanceSession]
    let loading: Bool
    @State private var firstID: UUID?
    @State private var secondID: UUID?
    @State private var monitorApp = false
    @State private var metric = LabMetric.cpu
    @State private var result: PerformanceEngine.Comparison?
    @State private var failed = false

    private var t: (String, String) -> String { language.text }
    private var first: PerformanceSession? { sessions.first { $0.id == firstID } }
    private var second: PerformanceSession? { sessions.first { $0.id == secondID } }
    private var requestKey: String { [first?.id.uuidString ?? "", second?.id.uuidString ?? "", String(monitorApp)].joined(separator: "/") }

    var body: some View {
        FluentPage {
            FluentCard {
                if loading && sessions.isEmpty {
                    FluentProgress(text: t("Cargando historial…", "Loading history…"))
                } else if sessions.count < 2 {
                    FluentEmpty(text: t("Guarda dos sesiones para compararlas.", "Save two sessions to compare them."),
                                symbol: "chart.xyaxis.line")
                }
                picker("A · " + t("Referencia", "Baseline"), id: $firstID, excluding: secondID, identifier: "perf.compare.a")
                picker("B · " + t("Comparación", "Candidate"), id: $secondID, excluding: firstID, identifier: "perf.compare.b")
            }
            if let first, let second, first.id != second.id {
                FluentCard(title: t("Evolución", "Trends")) {
                    FluentToggleRow(title: t("Comparar FerruBlox", "Compare FerruBlox"), isOn: $monitorApp)
                        .accessibilityIdentifier("perf.compare.process")
                    Text(monitorApp ? "FerruBlox" : "Roblox")
                        .font(.caption).foregroundStyle(.secondary)
                    Picker(t("Métrica", "Metric"), selection: $metric) {
                        ForEach(LabMetric.allCases, id: \.self) { Text($0.name(language)).tag($0) }
                    }.pickerStyle(.segmented).accessibilityIdentifier("perf.compare.metric")
                    PerformancePlot(language: language, metric: metric, series: [
                        LabSeries(label: "A", points: points(first)), LabSeries(label: "B", points: points(second))
                    ])
                }
                FluentCard(title: t("Diferencias de B respecto de A", "Differences in B relative to A")) {
                    if let result {
                        LabeledContent(t("Duración", "Duration"), value: delta(result.duration_seconds, divisor: 1, unit: "s"))
                        let differences = metric == .cpu ? result.cpu_percent : result.rss_bytes
                        if let differences {
                            let divisor = metric == .memory ? 1_048_576.0 : 1.0
                            let unit = metric == .cpu ? "pp" : "MiB"
                            LabeledContent(t("Promedio", "Mean"), value: delta(differences.mean, divisor: divisor, unit: unit))
                            LabeledContent(t("Mediana", "Median"), value: delta(differences.median, divisor: divisor, unit: unit))
                            LabeledContent(t("Pico", "Peak"), value: delta(differences.max, divisor: divisor, unit: unit))
                        } else { Text(t("Sin muestras comparables de esta métrica.", "No comparable samples for this metric.")) }
                        Text(t("El porcentaje entre paréntesis usa A como referencia. Si A vale cero se omite el cambio relativo.", "Percent change in parentheses is relative to A. A zero baseline has no relative change."))
                            .font(.caption).foregroundStyle(.secondary)
                    } else if failed {
                        FluentNotice(text: t("No se pudo comparar este par de sesiones.", "This pair of sessions could not be compared."),
                                     symbol: "exclamationmark.circle", tone: .error)
                    } else { ProgressView().controlSize(.small) }
                }
                FluentCard(title: t("Condiciones de prueba", "Test conditions")) {
                    DisclosureGroup("A · " + first.displayTitle(language)) {
                        PerformanceConditions(session: first, language: language)
                    }
                    DisclosureGroup("B · " + second.displayTitle(language)) {
                        PerformanceConditions(session: second, language: language)
                    }
                    if first.version != second.version || first.intervalSeconds != second.intervalSeconds || first.system != second.system {
                        Label(t("Las versiones o intervalos de muestreo difieren.", "Versions or sampling intervals differ."), systemImage: "exclamationmark.circle")
                    }
                    Text(t("Para interpretar la diferencia, repite la misma escena, ajustes y duración bajo condiciones térmicas similares. La captura no identifica la experiencia ni los ajustes gráficos.", "To interpret the difference, repeat the same scene, settings and duration under similar thermal conditions. The capture does not identify the experience or graphics settings."))
                        .font(.callout).foregroundStyle(.secondary)
                }
            }
        }
        .task(id: requestKey) {
            result = nil
            failed = false
            guard let first, let second, first.id != second.id else { return }
            let a = points(first), b = points(second)
            let computed = await Task.detached(priority: .userInitiated) { try? PerformanceEngine.compare(a, b) }.value
            guard !Task.isCancelled else { return }
            result = computed
            failed = computed == nil
        }
    }

    private func picker(_ label: String, id: Binding<UUID?>, excluding: UUID?, identifier: String) -> some View {
        Picker(label, selection: id) {
            Text(t("Elegir sesión", "Choose session")).tag(Optional<UUID>.none)
            ForEach(sessions.filter { $0.id != excluding }) { session in
                Text(session.displayTitle(language) + " · " + session.date.formatted(date: .abbreviated, time: .standard))
                    .tag(Optional(session.id))
            }
        }.accessibilityIdentifier(identifier)
    }

    private func points(_ session: PerformanceSession) -> [PerformanceEngine.Point] {
        monitorApp ? session.samples.compactMap(\.ferrublox) : session.samples.map(\.player)
    }

    private func delta(_ change: PerformanceEngine.Delta, divisor: Double, unit: String) -> String {
        func signed(_ value: Double) -> String {
            (value > 0 ? "+" : "") + value.formatted(.number.precision(.fractionLength(1)))
        }
        let relative = change.percent.map { " (" + signed($0) + " %)" } ?? ""
        return signed(change.absolute / divisor) + " " + unit + relative
    }
}
