import FerruPlatform
import SwiftUI

struct FlagDetail: View {
    let entry: ConfigurationEngine.Entry
    let language: AppLanguage
    @EnvironmentObject private var session: FastFlagsSession
    @Environment(\.dismiss) private var dismiss
    @Environment(\.fluent) private var ink
    @State private var value = ""
    @State private var selectedText: String?
    @State private var savedText: String?
    @State private var validEditor = false

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(language.text(entry.name, entry.name_en)).font(.title2.bold()).accessibilityAddTraits(.isHeader)
                Spacer()
                Button(language.text("Listo", "Done")) { dismiss() }
                    .keyboardShortcut(.cancelAction)
            }
            Text(entry.id).font(.system(.callout, design: .monospaced)).textSelection(.enabled)
            ScrollView {
                VStack(alignment: .leading, spacing: FluentLayout.gap) {
                    FluentCard {
                        Text(language.text(entry.description, entry.description_en))
                        LabeledContent(language.text("Compatibilidad", "Compatibility")) {
                            FluentBadge(text: language.flagCompatibility(entry.compatibility),
                                        symbol: language.flagCompatibilitySymbol(entry.compatibility),
                                        tone: language.flagTone(entry.compatibility))
                        }
                        Text(language.text(entry.evidence, entry.evidence_en)).font(.callout).foregroundStyle(.secondary)
                    }
                    FluentCard(title: language.text("Valor local", "Local value")) {
                        LabeledContent(language.text("En el editor", "Selected in editor"), value: selectedText ?? language.text("Sin seleccionar", "Unselected"))
                        LabeledContent(language.text("En el borrador guardado", "In saved draft"), value: savedText ?? language.text("Ausente", "Absent"))
                        Group {
                            if entry.type == "boolean" {
                                Picker(language.text("Valor", "Value"), selection: $value) {
                                    Text(language.text("Elige un valor", "Choose a value")).tag("")
                                    Text("true").tag("true")
                                    Text("false").tag("false")
                                }.accessibilityIdentifier("flags.value")
                            } else {
                                TextField(language.flagLabel(entry.type), text: $value)
                                    .textFieldStyle(.roundedBorder).accessibilityIdentifier("flags.value")
                            }
                            HStack {
                                Button(language.text("Añadir al editor", "Set in editor")) {
                                    if let typedValue { session.edit(key: entry.id, value: typedValue) }
                                }.disabled(typedValue == nil).accessibilityIdentifier("flags.set")
                                Button(language.text("Quitar del editor", "Remove from editor")) {
                                    session.edit(key: entry.id, value: nil)
                                }.disabled(selectedText == nil).accessibilityIdentifier("flags.remove")
                            }
                        }.disabled(entry.compatibility != "experimental" || !validEditor || session.busy)
                        if !validEditor {
                            Text(language.text("Revisa la sintaxis del editor JSON.", "Check the JSON editor syntax."))
                                .foregroundStyle(.secondary)
                        }
                        if let feedback = session.feedback {
                            Text(language.flagMessage(feedback)).font(.caption).foregroundStyle(.secondary)
                        }
                    }
                    FluentCard(title: language.text("Verificación", "Verification")) {
                        LabeledContent(language.text("Escritura en Roblox", "Written to Roblox"), value: language.text("Bloqueada en macOS", "Blocked on macOS"))
                        LabeledContent(language.text("Reconocimiento por Roblox", "Recognized by Roblox"), value: language.text("Sin probar", "Untested"))
                        LabeledContent(language.text("Efecto observado", "Observed effect"), value: language.text("Sin probar", "Untested"))
                        LabeledContent(language.text("Tipo", "Type"), value: language.flagLabel(entry.type))
                        LabeledContent(language.text("Predeterminado y rango", "Default and range"), value: language.text("Sin documentar", "Undocumented"))
                        LabeledContent(language.text("Requiere reiniciar", "Restart required"), value: restart)
                        LabeledContent(language.text("Fuente revisada", "Source checked"), value: entry.verified)
                        Link(language.text("Consultar fuente", "View source"), destination: entry.source)
                    }
                }
            }
        }
        .padding(16)
        .frame(minWidth: 435, idealWidth: 490, minHeight: 410, idealHeight: 540)
        .background(ink.canvas)
        .task(id: session.document) { await refreshValues() }
    }

    private var restart: String {
        switch entry.restart {
        case true: return language.text("Sí", "Yes")
        case false: return "No"
        default: return language.text("Sin documentar", "Undocumented")
        }
    }

    private var typedValue: ConfigurationEngine.Value? {
        switch entry.type {
        case "boolean":
            if value == "true" { return .boolean(true) }
            if value == "false" { return .boolean(false) }
            return nil
        case "integer": return Int64(value).map(ConfigurationEngine.Value.integer)
        case "string": return .string(value)
        default: return nil
        }
    }

    @MainActor private func refreshValues() async {
        let key = entry.id, document = session.document, saved = session.draft?.json
        let (valid, selected, stored) = await Task.detached {
            // This narrow decode is display-only. The Rust engine edits the original document.
            func read(_ json: String?) -> (Bool, String?) {
                guard let json, let data = json.data(using: .utf8),
                      let values = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return (false, nil) }
                if let number = values[key] as? NSNumber {
                    if CFGetTypeID(number) == CFBooleanGetTypeID() {
                        return (true, number.boolValue ? "true" : "false")
                    }
                    return (true, number.stringValue)
                }
                return (true, values[key] as? String)
            }
            let (valid, selected) = read(document)
            return (valid, selected, read(saved).1)
        }.value
        guard !Task.isCancelled else { return }
        validEditor = valid
        selectedText = selected
        savedText = stored
        value = selected ?? ""
    }
}
