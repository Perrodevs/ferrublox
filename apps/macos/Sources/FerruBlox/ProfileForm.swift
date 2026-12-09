import FerruPlatform
import SwiftUI

struct ProfileForm: View {
    struct Context: Identifiable {
        let id = UUID()
        let profile: CustomizationEngine.Profile?
    }

    let context: Context
    let assets: [CustomizationEngine.Asset]
    let language: AppLanguage
    let reference: CustomizationEngine.Appearance
    let operationBusy: Bool
    let problem: String?
    let commit: (CustomizationEngine.Edit) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var edit: CustomizationEngine.Edit
    @State private var capturingDraft = false
    @State private var draftProblem = false

    init(context: Context, assets: [CustomizationEngine.Asset], language: AppLanguage,
         reference: CustomizationEngine.Appearance, operationBusy: Bool, problem: String?,
         commit: @escaping (CustomizationEngine.Edit) -> Void) {
        self.context = context
        self.assets = assets
        self.language = language
        self.reference = reference
        self.operationBusy = operationBusy
        self.problem = problem
        self.commit = commit
        let profile = context.profile
        _edit = State(initialValue: .init(name: profile?.name ?? "", appearance: profile?.appearance ?? reference,
                                         fastFlags: profile?.fastflags_json, assetIDs: profile?.asset_ids ?? [],
                                         notes: profile?.notes ?? ""))
    }

    private var l: (String, String) -> String { language.text }

    var body: some View {
        FluentDialog(title: context.profile == nil ? l("Nuevo perfil", "New profile") : l("Editar perfil", "Edit profile"),
                     symbol: "person.crop.rectangle") {
            ScrollView {
                VStack(alignment: .leading, spacing: 11) {
                    TextField(l("Nombre", "Name"), text: $edit.name).textFieldStyle(.roundedBorder)
                        .accessibilityIdentifier("customization.profile.name")
                    TextField(l("Notas", "Notes"), text: $edit.notes, axis: .vertical)
                        .lineLimit(2...4).textFieldStyle(.roundedBorder)
                        .accessibilityIdentifier("customization.profile.notes")
                    FluentCard(title: l("Apariencia", "Appearance")) {
                        Text([edit.appearance.bootstrapper.previewTheme.title(language), edit.appearance.theme.title(language),
                              edit.appearance.accent.title(language)].joined(separator: " · "))
                        Button(l("Capturar apariencia actual", "Capture current appearance")) { edit.appearance = reference }
                            .disabled(edit.appearance == reference)
                    }
                    FluentCard(title: l("FastFlags", "FastFlags")) {
                        FluentBadge(text: edit.fastFlags == nil ? l("Sin borrador", "No draft") : l("Borrador en el perfil", "Draft in profile"),
                                    symbol: edit.fastFlags == nil ? "doc" : "doc.badge.checkmark")
                        HStack {
                            Button(l("Incluir borrador guardado", "Include saved draft"), action: captureDraft)
                                .disabled(capturingDraft)
                            if edit.fastFlags != nil {
                                Button(l("Quitar", "Remove")) { edit.fastFlags = nil }
                            }
                        }
                        if draftProblem {
                            FluentNotice(text: l("Guarda un borrador válido en FastFlags.", "Save a valid draft in FastFlags first."),
                                         symbol: "exclamationmark.circle", tone: .warning)
                        }
                    }
                    if !assets.isEmpty {
                        FluentCard(title: l("Recursos vinculados", "Linked resources")) {
                            Text(l("Puedes vincular hasta seis archivos.", "Link up to six files.")).font(.caption)
                            ForEach(assets) { asset in
                                FluentToggleRow(title: asset.name, isOn: included(asset))
                                    .disabled(edit.assetIDs.count >= 6 && !edit.assetIDs.contains(asset.id))
                            }
                        }
                    }
                }
            }
            .frame(maxHeight: 430)
            if let problem {
                FluentNotice(text: language.customizationError(problem), symbol: "exclamationmark.circle", tone: .error)
            }
        } actions: {
            Button(l("Cancelar", "Cancel"), role: .cancel) { dismiss() }.keyboardShortcut(.cancelAction)
            Button(l("Guardar perfil", "Save profile")) { commit(edit) }
                .fluentButton(.primary)
                .accessibilityIdentifier("customization.profile.save")
                .disabled(capturingDraft || operationBusy || edit.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        }
        .frame(width: 465)
    }

    private func included(_ asset: CustomizationEngine.Asset) -> Binding<Bool> {
        Binding(get: { edit.assetIDs.contains(asset.id) }, set: { selected in
            if selected && edit.assetIDs.count < 6 && !edit.assetIDs.contains(asset.id) { edit.assetIDs.append(asset.id) }
            if !selected { edit.assetIDs.removeAll { $0 == asset.id } }
        })
    }

    private func captureDraft() {
        capturingDraft = true
        draftProblem = false
        Task {
            defer { capturingDraft = false }
            let draft = await Task.detached { try? ConfigurationEngine.local.state() }.value
            guard let draft, draft.exists, draft.valid else { draftProblem = true; return }
            edit.fastFlags = draft.json
        }
    }
}
