import AppKit
import FerruPlatform
import SwiftUI
import UniformTypeIdentifiers

@MainActor
final class CustomizationLibrary: ObservableObject {
    @Published private(set) var state: CustomizationEngine.State?
    @Published private(set) var busy = false
    @Published private(set) var problem: String?
    @Published private(set) var feedback: String?
    let engine: CustomizationEngine
    weak var integrations: IntegrationCoordinator?

    init(engine: CustomizationEngine = .local) { self.engine = engine }

    func refresh() {
        run { try $0.state() } success: { self.state = $0 }
    }

    func run<T: Sendable>(_ operation: @escaping @Sendable (CustomizationEngine) throws -> T,
                          success: @escaping @MainActor (T) -> Void) {
        guard !busy else { return }
        busy = true
        problem = nil
        feedback = nil
        let engine = engine
        Task {
            defer { busy = false }
            do {
                let value = try await Task.detached(priority: .userInitiated) { try operation(engine) }.value
                success(value)
            } catch let failure as CustomizationEngine.Failure {
                problem = failure.code
            } catch let failure as ConfigurationFiles.Failure {
                switch failure {
                case .tooLarge: problem = "too_large"
                case .existingFile: problem = "existing_file"
                case .protectedDestination: problem = "protected_destination"
                default: problem = "file_failed"
                }
            } catch {
                problem = "file_failed"
            }
        }
    }

    func change<T: Sendable>(_ operation: @escaping @Sendable (CustomizationEngine) throws -> T,
                             feedback: String? = nil,
                             success: @escaping @MainActor (T) -> Void = { _ in }) {
        run { engine in
            let value = try operation(engine)
            return (value, Result { try engine.state() })
        } success: { result in
            self.state = try? result.1.get()
            if self.state == nil { self.problem = "reload_failed" }
            self.feedback = feedback
            success(result.0)
        }
    }
}

@MainActor
enum CustomizationPicker {
    static func open(types: [UTType], selected: @escaping @MainActor (URL) -> Void) {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = types
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        if panel.runModal() == .OK, let url = panel.url { selected(url) }
    }

    static func export(detail: String, selected: @escaping @MainActor (URL) -> Void) {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.json]
        panel.nameFieldStringValue = "FerruBlox-Profile.json"
        panel.message = detail
        if panel.runModal() == .OK, let url = panel.url { selected(url) }
    }
}

extension AppLanguage {
    func customizationError(_ code: String) -> String {
        switch code {
        case "too_large":
            return text("El archivo supera el límite de tamaño.", "The file exceeds the size limit.")
        case "invalid_asset", "unsupported_format", "asset_corrupt":
            return text("El recurso no cumple el formato, las dimensiones o la duración admitidos.",
                        "The resource has an unsupported format, size, or duration.")
        case "invalid_profile", "invalid_json", "unsupported_schema":
            return text("El documento no es un perfil compatible de FerruBlox.", "This is not a supported FerruBlox profile document.")
        case "invalid_fastflags":
            return text("El borrador FastFlags no es válido. Revísalo en el editor.", "The FastFlags draft is invalid. Check it in the editor.")
        case "invalid_name", "duplicate_name":
            return text("Elige un nombre válido y distinto de los existentes.", "Choose a valid name that is not already in use.")
        case "invalid_notes":
            return text("Las notas exceden el límite permitido.", "The notes exceed the allowed length.")
        case "asset_in_use":
            return text("Un perfil o respaldo usa este recurso. Retíralo de esas referencias primero.", "A profile or backup uses this resource. Remove those references first.")
        case "invalid_reference", "missing_asset", "missing_profile", "missing_backup":
            return text("Falta un recurso, perfil o respaldo. Recarga la biblioteca.", "A resource, profile, or backup is missing. Reload the library.")
        case "preset_readonly":
            return text("Duplica el perfil inicial para editarlo.", "Duplicate the preset to edit it.")
        case "existing_file":
            return text("Ya existe un archivo con ese nombre. Elige uno nuevo.", "A file with this name exists. Choose a new name.")
        case "protected_destination", "unsafe_path":
            return text("El destino está protegido. Usa una carpeta personal.", "The destination is protected. Use a personal folder.")
        case "store_full":
            return text("La biblioteca alcanzó su límite de capacidad.", "The library reached its capacity limit.")
        case "store_corrupt":
            return text("La biblioteca no superó la comprobación de integridad.", "The library failed its integrity check.")
        case "busy":
            return text("La biblioteca está en uso. Intenta de nuevo.", "The library is busy. Try again.")
        case "reload_failed":
            return text("El cambio se guardó. Recarga la biblioteca para ver el resultado.", "The change was saved. Reload the library to see the result.")
        case "editor_busy":
            return text("FastFlags está ocupado. Intenta de nuevo.", "FastFlags is busy. Try again.")
        default:
            return text("No se completó la operación. Revisa el archivo o los permisos.", "The operation could not finish. Check the file or permissions.")
        }
    }

    func resourceTitle(_ kind: CustomizationEngine.ResourceKind) -> String {
        switch kind {
        case .cursor: return text("Cursores", "Cursors")
        case .sound: return text("Sonidos", "Sounds")
        case .visual: return text("Recursos visuales", "Visual resources")
        }
    }
}
