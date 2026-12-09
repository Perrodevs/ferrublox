import FerruPlatform
import SwiftUI

struct MainWindow: View {
    @Binding var theme: AppTheme
    @Binding var language: AppLanguage
    @EnvironmentObject private var state: AppState
    @EnvironmentObject private var launch: LaunchController
    @Environment(\.colorSchemeContrast) private var contrast
    @FocusState private var sidebarFocused: Bool
    @State private var placeID = ""
    @State private var copyStatus: Bool?
    @StateObject private var performance = PerformanceController()
    @StateObject private var connection = ConnectivityController()
    @StateObject private var flagsSession = FastFlagsSession()
    @State private var checkingDraft = false
    @State private var launchWarning: String?
    @State private var pendingPlace: String?
    @State private var showLaunchWarning = false
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        NavigationSplitView {
            ScrollView {
                VStack(alignment: .leading, spacing: 3) {
                    ForEach(Panel.allCases, id: \.self) { panel in
                        let selected = state.panel == panel
                        Button {
                            state.panel = panel
                            sidebarFocused = true
                        } label: {
                            Label {
                                Text(panel.title(language))
                            } icon: {
                                Image(systemName: panel.symbol)
                                    .foregroundStyle(selected ? Color.white : .orange)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.vertical, 5)
                            .padding(.horizontal, 8)
                            .foregroundStyle(selected ? Color.white : .primary)
                            .background {
                                if selected {
                                    RoundedRectangle(cornerRadius: 5)
                                        .fill(contrast == .increased ? Color(red: 0.40, green: 0.15, blue: 0.04) : Color(red: 0.61, green: 0.25, blue: 0.10))
                                }
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(selected ? .isSelected : [])
                        .accessibilityIdentifier("nav." + panel.rawValue)
                    }
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
            }
            .accessibilityLabel(language.text("Barra lateral", "Sidebar"))
            .focusable()
            .focused($sidebarFocused)
            .onMoveCommand { direction in
                let panels = Panel.allCases
                guard let current = state.panel, let index = panels.firstIndex(of: current) else { return }
                if direction == .down && index + 1 < panels.count { state.panel = panels[index + 1] }
                if direction == .up && index > 0 { state.panel = panels[index - 1] }
            }
            .navigationSplitViewColumnWidth(min: 155, ideal: 180, max: 225)
            .navigationTitle("FerruBlox")
        } detail: {
            let panel = state.panel ?? .general
            VStack(alignment: .leading, spacing: 0) {
                Text(panel.title(language))
                    .font(.largeTitle.bold())
                    .accessibilityAddTraits(.isHeader)
                    .padding(.horizontal, 24)
                    .padding(.top, 20)
                    .padding(.bottom, 6)
                if panel == .performance {
                    PerformanceView(language: language, connection: connection)
                        .environmentObject(performance)
                        .onDisappear { performance.setVisible(false) }
                } else if panel == .fastFlags {
                    FastFlagsView(language: language) { state.lastDraftRevision = $0 }
                        .environmentObject(flagsSession)
                } else {
                    Form {
                        switch panel {
                        case .general: general
                        case .appearance: appearance
                        case .diagnostics: diagnostics
                        case .about: about
                        case .fastFlags, .performance: EmptyView()
                        }
                    }
                    .formStyle(.grouped)
                }
            }
            .background(Color(nsColor: .windowBackgroundColor))
            .toolbar {
                if panel == .general || panel == .diagnostics {
                    Button {
                        Task { await state.refresh() }
                    } label: {
                        Label(language.text("Actualizar", "Refresh"), systemImage: "arrow.clockwise")
                    }
                    .help(language.text("Volver a inspeccionar Roblox (⌘R)", "Inspect Roblox again (⌘R)"))
                    .accessibilityIdentifier("inspection.refresh")
                    .disabled(state.inspecting)
                }
            }
        }
        .frame(minWidth: 635, minHeight: 435)
        .alert(language.text("Configuración de FerruBlox", "FerruBlox configuration"),
               isPresented: $showLaunchWarning) {
            Button(language.text("Abrir Roblox normalmente", "Open Roblox normally")) {
                sendLaunch(place: pendingPlace)
            }
            Button(language.text("Cancelar", "Cancel"), role: .cancel) { pendingPlace = nil }
        } message: {
            Text(launchWarning ?? "")
        }
        .onReceive(NSWorkspace.shared.notificationCenter.publisher(for: NSWorkspace.didLaunchApplicationNotification), perform: updateOnPlayerEvent)
        .onReceive(NSWorkspace.shared.notificationCenter.publisher(for: NSWorkspace.didTerminateApplicationNotification), perform: updateOnPlayerEvent)
        .onReceive(NSWorkspace.shared.notificationCenter.publisher(for: NSWorkspace.didActivateApplicationNotification), perform: updateOnPlayerEvent)
        .task {
            if state.report == nil { await state.refresh() }
        }
    }

    @ViewBuilder private var general: some View {
        if let report = state.report {
            Section(language.text("Cliente instalado", "Installed client")) {
                if report.installations.isEmpty {
                    Label(language.text("Roblox Player no encontrado", "Roblox Player not found"), systemImage: "magnifyingglass")
                    Text(language.text("Actualiza la inspección después de instalar el cliente oficial.", "Refresh the inspection after installing the official client."))
                        .foregroundStyle(.secondary)
                }
                ForEach(report.installations, id: \.url) { app in
                    HStack(spacing: 12) {
                        Image(systemName: "shippingbox")
                            .font(.system(size: 28, weight: .medium))
                            .foregroundStyle(.orange)
                            .accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: 3) {
                            Text("Roblox Player").font(.headline)
                            Text(app.url.lastPathComponent).font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                        Text(app.architectureText(language))
                            .font(.system(.callout, design: .monospaced))
                            .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 4)
                    LabeledContent(language.text("Versión", "Version"), value: app.version)
                    LabeledContent(language.text("Firma del cliente", "Client signature"), value: app.signature.description(language))
                }
                LabeledContent(language.text("Proceso", "Process"), value: runningText(report))
            }
        } else {
            inspectionStatus
        }
        Section(language.text("Lanzamiento", "Launch")) {
            Button {
                begin(place: nil)
            } label: {
                Label(language.text("Abrir Roblox", "Open Roblox"), systemImage: "play.fill")
            }
            .buttonStyle(.borderedProminent)
            .tint(Color(red: 0.61, green: 0.25, blue: 0.10))
            .accessibilityIdentifier("launch.player")
            HStack {
                TextField(language.text("Place ID de la experiencia", "Experience Place ID"), text: $placeID)
                    .textFieldStyle(.roundedBorder)
                    .accessibilityIdentifier("launch.placeID")
                    .onSubmit { if !placeID.isEmpty && !launch.busy { begin(place: placeID) } }
                Button(language.text("Abrir experiencia", "Open experience")) { begin(place: placeID) }
                    .disabled(placeID.isEmpty)
                    .accessibilityIdentifier("launch.experience")
            }
        }
        .disabled(launch.busy || checkingDraft)
    }

    private func begin(place: String?) {
        guard !launch.busy, !checkingDraft else { return }
        checkingDraft = true
        Task {
            defer { checkingDraft = false }
            do {
                let config = ConfigurationEngine.local
                let pending = flagsSession.pendingJSON
                let draft = try await Task.detached(priority: .userInitiated) {
                    if let pending { _ = try config.parse(pending) }
                    return try config.state()
                }.value
                if let last = state.lastDraftRevision, last != draft.revision {
                    confirmLaunch(place, message: language.text(
                        "El borrador cambió fuera del editor. Revísalo en FastFlags. Puedes abrir Roblox con su configuración actual.",
                        "The draft changed outside the editor. Review it in FastFlags. You can open Roblox with its current settings."
                    ))
                } else if !draft.valid {
                    confirmLaunch(place, message: language.text(
                        "El archivo del borrador contiene errores. Revísalo en FastFlags o restaura un respaldo.",
                        "The draft file has errors. Review it in FastFlags or restore a backup."
                    ))
                } else if pending != nil {
                    confirmLaunch(place, message: language.text(
                        "Hay cambios sin guardar en FastFlags. Puedes abrir Roblox con su configuración actual.",
                        "FastFlags has unsaved changes. You can open Roblox with its current settings."
                    ))
                } else if draft.exists && draft.json.trimmingCharacters(in: .whitespacesAndNewlines) != "{}" {
                    confirmLaunch(place, message: language.text(
                        "Hay un borrador guardado en FerruBlox. La aplicación en Roblox está bloqueada en esta versión de macOS.",
                        "FerruBlox has a saved draft. Applying it to Roblox is blocked on this macOS build."
                    ))
                } else {
                    state.lastDraftRevision = draft.revision
                    sendLaunch(place: place)
                }
            } catch {
                confirmLaunch(place, message: language.text(
                    "No se pudo validar el borrador. Revísalo en FastFlags. Puedes abrir Roblox con su configuración actual.",
                    "The draft could not be validated. Review it in FastFlags. You can open Roblox with its current settings."
                ))
            }
        }
    }

    private func confirmLaunch(_ place: String?, message: String) {
        pendingPlace = place
        launchWarning = message
        showLaunchWarning = true
    }

    private func sendLaunch(place: String?) {
        pendingPlace = nil
        openWindow(id: "launcher")
        launch.start(place: place, state: state)
    }

    private func updateOnPlayerEvent(_ event: Notification) {
        guard let app = event.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication,
              app.bundleIdentifier == "com.roblox.RobloxPlayer" else { return }
        Task { await state.refresh() }
    }

    private var appearance: some View {
        Group {
            Section(language.text("Pantalla", "Display")) {
                Picker(language.text("Tema", "Theme"), selection: $theme) {
                    Text(language.text("Automático", "Automatic")).tag(AppTheme.system)
                    Text(language.text("Claro", "Light")).tag(AppTheme.light)
                    Text(language.text("Oscuro", "Dark")).tag(AppTheme.dark)
                }
                .pickerStyle(.segmented)
                .accessibilityIdentifier("appearance.theme")
            }
            Section(language.text("Idioma de la aplicación", "App language")) {
                Picker(language.text("Idioma", "Language"), selection: $language) {
                    Text(language.text("Del sistema", "System default")).tag(AppLanguage.system)
                    Text("Español").tag(AppLanguage.es)
                    Text("English").tag(AppLanguage.en)
                }
                .accessibilityIdentifier("appearance.language")
            }
        }
    }

    @ViewBuilder private var diagnostics: some View {
        if let report = state.report {
            Section(language.text("Última inspección", "Latest inspection")) {
                LabeledContent(language.text("Instalaciones detectadas", "Installations found"), value: String(report.installations.count))
                LabeledContent(language.text("Proceso de Roblox", "Roblox process"), value: runningText(report))
                if let time = state.updatedAt {
                    LabeledContent(language.text("Comprobado a las", "Checked at")) { Text(time, style: .time) }
                }
            }
            ForEach(report.installations, id: \.url) { app in
                Section(app.url.lastPathComponent) {
                    LabeledContent(language.text("Versión", "Version"), value: app.version)
                    LabeledContent(language.text("Compilación", "Build"), value: app.build)
                    LabeledContent(language.text("Arquitectura", "Architecture"), value: app.architectureText(language))
                    LabeledContent(language.text("Firma", "Signature"), value: app.signature.description(language))
                }
            }
            Section(language.text("Último lanzamiento", "Last launch")) {
                if let last = launch.last {
                    LabeledContent(language.text("Resultado", "Result"), value: last.outcome.title(language))
                    LabeledContent(language.text("Duración", "Duration"), value: "\(Int(last.duration * 1000)) ms")
                    if let pid = last.pid {
                        LabeledContent(language.text("PID confirmado al abrir", "PID confirmed at launch"), value: String(pid))
                    }
                } else {
                    Text(language.text("Sin lanzamientos en esta sesión.", "No launches in this session."))
                        .foregroundStyle(.secondary)
                }
                if !launch.failures.isEmpty {
                    ForEach(Array(launch.failures.enumerated()), id: \.offset) { _, failure in
                        Label(failure.message(language), systemImage: "exclamationmark.circle")
                    }
                }
            }
            Section(language.text("Conectividad local", "Local connectivity")) {
                LabeledContent(language.text("Estado", "Status"), value: launch.network.title(language))
                Button(language.text("Comprobar ruta de red", "Check network path")) { launch.checkNetwork() }
                    .disabled(launch.network == .checking)
            }
            Section(language.text("Servicio de Roblox", "Roblox service")) {
                ConnectivitySection(language: language, connection: connection)
            }
            Section(language.text("Motor de inspección", "Inspection engine")) {
                LabeledContent("Rust", value: report.engineVersion)
                Button {
                    let pasteboard = NSPasteboard.general
                    pasteboard.clearContents()
                    copyStatus = pasteboard.setString(launch.anonymized(report: report, language: language), forType: .string)
                } label: {
                    Label(language.text("Copiar informe anonimizado", "Copy anonymized report"), systemImage: "doc.on.doc")
                }
                .accessibilityIdentifier("diagnostics.copy")
                if let copyStatus {
                    Text(copyStatus ? language.text("Informe copiado.", "Report copied.") : language.text("No se pudo copiar el informe.", "Could not copy the report."))
                        .font(.caption)
                }
            }
        } else {
            inspectionStatus
        }
    }

    private var about: some View {
        Section {
            VStack(alignment: .leading, spacing: 4) {
                Text("FerruBlox").font(.title.bold())
                Text("Built with Rust. Crafted for Mac.").foregroundStyle(.secondary)
            }
            .padding(.vertical, 6)
            LabeledContent(language.text("Autor", "Author"), value: "poshoDEV")
            if let report = state.report {
                LabeledContent(language.text("Versión del motor", "Engine version"), value: report.engineVersion)
            }
            LabeledContent(language.text("Plataforma", "Platform"), value: "macOS · Apple Silicon")
            Link(destination: URL(string: "https://github.com/Perrodevs/ferrublox")!) {
                Label(language.text("Repositorio en GitHub", "GitHub repository"), systemImage: "arrow.up.right.square")
            }
        }
    }

    private var inspectionStatus: some View {
        HStack(spacing: 8) {
            ProgressView().controlSize(.small)
            Text(language.text("Inspeccionando el cliente…", "Inspecting the client…"))
        }
    }

    private func runningText(_ report: RobloxReport) -> String {
        report.isRunning ? language.text("En ejecución", "Running") : language.text("Inactivo", "Idle")
    }
}
