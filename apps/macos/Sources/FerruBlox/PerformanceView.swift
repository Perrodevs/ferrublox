import FerruPlatform
import SwiftUI

struct PerformanceView: View {
    let language: AppLanguage
    @ObservedObject var connection: ConnectivityController
    @ObservedObject var library: LibraryCoordinator
    @EnvironmentObject private var monitor: PerformanceController
    @State private var pane = "live"
    @State private var metric = LabMetric.cpu
    @State private var title = ""
    @State private var notes = ""
    @State private var confirmDiscard = false

    private var t: (String, String) -> String { language.text }
    private var unavailable: String { t("No disponible", "Unavailable") }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Picker(t("Vista", "View"), selection: $pane) {
                Text(t("En vivo", "Live")).tag("live")
                Text(t("Historial", "History")).tag("history")
                Text(t("Comparar", "Compare")).tag("compare")
            }
            .pickerStyle(.segmented).labelsHidden()
            .padding(.horizontal, FluentLayout.inset).padding(.bottom, 10)
            .accessibilityIdentifier("perf.tabs")
            if let issue = monitor.issue {
                FluentNotice(text: language.labIssue(issue), symbol: "exclamationmark.circle", tone: .warning)
                    .padding(.horizontal, FluentLayout.inset).padding(.bottom, 8)
                    .accessibilityIdentifier("perf.issue")
            }
            if pane == "live" {
                live
            } else if pane == "history" {
                PerformanceHistory(language: language, requestedSession: $library.requestedPerformance)
            } else {
                PerformanceCompare(language: language, sessions: monitor.sessions, loading: monitor.busy)
            }
        }
        .onAppear {
            if library.requestedPerformance != nil { pane = "history" }
            updatePane(pane)
        }
        .onChange(of: library.requestedPerformance) { if $0 != nil { pane = "history" } }
        .onChange(of: pane, perform: updatePane)
        .onDisappear {
            monitor.setVisible(false)
            monitor.setHistoryVisible(false)
        }
        .onChange(of: monitor.pending?.id) { new in
            if new == nil { title = ""; notes = "" }
        }
        .sheet(isPresented: $confirmDiscard) {
            FluentDialog(title: t("¿Descartar la grabación?", "Discard this recording?"), symbol: "trash") {
                Text(t("Las muestras de esta grabación aún no se han guardado.", "The samples in this recording have not been saved yet."))
                    .fixedSize(horizontal: false, vertical: true)
            } actions: {
                Button(t("Cancelar", "Cancel"), role: .cancel) { confirmDiscard = false }
                    .keyboardShortcut(.cancelAction)
                Button(t("Descartar", "Discard"), role: .destructive) {
                    monitor.discard()
                    confirmDiscard = false
                }.fluentButton(.danger)
            }
        }
    }

    private func updatePane(_ name: String) {
        monitor.setVisible(name == "live")
        monitor.setHistoryVisible(name != "live")
    }

    private var live: some View {
        FluentPage {
            FluentCard {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        FluentHeading(title: "Roblox Player")
                        FluentBadge(text: playerStatus, symbol: monitor.latest?.player != nil ? "circle.fill" : "circle",
                                    tone: monitor.latest?.player != nil ? .positive : .neutral)
                    }
                    Spacer()
                    switch monitor.phase {
                    case .idle:
                        Button(t("Iniciar grabación", "Start recording")) { monitor.start() }
                            .fluentButton(.primary)
                            .disabled(monitor.latest?.player == nil || monitor.latest?.playerVersion == nil)
                            .accessibilityIdentifier("perf.start")
                    case .recording:
                        Button(t("Detener grabación", "Stop recording")) { monitor.stop() }
                            .accessibilityIdentifier("perf.stop")
                    case .stopped:
                        Text(t("Grabación detenida", "Recording stopped")).foregroundStyle(.secondary)
                    }
                }
                Picker(t("Intervalo de muestreo", "Sampling interval"), selection: $monitor.interval) {
                    ForEach([1, 2, 5], id: \.self) { Text("\($0) s").tag($0) }
                }.disabled(monitor.phase == .recording).accessibilityIdentifier("perf.interval")
                if monitor.phase == .recording || monitor.pending != nil {
                    LabeledContent(t("Duración de la grabación", "Recording duration"), value: labDuration(monitor.elapsed))
                    LabeledContent(t("Muestras", "Samples"), value: String(monitor.captured))
                }
                if monitor.pending != nil {
                    TextField(t("Nombre de la sesión", "Session name"), text: $title)
                        .onChange(of: title) { if $0.count > 80 { title = String($0.prefix(80)) } }
                        .accessibilityIdentifier("perf.name")
                    TextField(t("Notas opcionales", "Optional notes"), text: $notes, axis: .vertical)
                        .lineLimit(1...3)
                        .onChange(of: notes) { if $0.count > 400 { notes = String($0.prefix(400)) } }
                        .accessibilityIdentifier("perf.notes")
                    HStack {
                        Button(t("Guardar sesión", "Save session")) {
                            monitor.save(title: title.trimmingCharacters(in: .whitespacesAndNewlines), notes: notes)
                        }.fluentButton(.primary).accessibilityIdentifier("perf.save")
                        Button(t("Descartar…", "Discard…")) { confirmDiscard = true }
                            .accessibilityIdentifier("perf.discard")
                    }.disabled(monitor.busy)
                }
            }
            FluentCard(title: t("Muestras recientes de Roblox", "Recent Roblox samples")) {
                Picker(t("Métrica", "Metric"), selection: $metric) {
                    ForEach(LabMetric.allCases, id: \.self) { Text($0.name(language)).tag($0) }
                }.pickerStyle(.segmented).accessibilityIdentifier("perf.liveMetric")
                PerformancePlot(language: language, metric: metric, series: [
                    LabSeries(label: "Roblox", points: monitor.live.map(\.player))
                ])
                LabeledContent("CPU", value: labCPU(monitor.current?.player.cpu_percent, fallback: unavailable))
                LabeledContent(t("Memoria residente", "Resident memory"), value: labMemory(monitor.current?.player.rss_bytes, fallback: unavailable))
                Text(t("100 % de CPU equivale a un núcleo. La memoria residente se mide en MiB.", "100% CPU represents one core. Resident memory is measured in MiB."))
                    .font(.caption).foregroundStyle(.secondary)
            }
            HStack(alignment: .top, spacing: FluentLayout.gap) {
                FluentCard(title: "FerruBlox") {
                    LabeledContent("CPU", value: labCPU(monitor.ownCurrent?.cpu_percent, fallback: unavailable))
                    LabeledContent(t("Memoria residente", "Resident memory"), value: labMemory(monitor.ownCurrent?.rss_bytes, fallback: unavailable))
                }
                FluentCard(title: t("Sistema", "System")) {
                    LabeledContent(t("Estado térmico", "Thermal state"), value: language.labState(monitor.latest?.thermal))
                    LabeledContent(t("Presión de memoria", "Memory pressure"), value: language.labState(monitor.latest?.pressure))
                }
            }
            if !recommendations.isEmpty {
                FluentCard(title: t("Recomendaciones", "Recommendations")) {
                    ForEach(recommendations, id: \.self) {
                        FluentNotice(text: $0, symbol: "lightbulb", tone: .warning)
                    }
                }
            }
            FluentCard(title: t("Fuentes de Roblox", "Roblox sources")) {
                LabeledContent(t("Memoria privada", "Private memory"), value: labMemory(monitor.current?.player.private_bytes, fallback: unavailable))
                LabeledContent("FPS", value: unavailable)
                LabeledContent(t("Tiempo por fotograma", "Frame time"), value: unavailable)
                Text(t("FerruBlox carece de una fuente externa verificada de fotogramas para este cliente.", "FerruBlox has no verified external frame measurement source for this client."))
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
    }

    private var playerStatus: String {
        guard let reading = monitor.latest else { return t("Esperando la primera muestra…", "Waiting for the first sample…") }
        switch reading.playerState {
        case "running":
            let labels = [t("En ejecución", "Running"), reading.player.map { "PID \($0.pid)" }, reading.playerVersion]
            return labels.compactMap { $0 }.joined(separator: " · ")
        case "notRunning": return t("Sin proceso activo", "Not running")
        default: return t("Proceso sin verificar", "Process unverified")
        }
    }

    private var recommendations: [String] {
        var result = [String]()
        if let state = monitor.latest?.thermal, ["serious", "critical"].contains(state) {
            result.append(t("macOS informa un estado térmico ", "macOS reports a thermal state of ") + language.labState(state) + t(". Pausa la prueba y repítela cuando la temperatura se estabilice.", ". Pause the test and repeat when temperature stabilizes."))
        }
        if let state = monitor.latest?.pressure, ["warning", "critical"].contains(state) {
            result.append(t("La presión de memoria del sistema indica ", "System memory pressure reports ") + language.labState(state) + t(". Revisa el consumo de las apps en Monitor de Actividad.", ". Check app memory use in Activity Monitor."))
        }
        let recent = monitor.live.suffix(6)
        if recent.count == 6, recent.allSatisfy({ ($0.player.cpu_percent ?? 0) >= 100 }) {
            result.append(t("Roblox usó al menos un núcleo en seis muestras consecutivas. Compara otra sesión con menor calidad gráfica en los ajustes oficiales.", "Roblox used at least one core across six consecutive samples. Compare another session with lower graphics quality in the official settings."))
        }
        if let failure = connection.result?.failure {
            result.append(t("La última prueba HTTPS del servicio de versiones falló", "The last version-service HTTPS probe failed") + " (" + failure + "). " + t("Consulta el resultado en Diagnóstico.", "Check the result in Diagnostics."))
        }
        return result
    }
}

func labCPU(_ value: Double?, fallback: String) -> String {
    value.map { $0.formatted(.number.precision(.fractionLength(1))) + " %" } ?? fallback
}

func labMemory(_ bytes: UInt64?, fallback: String) -> String {
    bytes.map { (Double($0) / 1_048_576).formatted(.number.precision(.fractionLength(1))) + " MiB" } ?? fallback
}

func labDuration(_ seconds: Double) -> String {
    guard let total = Int64(exactly: seconds.rounded(.down)), total >= 0 else { return "—" }
    return String(format: "%lld:%02lld:%02lld", total / 3600, total / 60 % 60, total % 60)
}

extension AppLanguage {
    func labState(_ key: String?) -> String {
        switch key {
        case "nominal": return "Nominal"
        case "normal": return "Normal"
        case "fair": return text("Moderado", "Fair")
        case "serious": return text("Grave", "Serious")
        case "critical": return text("Crítico", "Critical")
        case "warning": return text("Advertencia", "Warning")
        default: return text("No disponible", "Unavailable")
        }
    }

    func labIssue(_ code: String) -> String {
        switch code {
        case "summary": return text("No se pudo calcular el resumen.", "Could not calculate the summary.")
        case "empty": return text("La grabación terminó antes de recibir una muestra.", "Recording ended before a sample arrived.")
        case "limit": return text("Se alcanzó el límite de muestras. Guarda la grabación.", "Sample limit reached. Save this recording.")
        case "playerUnavailable": return text("Se detuvo la grabación tras tres lecturas sin poder verificar Roblox.", "Recording stopped after three readings could not verify Roblox.")
        case "playerStopped": return text("Cambió o terminó el proceso de Roblox.", "The Roblox process changed or ended.")
        case "full": return text("El historial admite 20 sesiones. Elimina una para guardar otra.", "History holds 20 sessions. Delete one before saving another.")
        case "exists": return text("Ya existe ese archivo. Elige un nombre nuevo.", "That file already exists. Choose a new name.")
        default: return text("No se completó la operación. Revisa el acceso a la carpeta y el historial.", "Operation did not complete. Check folder access and session history.")
        }
    }
}
