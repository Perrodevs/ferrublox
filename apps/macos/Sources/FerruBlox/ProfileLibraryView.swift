import FerruPlatform
import SwiftUI

struct ProfileLibraryView: View {
    @Binding var appearance: CustomizationEngine.Appearance
    @ObservedObject var library: CustomizationLibrary
    let state: CustomizationEngine.State
    let language: AppLanguage
    let openDraft: (String) -> Bool
    @Environment(\.fluent) private var ink
    @State private var viewed: CustomizationEngine.Profile?
    @State private var form: ProfileForm.Context?
    @State private var nameAction: NameAction?
    @State private var confirmation: Confirmation?
    @State private var draftBusy = false
    @State private var showingDraft = false

    private enum Confirmation: Identifiable {
        case remove(CustomizationEngine.Summary)
        case reset(CustomizationEngine.Summary)
        case draft(CustomizationEngine.Profile)
        case removeBackup(CustomizationEngine.Backup)

        var id: String {
            switch self {
            case .remove(let item): return "remove:" + item.id
            case .reset(let item): return "reset:" + item.id
            case .draft(let item): return "draft:" + item.id
            case .removeBackup(let item): return "backup:" + item.id
            }
        }
    }

    private struct NameAction: Identifiable {
        let profile: CustomizationEngine.Summary
        let duplicate: Bool
        var id: String { profile.id }
    }

    private var l: (String, String) -> String { language.text }

    var body: some View {
        FluentPage {
            if let viewed {
                details(viewed)
            } else {
                header
                profileList
                archive
            }
        }
        .disabled(library.busy)
        .sheet(item: $form) { context in
            ProfileForm(context: context, assets: state.assets, language: language, reference: appearance,
                        operationBusy: library.busy, problem: library.problem) { edit in
                library.change({ try $0.save(edit, id: context.profile?.id) },
                               feedback: l("Perfil guardado.", "Profile saved.")) { _ in form = nil }
            }
        }
        .sheet(item: $nameAction) { action in
            ProfileNameDialog(initial: action.duplicate ? "" : action.profile.name,
                              duplicate: action.duplicate, language: language, library: library) { name in
                library.change({ engine in
                    if action.duplicate { return try engine.duplicate(action.profile.id, name: name) }
                    return try engine.rename(action.profile.id, name: name)
                }) { _ in nameAction = nil }
            }
        }
        .sheet(item: $confirmation) { value in
            confirm(value)
        }
        .sheet(isPresented: $showingDraft) {
            draftPreview
        }
    }

    private var header: some View {
        FluentCard(title: l("Configuración local", "Local configuration")) {
            Text(l("Un perfil reúne apariencia, recursos y un borrador. Al activarlo se aplica sólo la apariencia de FerruBlox.",
                   "A profile groups appearance, resources, and a draft. Activating a profile applies FerruBlox appearance only."))
                .foregroundStyle(ink.muted)
            HStack {
                Button(l("Nuevo perfil…", "New profile…")) {
                    form = .init(profile: nil)
                }.fluentButton(.primary).accessibilityIdentifier("customization.profile.create")
                Button(l("Importar perfil…", "Import profile…"), action: importProfile)
                    .accessibilityIdentifier("customization.profile.import")
            }
        }
    }

    private var profileList: some View {
        FluentCard(title: l("Perfiles", "Profiles")) {
            ForEach(state.profiles) { profile in
                if profile.id != state.profiles.first?.id { Divider() }
                HStack(spacing: 8) {
                    Button {
                        library.run({ try $0.profile(profile.id) }) { viewed = $0 }
                    } label: {
                        HStack {
                            Text(profile.name).font(.system(size: 13, weight: .semibold))
                            if profile.id == state.active_id {
                                FluentBadge(text: l("Activo", "Active"), symbol: "checkmark.circle", tone: .positive)
                            }
                            Spacer()
                        }.frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .fluentButton(.row)
                    .accessibilityIdentifier("customization.profile." + profile.id)

                    Menu {
                        Button(l("Activar", "Activate")) { activate(profile.id) }
                        Button(l("Duplicar…", "Duplicate…")) { nameAction = NameAction(profile: profile, duplicate: true) }
                        Button(l("Exportar…", "Export…")) { exportProfile(profile.id) }
                        if !profile.preset {
                            Divider()
                            Button(l("Editar…", "Edit…")) {
                                library.run({ try $0.profile(profile.id) }) { form = .init(profile: $0) }
                            }
                            Button(l("Renombrar…", "Rename…")) { nameAction = NameAction(profile: profile, duplicate: false) }
                            Button(l("Restaurar valores predeterminados…", "Restore defaults…")) { confirmation = .reset(profile) }
                            Button(l("Eliminar…", "Delete…"), role: .destructive) { confirmation = .remove(profile) }
                        }
                    } label: {
                        Image(systemName: "ellipsis.circle")
                    }
                    .menuStyle(.borderlessButton)
                    .fixedSize()
                    .accessibilityLabel(l("Acciones de perfil", "Profile actions") + " " + profile.name)
                    .accessibilityIdentifier("customization.profile.menu." + profile.id)
                }
            }
        }
    }

    private var archive: some View {
        FluentCard(title: l("Respaldos de perfil", "Profile backups")) {
            if state.backups.isEmpty {
                Text(l("Crea un respaldo desde el detalle de un perfil.", "Create a backup from a profile’s details."))
                    .foregroundStyle(ink.muted)
            }
            ForEach(state.backups) { backup in
                HStack(spacing: 8) {
                    Label(backup.name, systemImage: "archivebox")
                    Spacer(minLength: 4)
                    Button(l("Restaurar copia", "Restore copy")) {
                        library.change({ try $0.restore(backup.id) },
                                       feedback: l("Respaldo restaurado como perfil nuevo.", "Backup restored as a new profile."))
                    }
                    .accessibilityIdentifier("customization.backup.restore." + backup.id)
                    Button { confirmation = .removeBackup(backup) } label: { Image(systemName: "trash") }
                        .accessibilityLabel(l("Eliminar respaldo", "Delete backup") + " " + backup.name)
                }
            }
        }
    }

    private func details(_ profile: CustomizationEngine.Profile) -> some View {
        Group {
            Button { viewed = nil } label: {
                Label(l("Todos los perfiles", "All profiles"), systemImage: "chevron.left")
            }
            FluentCard(title: profile.name) {
                LabeledContent(l("Bootstrapper", "Bootstrapper"), value: profile.appearance.bootstrapper.previewTheme.title(language))
                LabeledContent(l("Tema de FerruBlox", "FerruBlox theme"), value: profile.appearance.theme.title(language))
                LabeledContent(l("Color de acento", "Accent color"), value: profile.appearance.accent.title(language))
                LabeledContent(l("Recursos vinculados", "Linked resources"), value: String(profile.asset_ids.count))
                ForEach(state.assets.filter { profile.asset_ids.contains($0.id) }) { asset in
                    Text(asset.name).foregroundStyle(ink.muted)
                }
                if !profile.notes.isEmpty {
                    Text(profile.notes).textSelection(.enabled)
                }
                if profile.fastflags_json != nil {
                    HStack {
                        Button(l("Ver borrador…", "View draft…")) { showingDraft = true }
                        Button(l("Preparar en FastFlags…", "Stage in FastFlags…")) {
                            confirmation = .draft(profile)
                        }.accessibilityIdentifier("customization.profile.openDraft")
                    }
                }
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 8) { detailActions(profile) }
                    VStack(alignment: .leading, spacing: 8) { detailActions(profile) }
                }
                if draftBusy {
                    FluentNotice(text: language.customizationError("editor_busy"), symbol: "exclamationmark.circle", tone: .warning)
                }
            }
        }
    }

    private var draftPreview: some View {
        FluentDialog(title: l("Borrador del perfil", "Profile draft"), symbol: "doc.text") {
            ScrollView {
                Text(verbatim: viewed?.fastflags_json ?? "{}")
                    .font(.system(.callout, design: .monospaced)).textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }.frame(height: 185)
        } actions: {
            Button(l("Listo", "Done")) { showingDraft = false }.keyboardShortcut(.cancelAction)
        }.frame(width: 455)
    }

    @ViewBuilder private func detailActions(_ profile: CustomizationEngine.Profile) -> some View {
        Button(l("Activar perfil", "Activate profile")) { activate(profile.id) }
            .fluentButton(.primary).accessibilityIdentifier("customization.profile.activate")
        Button(l("Crear respaldo", "Create backup")) {
            library.change({ try $0.backup(profile.id) },
                           feedback: l("Respaldo guardado.", "Backup saved."))
        }.accessibilityIdentifier("customization.profile.backup")
        Button(l("Exportar…", "Export…")) { exportProfile(profile.id) }
    }

    private func activate(_ id: String) {
        library.change({ try $0.activate(id) },
                       feedback: l("Apariencia del perfil activada.", "Profile appearance activated.")) {
            appearance = $0.appearance
        }
    }

    private func importProfile() {
        CustomizationPicker.open(types: [.json]) { url in
            library.change({ try $0.importProfile(from: url) },
                           feedback: l("Perfil importado. Puedes revisarlo antes de activarlo.",
                                       "Profile imported. You can review it before activating it."))
        }
    }

    private func exportProfile(_ id: String) {
        CustomizationPicker.export(
            detail: l("El archivo incluye las notas, el borrador FastFlags y los recursos vinculados.",
                      "The file includes notes, the FastFlags draft, and linked resources.")
        ) { url in
            library.run({ try $0.exportProfile(id, to: url) }) { _ in
                library.integrations?.notify(.exportCompleted)
            }
        }
    }

    @ViewBuilder private func confirm(_ value: Confirmation) -> some View {
        switch value {
        case .remove(let profile):
            confirmationSheet(l("¿Eliminar el perfil?", "Delete this profile?"), profile.name,
                              button: l("Eliminar", "Delete"), danger: true) {
                let wasActive = state.active_id == profile.id
                library.change({ try $0.delete(profile.id) }) { _ in
                    if wasActive { appearance = .init() }
                }
            }
        case .reset(let profile):
            confirmationSheet(l("¿Restaurar valores del perfil?", "Restore profile defaults?"),
                              l("Se conserva el nombre del perfil. Se restablecen su apariencia, notas, recursos y borrador.",
                                "The profile name stays. Its appearance, notes, resources, and draft are reset."),
                              button: l("Restaurar", "Restore")) {
                let wasActive = state.active_id == profile.id
                library.change({ try $0.reset(profile.id) }) {
                    if wasActive { appearance = $0.appearance }
                }
            }
        case .removeBackup(let backup):
            confirmationSheet(l("¿Eliminar el respaldo?", "Delete this backup?"), backup.name,
                              button: l("Eliminar", "Delete"), danger: true) {
                library.change({ try $0.deleteBackup(backup.id) })
            }
        case .draft(let profile):
            confirmationSheet(l("¿Cargar el borrador en FastFlags?", "Load the draft into FastFlags?"),
                              l("Reemplaza los cambios pendientes del editor. Para conservarlo, guárdalo después de revisarlo.",
                                "This replaces pending edits. To keep the draft, save it after reviewing it."),
                              button: l("Cargar borrador", "Load draft")) {
                if let json = profile.fastflags_json { draftBusy = !openDraft(json) }
            }
        }
    }

    private func confirmationSheet(_ title: String, _ message: String, button: String, danger: Bool = false,
                                   action: @escaping () -> Void) -> some View {
        FluentDialog(title: title, symbol: danger ? "trash" : "exclamationmark.triangle") {
            Text(message).fixedSize(horizontal: false, vertical: true)
        } actions: {
            Button(l("Cancelar", "Cancel"), role: .cancel) { confirmation = nil }.keyboardShortcut(.cancelAction)
            Button(button, role: danger ? .destructive : nil) {
                confirmation = nil
                action()
            }.fluentButton(danger ? .danger : .primary)
        }
    }
}

private struct ProfileNameDialog: View {
    let duplicate: Bool
    let language: AppLanguage
    @ObservedObject var library: CustomizationLibrary
    let commit: (String) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var name: String

    init(initial: String, duplicate: Bool, language: AppLanguage, library: CustomizationLibrary, commit: @escaping (String) -> Void) {
        _name = State(initialValue: initial)
        self.duplicate = duplicate
        self.language = language
        self.library = library
        self.commit = commit
    }

    var body: some View {
        FluentDialog(title: duplicate ? language.text("Duplicar perfil", "Duplicate profile") :
                        language.text("Renombrar perfil", "Rename profile"), symbol: "pencil") {
            TextField(language.text("Nombre", "Name"), text: $name).textFieldStyle(.roundedBorder)
            if let problem = library.problem {
                FluentNotice(text: language.customizationError(problem), symbol: "exclamationmark.circle", tone: .error)
            }
        } actions: {
            Button(language.text("Cancelar", "Cancel"), role: .cancel) { dismiss() }.keyboardShortcut(.cancelAction)
            Button(language.text("Guardar", "Save")) { commit(name) }
                .fluentButton(.primary)
                .disabled(library.busy || name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        }
    }
}
