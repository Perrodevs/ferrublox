import FerruPlatform
import SwiftUI

@MainActor
private final class ToolPanels: ObservableObject {
    lazy var performance = PerformanceController()
    lazy var connection = ConnectivityController()
    lazy var flags = FastFlagsSession()
    lazy var customization = CustomizationLibrary()
}

struct MainWindow: View {
    @Binding var appearance: CustomizationEngine.Appearance
    @Binding var language: AppLanguage
    @EnvironmentObject private var state: AppState
    @EnvironmentObject private var launch: LaunchController
    @EnvironmentObject private var integrations: IntegrationCoordinator
    @Environment(\.fluent) private var ink
    @Environment(\.openWindow) private var openWindow
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @StateObject private var tools = ToolPanels()
    @State private var placeID = ""
    @State private var copyNotice: CopyNotice?
    @State private var checkingDraft = false
    @State private var launchWarning: LaunchWarning?
    @State private var revealedPanel: Panel = .general

    private struct LaunchWarning: Identifiable {
        let id = UUID()
        let place: String?
        let message: String
    }

    private struct CopyNotice: Identifiable {
        let id = UUID()
        let copied: Bool
    }

    var body: some View {
        let panel = state.panel ?? .general
        let motionDisabled = reduceMotion || appearance.reduce_motion
        NavigationSplitView {
            FluentSidebar(language: language, selection: $state.panel)
                .navigationSplitViewColumnWidth(min: 176, ideal: 202, max: 230)
        } detail: {
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    Text(panel.title(language))
                        .font(.system(size: 29, weight: .semibold))
                        .accessibilityAddTraits(.isHeader)
                    Spacer(minLength: 8)
                    if panel == .general || panel == .diagnostics { refreshButton }
                }
                .padding(.horizontal, FluentLayout.inset)
                .padding(.top, 19)
                .padding(.bottom, 15)
                .frame(maxWidth: 900)
                .frame(maxWidth: .infinity)

                page(panel)
                    .opacity(motionDisabled || revealedPanel == panel ? 1 : 0)
                    .offset(y: motionDisabled || revealedPanel == panel ? 0 : 3)
                    .task(id: panel) {
                        guard !motionDisabled, revealedPanel != panel else {
                            revealedPanel = panel
                            return
                        }
                        await Task.yield()
                        guard !Task.isCancelled else { return }
                        withAnimation(.easeOut(duration: 0.15)) { revealedPanel = panel }
                    }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(ink.canvas)
        }
        .frame(minWidth: 664, minHeight: 450)
        .sheet(item: $launchWarning) { warning in
            FluentDialog(title: language.text("Configuración de FerruBlox", "FerruBlox configuration"),
                         symbol: "exclamationmark.triangle") {
                Text(warning.message).fixedSize(horizontal: false, vertical: true)
            } actions: {
                Button(language.text("Cancelar", "Cancel"), role: .cancel) { launchWarning = nil }
                    .keyboardShortcut(.cancelAction)
                Button(language.text("Abrir Roblox normalmente", "Open Roblox normally")) {
                    sendLaunch(place: warning.place)
                }.fluentButton(.primary)
            }
        }
        .onReceive(NSWorkspace.shared.notificationCenter.publisher(for: NSWorkspace.didLaunchApplicationNotification), perform: updateOnPlayerEvent)
        .onReceive(NSWorkspace.shared.notificationCenter.publisher(for: NSWorkspace.didTerminateApplicationNotification), perform: updateOnPlayerEvent)
        .onReceive(NSWorkspace.shared.notificationCenter.publisher(for: NSWorkspace.didActivateApplicationNotification), perform: updateOnPlayerEvent)
        .onChange(of: language) { connectIntegrations(language: $0) }
        .task {
            connectIntegrations(language: language)
            if state.report == nil { await state.refresh() }
        }
    }

    private func connectIntegrations(language: AppLanguage) {
        let open = openWindow
        integrations.connect(state: state, language: language) { open(id: "main") }
    }

    @ViewBuilder private func page(_ panel: Panel) -> some View {
        switch panel {
        case .general: FluentPage { general }
        case .library:
            ExperienceLibraryView(language: language, library: integrations.library,
                                  launch: { begin(place: $0) }, showPerformance: {
                integrations.library.requestedPerformance = $0
                state.panel = .performance
            }, toggleHistory: integrations.setHistory)
        case .performance:
            PerformanceView(language: language, connection: tools.connection, library: integrations.library)
                .environmentObject(tools.performance)
                .onAppear { tools.performance.integrations = integrations }
        case .integrations:
            IntegrationsView(language: language, services: integrations)
        case .fastFlags:
            FastFlagsView(language: language) { state.lastDraftRevision = $0 }
                .environmentObject(tools.flags)
                .onAppear { tools.flags.integrations = integrations }
        case .customization:
            CustomizationView(appearance: $appearance, language: language, library: tools.customization,
                              openDraft: loadProfileDraft)
                .onAppear { tools.customization.integrations = integrations }
        case .appearance: AppearanceView(appearance: $appearance, language: $language)
        case .diagnostics: FluentPage { diagnostics }
        case .about: FluentPage { about }
        }
    }

    private var refreshButton: some View {
        Button {
            Task { await state.refresh() }
        } label: {
            Label(language.text("Actualizar", "Refresh"), systemImage: "arrow.clockwise")
        }
        .help(language.text("Volver a inspeccionar Roblox (⌘R)", "Inspect Roblox again (⌘R)"))
        .accessibilityIdentifier("inspection.refresh")
        .disabled(state.inspecting)
    }

    @ViewBuilder private var general: some View {
        if let report = state.report {
            launchCard(report)
            ForEach(report.installations, id: \.url) { app in
                installationStrip(app, distinguish: report.installations.count > 1)
            }
            placeControls
            FluentHeading(title: language.text("Accesos rápidos", "Quick access"))
                .padding(.top, 3)
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .top, spacing: FluentLayout.gap) {
                    quickLink(.performance, detail: language.text("Graba y compara sesiones", "Record and compare sessions"))
                    quickLink(.fastFlags, detail: language.text("Edita el borrador local", "Edit the local draft"))
                }.fixedSize(horizontal: false, vertical: true)
                VStack(spacing: FluentLayout.gap) {
                    quickLink(.performance, detail: language.text("Graba y compara sesiones", "Record and compare sessions"))
                    quickLink(.fastFlags, detail: language.text("Edita el borrador local", "Edit the local draft"))
                }
            }
        } else {
            inspectionStatus
        }
    }

    private func launchCard(_ report: RobloxReport) -> some View {
        let verified = report.installations.contains { $0.signature == .official }
        return FluentCard {
            HStack(alignment: .top, spacing: 12) {
                tile("shippingbox", size: 44)
                VStack(alignment: .leading, spacing: 4) {
                    Text("Roblox Player").font(.system(size: 20, weight: .semibold))
                    if report.installations.isEmpty {
                        Text(language.text("Cliente no encontrado", "Client not found"))
                    } else if verified {
                        Text(language.text("Cliente oficial instalado", "Official client installed"))
                    } else {
                        Text(language.text("No se verificó un cliente oficial", "No official client verified"))
                    }
                }
                Spacer(minLength: 4)
                FluentBadge(text: runningText(report), symbol: report.isRunning ? "circle.fill" : "circle",
                            tone: report.isRunning ? .positive : .neutral)
                    .padding(.top, 4)
            }
            if report.installations.isEmpty {
                Text(language.text("Actualiza la inspección después de instalar el cliente oficial.",
                                   "Refresh the inspection after installing the official client."))
                    .foregroundStyle(ink.muted)
            }
            Button {
                begin(place: nil)
            } label: {
                Label(language.text("Abrir Roblox", "Open Roblox"), systemImage: "play.fill")
                    .padding(.horizontal, 3)
                    .frame(minHeight: 34)
            }
            .fluentButton(.primary)
            .accessibilityIdentifier("launch.player")
            .disabled(launch.busy || checkingDraft)
            .padding(.top, 3)
        }
        .overlay(alignment: .leading) {
            RoundedRectangle(cornerRadius: 2).fill(ink.accent)
                .frame(width: 3).padding(.vertical, 7).allowsHitTesting(false)
                .accessibilityHidden(true)
        }
    }

    private func installationStrip(_ app: RobloxInstallation, distinguish: Bool) -> some View {
        FluentCard(title: distinguish ? app.url.lastPathComponent : nil) {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .top, spacing: 12) {
                    installationMetrics(app, horizontal: true)
                }
                VStack(alignment: .leading, spacing: 8) {
                    installationMetrics(app, horizontal: false)
                }
            }
        }
    }

    @ViewBuilder private func installationMetrics(_ app: RobloxInstallation, horizontal: Bool) -> some View {
        FluentMetric(label: language.text("Versión", "Version")) { Text(app.version).textSelection(.enabled) }
        if horizontal { Divider().frame(height: 31).accessibilityHidden(true) }
        FluentMetric(label: language.text("Arquitectura", "Architecture")) { Text(app.architectureText(language).uppercased()) }
        if horizontal { Divider().frame(height: 31).accessibilityHidden(true) }
        FluentMetric(label: language.text("Integridad", "Integrity")) {
            FluentBadge(text: app.signature == .official ? language.text("Firma verificada", "Signature verified") : app.signature.description(language),
                        symbol: app.signature == .official ? "checkmark.shield" : "exclamationmark.shield",
                        tone: app.signature == .official ? .positive : .warning)
        }
    }

    private var placeControls: some View {
        HStack(spacing: 9) {
            Text(language.text("Abrir por Place ID", "Open by Place ID"))
                .fontWeight(.medium).foregroundStyle(ink.muted)
            Spacer(minLength: 5)
            TextField(language.text("Place ID de la experiencia", "Experience Place ID"), text: $placeID, prompt: Text("Place ID").foregroundColor(ink.muted))
                .textFieldStyle(.roundedBorder)
                .frame(maxWidth: 130)
                .accessibilityIdentifier("launch.placeID")
                .onSubmit { if !placeID.isEmpty && !launch.busy { begin(place: placeID) } }
            Button(language.text("Abrir experiencia", "Open experience")) { begin(place: placeID) }
                .disabled(placeID.isEmpty)
                .accessibilityIdentifier("launch.experience")
        }
        .disabled(launch.busy || checkingDraft)
    }

    private func quickLink(_ panel: Panel, detail: String) -> some View {
        Button { state.panel = panel } label: {
            HStack(spacing: 10) {
                tile(panel.symbol, size: 32)
                VStack(alignment: .leading, spacing: 3) {
                    Text(panel.title(language)).font(.system(size: 13, weight: .semibold))
                    Text(detail).font(.system(size: 11)).foregroundStyle(ink.muted)
                }
                Spacer(minLength: 2)
                Image(systemName: "chevron.right").font(.system(size: 10)).foregroundStyle(ink.muted)
                    .accessibilityHidden(true)
            }
            .frame(minHeight: 52)
        }
        .accessibilityIdentifier("general.quick." + panel.rawValue)
    }

    private func tile(_ symbol: String, size: CGFloat) -> some View {
        Image(systemName: symbol)
            .font(.system(size: size == 44 ? 22 : 16, weight: .medium))
            .foregroundStyle(ink.accent)
            .frame(width: size, height: size)
            .background(ink.selection, in: RoundedRectangle(cornerRadius: FluentLayout.controlRadius))
            .accessibilityHidden(true)
    }

    private func begin(place: String?) {
        guard !launch.busy, !checkingDraft else { return }
        checkingDraft = true
        Task {
            defer { checkingDraft = false }
            do {
                let config = ConfigurationEngine.local
                let pending = tools.flags.pendingJSON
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
        launchWarning = LaunchWarning(place: place, message: message)
    }

    private func sendLaunch(place: String?) {
        launchWarning = nil
        openWindow(id: "launcher")
        launch.start(place: place, state: state, integrations: integrations)
    }

    private func updateOnPlayerEvent(_ event: Notification) {
        guard let app = event.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication,
              app.bundleIdentifier == "com.roblox.RobloxPlayer" else { return }
        Task { await state.refresh() }
    }

    private func loadProfileDraft(_ json: String) -> Bool {
        guard tools.flags.stageProfileDraft(json) else { return false }
        state.panel = .fastFlags
        return true
    }

    @ViewBuilder private var diagnostics: some View {
        if let report = state.report {
            FluentCard(title: language.text("Última inspección", "Latest inspection")) {
                LabeledContent(language.text("Instalaciones detectadas", "Installations found"), value: String(report.installations.count))
                LabeledContent(language.text("Proceso de Roblox", "Roblox process"), value: runningText(report))
                if let time = state.updatedAt {
                    LabeledContent(language.text("Comprobado a las", "Checked at")) { Text(time, style: .time) }
                }
            }
            ForEach(report.installations, id: \.url) { app in
                FluentCard(title: app.url.lastPathComponent) {
                    LabeledContent(language.text("Versión", "Version"), value: app.version)
                    LabeledContent(language.text("Compilación", "Build"), value: app.build)
                    LabeledContent(language.text("Arquitectura", "Architecture"), value: app.architectureText(language))
                    LabeledContent(language.text("Firma", "Signature"), value: app.signature.description(language))
                }
            }
            FluentCard(title: language.text("Último lanzamiento", "Last launch")) {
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
                        FluentNotice(text: failure.message(language), symbol: "exclamationmark.circle", tone: .error)
                    }
                }
            }
            FluentCard(title: language.text("Conectividad local", "Local connectivity")) {
                LabeledContent(language.text("Estado", "Status"), value: launch.network.title(language))
                Button(language.text("Comprobar ruta de red", "Check network path")) { launch.checkNetwork() }
                    .disabled(launch.network == .checking)
            }
            FluentCard(title: language.text("Servicio de Roblox", "Roblox service")) {
                ConnectivitySection(language: language, connection: tools.connection)
            }
            FluentCard(title: language.text("Motor de inspección", "Inspection engine")) {
                LabeledContent("Rust", value: report.engineVersion)
                Button {
                    let pasteboard = NSPasteboard.general
                    pasteboard.clearContents()
                    copyNotice = CopyNotice(copied: pasteboard.setString(launch.anonymized(report: report, language: language), forType: .string))
                } label: {
                    Label(language.text("Copiar informe anonimizado", "Copy anonymized report"), systemImage: "doc.on.doc")
                }
                .accessibilityIdentifier("diagnostics.copy")
                if let copyNotice {
                    if copyNotice.copied {
                        FluentToast(text: language.text("Informe copiado.", "Report copied."))
                            .task(id: copyNotice.id) {
                                do { try await Task.sleep(nanoseconds: 3_500_000_000) } catch { return }
                                self.copyNotice = nil
                            }
                    } else {
                        FluentNotice(text: language.text("No se pudo copiar el informe.", "Could not copy the report."),
                                     symbol: "exclamationmark.circle", tone: .error)
                    }
                }
            }
        } else {
            inspectionStatus
        }
    }

    private var about: some View {
        Group {
            FluentCard {
                FluentBrand(size: 54)
                Text("Built with Rust. Crafted for Mac.").foregroundStyle(ink.muted)
            }
            FluentCard(title: language.text("Información", "Information")) {
                LabeledContent(language.text("Autor", "Author"), value: "poshoDEV")
                LabeledContent(language.text("Versión", "Version"), value: AppVersion.alpha)
                if let report = state.report {
                    LabeledContent(language.text("Versión del motor", "Engine version"), value: report.engineVersion)
                }
                LabeledContent(language.text("Plataforma", "Platform"), value: "macOS · Apple Silicon")
                Link(destination: URL(string: "https://github.com/Perrodevs/ferrublox")!) {
                    Label(language.text("Repositorio en GitHub", "GitHub repository"), systemImage: "arrow.up.right.square")
                }
            }
        }
    }

    private var inspectionStatus: some View {
        FluentCard {
            FluentProgress(text: language.text("Inspeccionando el cliente…", "Inspecting the client…"))
                .foregroundStyle(ink.muted)
        }
    }

    private func runningText(_ report: RobloxReport) -> String {
        report.isRunning ? language.text("En ejecución", "Running") : language.text("Inactivo", "Idle")
    }
}
