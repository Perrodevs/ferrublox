import AppKit
import FerruPlatform
import SwiftUI
import UniformTypeIdentifiers

struct FastFlagsView: View {
    let language: AppLanguage
    let onRevision: (String) -> Void
    @EnvironmentObject private var session: FastFlagsSession
    @Environment(\.fluent) private var ink
    @State private var tab = "catalog"
    @State private var search = ""
    @State private var category = ""
    @State private var status = ""
    @State private var detail: ConfigurationEngine.Entry?
    @State private var confirmation: Confirmation?
    @State private var openPanel = false

    private enum Confirmation: Identifiable {
        case importFile, backup, restore(String)
        var id: String {
            switch self {
            case .importFile: return "import"
            case .backup: return "backup"
            case .restore(let id): return id
            }
        }
    }

    private var entries: [ConfigurationEngine.Entry] { session.catalog?.entries ?? [] }
    private var filtered: [ConfigurationEngine.Entry] {
        entries.filter { entry in
            (category.isEmpty || entry.category == category)
                && (status.isEmpty || entry.compatibility == status)
                && (search.isEmpty || [entry.id, entry.name, entry.name_en].contains { $0.localizedCaseInsensitiveContains(search) })
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Picker(language.text("Sección", "Section"), selection: $tab) {
                    ForEach(["catalog", "json", "changes", "backups"], id: \.self) { key in
                        Text(language.flagLabel(key)).tag(key)
                    }
                }
                .labelsHidden()
                .pickerStyle(.segmented)
                .accessibilityIdentifier("flags.tabs")
                Button { session.reload(onRevision: onRevision) } label: {
                    Image(systemName: "arrow.clockwise")
                }
                .accessibilityLabel(language.text("Recargar base", "Reload baseline"))
                .accessibilityIdentifier("flags.reload")
            }
            Group {
                switch tab {
                case "catalog": catalog
                case "json": editor
                case "changes": changes
                default: backups
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)

            Divider()
            if let message = session.feedback {
                feedback(message)
                    .accessibilityIdentifier("flags.feedback")
            }
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(draftStatus).font(.callout.weight(.medium))
                    FluentBadge(text: language.text("Escritura en Roblox bloqueada", "Writing to Roblox is blocked"),
                                symbol: "lock", tone: .warning)
                }
                Spacer()
                if session.busy { ProgressView().controlSize(.small) }
                Button(language.text("Guardar borrador", "Save draft")) { session.save(onRevision: onRevision) }
                    .fluentButton(.primary)
                    .disabled(!session.canWrite || session.needsReview || (!session.hasPendingEdits && session.draft?.exists == true))
                    .accessibilityIdentifier("flags.save")
            }
        }
        .padding(.horizontal, FluentLayout.inset).padding(.bottom, 14)
        .disabled(session.busy)
        .onAppear { session.open(onRevision: onRevision) }
        .onChange(of: tab) { new in if new == "changes" { session.preview() } }
        .sheet(item: $detail) { entry in
            FlagDetail(entry: entry, language: language)
                .environmentObject(session)
        }
        .sheet(item: $confirmation, onDismiss: finishConfirmation) { action in
            confirmationDialog(action)
        }
    }

    private func finishConfirmation() {
        guard openPanel else { return }
        openPanel = false
        importFile()
    }

    private func confirmationDialog(_ action: Confirmation) -> some View {
        let title: String, message: String, confirm: String
        switch action {
        case .restore:
            title = language.text("¿Restaurar el borrador?", "Restore the draft?")
            message = language.text("El respaldo reemplazará el borrador local. Los cambios pendientes del editor se descartarán.", "The backup will replace the local draft. Pending editor changes will be discarded.")
            confirm = language.text("Restaurar", "Restore")
        case .backup:
            title = language.text("¿Respaldar el borrador guardado?", "Back up the saved draft?")
            message = language.text("El respaldo contendrá la última versión guardada. Tus ediciones pendientes seguirán en el editor.", "The backup will contain the last saved version. Your pending edits will stay in the editor.")
            confirm = language.text("Crear respaldo", "Create backup")
        case .importFile:
            title = language.text("¿Importar otro documento?", "Import another document?")
            message = language.text("Un archivo válido reemplazará los cambios pendientes del editor.", "A valid file will replace the pending editor changes.")
            confirm = language.text("Elegir archivo", "Choose file")
        }
        return FluentDialog(title: title, symbol: "exclamationmark.triangle") {
            Text(message).fixedSize(horizontal: false, vertical: true)
        } actions: {
            Button(language.text("Cancelar", "Cancel"), role: .cancel) { confirmation = nil }
                .keyboardShortcut(.cancelAction)
            Button(confirm) {
                confirmation = nil
                switch action {
                case .restore(let id): session.restore(id: id, onRevision: onRevision)
                case .backup: session.backup()
                case .importFile: openPanel = true
                }
            }.fluentButton(.primary)
        }
    }

    @ViewBuilder private func feedback(_ message: String) -> some View {
        switch message {
        case "saved", "restored", "backed_up", "imported", "exported":
            FluentToast(text: language.flagMessage(message))
        case "edited", "base_changed":
            FluentNotice(text: language.flagMessage(message), symbol: "info.circle")
        default:
            FluentNotice(text: language.flagMessage(message), symbol: "exclamationmark.circle", tone: .error)
        }
    }

    private var draftStatus: String {
        if session.hasPendingEdits { return language.text("Cambios sin guardar", "Unsaved edits") }
        guard let draft = session.draft else { return language.text("Borrador sin verificar", "Draft unverified") }
        if !draft.valid { return language.text("Borrador dañado", "Invalid draft") }
        return draft.exists ? language.text("Borrador guardado", "Saved draft") : language.text("Sin borrador guardado", "No saved draft")
    }

    private var catalog: some View {
        VStack(alignment: .leading, spacing: 8) {
            FluentSearch(prompt: language.text("Buscar por nombre o identificador", "Search by name or identifier"), text: $search)
            HStack {
                Picker(language.text("Categoría", "Category"), selection: $category) {
                    Text(language.text("Todas", "All")).tag("")
                    ForEach(Set(entries.map(\.category)).sorted(), id: \.self) { Text(language.flagLabel($0)).tag($0) }
                }.accessibilityIdentifier("flags.category")
                Picker(language.text("Estado", "Status"), selection: $status) {
                    Text(language.text("Todos", "All")).tag("")
                    ForEach(Set(entries.map(\.compatibility)).sorted(), id: \.self) { Text(language.flagCompatibility($0)).tag($0) }
                }.accessibilityIdentifier("flags.status")
            }.controlSize(.small)
            if filtered.isEmpty && session.catalog != nil {
                FluentEmpty(text: language.text("Sin resultados", "No results"), symbol: "magnifyingglass")
                    .fluentSurface(ink.surface, border: ink.border)
            } else {
                FluentRows {
                    let entries = filtered
                    ForEach(entries) { entry in
                        if entry.id != entries.first?.id { Divider().padding(.horizontal, 10) }
                        Button { detail = entry } label: {
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(language.text(entry.name, entry.name_en)).font(.body.weight(.medium))
                                    Text(entry.id).font(.system(.caption, design: .monospaced)).foregroundStyle(ink.muted)
                                }
                                Spacer(minLength: 8)
                                FluentBadge(text: language.flagCompatibility(entry.compatibility),
                                            symbol: language.flagCompatibilitySymbol(entry.compatibility),
                                            tone: language.flagTone(entry.compatibility))
                                Image(systemName: "chevron.right").font(.caption).foregroundStyle(ink.muted)
                                    .accessibilityHidden(true)
                            }.padding(.vertical, 5)
                        }
                        .fluentButton(.row)
                        .accessibilityIdentifier("flags.entry." + entry.id)
                    }
                }
            }
            if let version = session.catalog?.version {
                Text(language.text("Versión del catálogo", "Catalog version") + " " + version)
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
    }

    private var editor: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Button(language.text("Importar JSON…", "Import JSON…")) {
                    if session.hasPendingEdits { confirmation = .importFile } else { importFile() }
                }.accessibilityIdentifier("flags.import")
                Button(language.text("Exportar JSON…", "Export JSON…")) { exportFile() }
                    .accessibilityIdentifier("flags.export")
            }
            TextEditor(text: $session.document)
                .font(.system(size: 13, design: .monospaced))
                .scrollContentBackground(.hidden)
                .padding(6)
                .fluentSurface(ink.field, border: ink.border)
                .disableAutocorrection(true)
                .accessibilityLabel(language.text("Documento JSON", "JSON document"))
                .accessibilityIdentifier("flags.json")
        }
    }

    private var changes: some View {
        VStack(alignment: .leading, spacing: 8) {
            Button(language.text("Comparar con el borrador guardado", "Compare with saved draft")) { session.preview() }
                .accessibilityIdentifier("flags.compare")
                .disabled(session.draft?.valid != true)
            if session.draft?.valid == false {
                Text(language.text("Corrige o restaura el borrador antes de comparar.", "Repair or restore the draft before comparing."))
                    .foregroundStyle(.secondary)
            }
            if let changes = session.changes {
                if changes.isEmpty {
                    FluentEmpty(text: language.text("Sin diferencias de contenido.", "No differences in content."),
                                symbol: "equal.circle")
                        .fluentSurface(ink.surface, border: ink.border)
                } else {
                    FluentRows {
                        ForEach(changes) { change in
                            if change.id != changes.first?.id { Divider().padding(.horizontal, 10) }
                            VStack(alignment: .leading, spacing: 4) {
                                Text(change.key).font(.system(.body, design: .monospaced)).textSelection(.enabled)
                                HStack {
                                    Text(language.flagLabel(change.kind)).fontWeight(.medium)
                                    if let before = change.before { Text(verbatim: before) }
                                    if change.before != nil && change.after != nil { Image(systemName: "arrow.right") }
                                    if let after = change.after { Text(verbatim: after) }
                                }.font(.caption)
                            }.padding(8)
                        }
                    }
                }
            }
        }
    }

    private var backups: some View {
        VStack(alignment: .leading, spacing: 10) {
            Button(language.text("Respaldar borrador guardado", "Back up saved draft")) {
                if session.hasPendingEdits { confirmation = .backup } else { session.backup() }
            }
            .disabled(!session.canWrite || session.draft?.exists != true || session.draft?.valid != true)
            .accessibilityIdentifier("flags.backup")
            if session.backups.isEmpty {
                FluentEmpty(text: language.text("Sin respaldos disponibles.", "No backups available."), symbol: "externaldrive")
                    .fluentSurface(ink.surface, border: ink.border)
            } else {
                FluentRows {
                    ForEach(session.backups) { backup in
                        if backup.id != session.backups.first?.id { Divider().padding(.horizontal, 10) }
                        HStack {
                            VStack(alignment: .leading) {
                                Text(backup.date.formatted(date: .abbreviated, time: .standard))
                                Text(String(backup.revision.prefix(12)))
                                    .font(.system(.caption, design: .monospaced)).foregroundStyle(ink.muted)
                            }
                            Spacer()
                            Button(language.text("Restaurar…", "Restore…")) { confirmation = .restore(backup.id) }
                                .disabled(!session.canWrite)
                                .accessibilityIdentifier("flags.restore." + backup.id)
                        }.padding(8)
                    }
                }
            }
        }
    }

    private func importFile() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.json]
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        if panel.runModal() == .OK, let url = panel.url { session.readFile(url) }
    }

    private func exportFile() {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.json]
        panel.nameFieldStringValue = "FerruBlox.json"
        panel.message = language.text("Elige un nombre nuevo para la copia.", "Choose a new name for this copy.")
        if panel.runModal() == .OK, let url = panel.url { session.exportFile(url) }
    }
}
