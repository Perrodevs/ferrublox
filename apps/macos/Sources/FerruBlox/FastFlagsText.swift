import Foundation

extension AppLanguage {
    func flagCompatibility(_ key: String) -> String {
        if key == "experimental" {
            return text("Mac sin verificar", "Mac unverified")
        }
        return flagLabel(key)
    }

    func flagCompatibilitySymbol(_ key: String) -> String {
        switch key {
        case "compatible": return "checkmark.circle"
        case "experimental": return "questionmark.circle"
        case "restricted": return "lock"
        case "unsupported": return "minus.circle"
        case "obsolete": return "clock.arrow.circlepath"
        default: return "info.circle"
        }
    }

    func flagTone(_ key: String) -> FluentBadge.Tone {
        switch key {
        case "compatible": return .positive
        case "restricted", "experimental": return .warning
        default: return .neutral
        }
    }

    func flagLabel(_ key: String) -> String {
        switch key {
        case "catalog": return text("Catálogo", "Catalog")
        case "json": return "JSON"
        case "changes": return text("Cambios", "Changes")
        case "backups": return text("Respaldos", "Backups")
        case "experimental": return "Experimental"
        case "restricted": return text("Restringida", "Restricted")
        case "unsupported": return text("Incompatible", "Unsupported")
        case "obsolete": return text("Obsoleta", "Obsolete")
        case "compatible": return "Compatible"
        case "performance": return text("Rendimiento", "Performance")
        case "graphics": return text("Gráficos", "Graphics")
        case "rendering": return text("Renderizado", "Rendering")
        case "ui": return text("Interfaz", "Interface")
        case "accessibility": return text("Accesibilidad", "Accessibility")
        case "diagnostics": return text("Diagnóstico", "Diagnostics")
        case "boolean": return text("Booleano", "Boolean")
        case "integer": return text("Entero", "Integer")
        case "string": return text("Texto", "String")
        case "changed": return text("Modificado", "Changed")
        case "removed": return text("Eliminado", "Removed")
        case "added": return text("Añadido", "Added")
        default: return text("Desconocido", "Unknown")
        }
    }

    func flagMessage(_ key: String) -> String {
        switch key {
        case "invalid_json": return text("JSON inválido. Revisa la sintaxis, la profundidad y las claves duplicadas.", "Invalid JSON. Check syntax, nesting and duplicate keys.")
        case "invalid_type": return text("El tipo de un valor no coincide con el catálogo.", "A value does not match its catalog type.")
        case "external_change": return text("El archivo cambió fuera del editor. Recarga la base y revisa las diferencias.", "The file changed outside the editor. Reload the baseline and review the differences.")
        case "base_changed": return text("Base actualizada. Tu edición sigue aquí. Revisa los cambios antes de guardar.", "Baseline updated. Your edits were kept. Review changes before saving.")
        case "too_large": return text("El límite por documento es 1 MiB.", "The document limit is 1 MiB.")
        case "existing_file": return text("Ya existe un archivo con ese nombre. Elige uno nuevo.", "A file with that name already exists. Choose a new name.")
        case "protected_destination": return text("Destino protegido. Elige una carpeta personal para la exportación.", "Protected destination. Choose a personal folder for the export.")
        case "invalid_draft": return text("El borrador guardado contiene errores. Corrige el JSON o restaura un respaldo válido.", "The saved draft has errors. Fix the JSON or restore a valid backup.")
        case "permission_denied": return text("FerruBlox no tiene permiso para acceder al almacén local.", "FerruBlox does not have permission to access the local store.")
        case "missing_draft": return text("Guarda un borrador antes de respaldarlo.", "Save a draft before making a backup.")
        case "backup_missing": return text("El respaldo ya no existe. Recarga la lista.", "The backup no longer exists. Reload the list.")
        case "unsafe_path": return text("La ruta del almacén o del respaldo no es válida.", "The store or backup path is invalid.")
        case "busy": return text("Otra operación usa el almacén. Intenta de nuevo.", "Another operation is using the store. Try again.")
        case "invalid_request", "bridge", "io_error", "file_failed": return text("Revisa el archivo y vuelve a intentar.", "Check the file and try again.")
        case "backup_corrupt": return text("El respaldo no superó la comprobación de integridad.", "The backup failed its integrity check.")
        case "saved": return text("Borrador guardado en FerruBlox.", "Draft saved in FerruBlox.")
        case "edited": return text("Editor actualizado. Guarda el borrador para conservar el cambio.", "Editor updated. Save the draft to keep this change.")
        case "restored": return text("El respaldo se restauró en FerruBlox.", "Backup restored in FerruBlox.")
        case "backed_up": return text("Se creó un respaldo del borrador guardado.", "Created a backup of the saved draft.")
        case "imported": return text("JSON importado al editor.", "JSON imported into the editor.")
        case "exported": return text("JSON exportado.", "JSON exported.")
        default: return text("La operación falló", "Operation failed") + " (" + key + ")."
        }
    }
}
