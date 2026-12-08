import FerruPlatform
import SwiftUI

struct MainWindow: View {
    @Binding var theme: AppTheme
    @Binding var language: AppLanguage
    @EnvironmentObject private var state: AppState
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        NavigationSplitView {
            List(Panel.allCases, id: \.self, selection: $state.panel) { panel in
                Label(panel.title(language), systemImage: panel.symbol)
                    .tag(panel)
                    .accessibilityIdentifier("nav." + panel.rawValue)
            }
            .listStyle(.sidebar)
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
                Form {
                    switch panel {
                    case .general: general
                    case .appearance: appearance
                    case .diagnostics: diagnostics
                    case .about: about
                    }
                }
                .formStyle(.grouped)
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
                openWindow(id: "preview")
            } label: {
                Label(language.text("Vista previa de lanzamiento", "Launch preview"), systemImage: "macwindow")
            }
            .accessibilityIdentifier("launch.preview")
        }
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
            Section(language.text("Motor de inspección", "Inspection engine")) {
                LabeledContent("Rust", value: report.engineVersion)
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
