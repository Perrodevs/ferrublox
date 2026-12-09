import FerruPlatform
import SwiftUI

enum AppVersion {
    static var alpha: String {
        (Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0.5.0") + "-alpha"
    }
}

extension CustomizationEngine.Appearance.Theme {
    var scheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }
}

enum AppLanguage: String, CaseIterable {
    case system, es, en

    var locale: Locale {
        let preferred = Locale.preferredLanguages.first ?? "en"
        let spanish = self == .es || (self == .system && preferred.lowercased().hasPrefix("es"))
        return Locale(identifier: spanish ? "es" : "en")
    }

    func text(_ es: String, _ en: String) -> String {
        locale.identifier == "es" ? es : en
    }
}

enum Panel: String, CaseIterable {
    case general, library, performance, fastFlags, customization, appearance, integrations, diagnostics, about

    func title(_ language: AppLanguage) -> String {
        switch self {
        case .general: return "General"
        case .library: return language.text("Biblioteca", "Library")
        case .integrations: return language.text("Integraciones", "Integrations")
        case .performance: return language.text("Rendimiento", "Performance")
        case .fastFlags: return "FastFlags"
        case .customization: return language.text("Personalización", "Customization")
        case .appearance: return language.text("Apariencia", "Appearance")
        case .diagnostics: return language.text("Diagnóstico", "Diagnostics")
        case .about: return language.text("Acerca de", "About")
        }
    }

    var shortcut: KeyEquivalent {
        switch self {
        case .general: return "1"
        case .library: return "8"
        case .integrations: return "9"
        case .performance: return "2"
        case .fastFlags: return "3"
        case .appearance: return "4"
        case .diagnostics: return "5"
        case .about: return "6"
        case .customization: return "7"
        }
    }

    var symbol: String {
        switch self {
        case .general: return "house"
        case .library: return "books.vertical"
        case .integrations: return "puzzlepiece.extension"
        case .performance: return "chart.xyaxis.line"
        case .fastFlags: return "slider.horizontal.3"
        case .customization: return "paintbrush.pointed"
        case .appearance: return "circle.lefthalf.filled"
        case .diagnostics: return "waveform.path.ecg"
        case .about: return "info.circle"
        }
    }
}

@MainActor
final class AppState: ObservableObject {
    @Published var panel: Panel? = .general
    @Published private(set) var report: RobloxReport?
    @Published private(set) var inspecting = false
    @Published private(set) var updatedAt: Date?

    var onInspection: ((RobloxReport) -> Void)?
    private var needsRefresh = false
    // Updated when the user explicitly loads or saves the FerruBlox draft.
    var lastDraftRevision: String? {
        get { UserDefaults.standard.string(forKey: "configuration.reviewedRevision") }
        set { UserDefaults.standard.set(newValue, forKey: "configuration.reviewedRevision") }
    }

    func refresh() async {
        guard !inspecting else { needsRefresh = true; return }
        inspecting = true
        defer { inspecting = false }
        repeat {
            needsRefresh = false
            report = await Task.detached(priority: .userInitiated) {
                RobloxInspector().inspect()
            }.value
        } while needsRefresh
        updatedAt = Date()
        if let report { onInspection?(report) }
    }
}

extension RobloxSignature {
    func description(_ language: AppLanguage) -> String {
        switch self {
        case .official: return language.text("Roblox Corporation · Verificada", "Roblox Corporation · Verified")
        case .validOtherPublisher: return language.text("Válida · Editor sin verificar", "Valid · Publisher unverified")
        case .unsigned: return language.text("Sin firma", "Unsigned")
        case .invalid: return language.text("Firma inválida", "Invalid signature")
        case .unavailable: return language.text("Sin verificar", "Unverified")
        }
    }
}

extension RobloxInstallation {
    func architectureText(_ language: AppLanguage) -> String {
        guard !architectures.isEmpty else { return language.text("Desconocida", "Unknown") }
        return architectures.map { $0 == "other" ? language.text("Otra", "Other") : $0 }.joined(separator: " · ")
    }
}
