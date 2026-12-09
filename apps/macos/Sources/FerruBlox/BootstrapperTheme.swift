import SwiftUI

enum BootstrapperTheme: String, CaseIterable, Identifiable {
    case fluent, classic, midnight, minimal, retro

    var id: Self { self }

    func title(_ language: AppLanguage) -> String {
        switch self {
        case .fluent: return "FerruBlox Fluent"
        case .classic: return "Classic"
        case .midnight: return "Midnight"
        case .minimal: return "Minimal"
        case .retro: return "Retro"
        }
    }

    func detail(_ language: AppLanguage) -> String {
        switch self {
        case .fluent: return language.text("Pliegue, tarjetas Fluent y acento de FerruBlox.", "Pliegue, Fluent cards and the FerruBlox accent.")
        case .classic: return language.text("Diálogo de escritorio con cabecera amplia y barra de actividad.", "Desktop dialog with a roomy header and an activity bar.")
        case .midnight: return language.text("Panel nocturno con las etapas del lanzamiento en orden.", "Dark panel with launch stages in order.")
        case .minimal: return language.text("Una columna ligera centrada en el estado.", "A compact column centered on the launch status.")
        case .retro: return language.text("Marco geométrico y estado en tipografía monoespaciada.", "Geometric frame and monospaced status text.")
        }
    }

    var symbol: String {
        switch self {
        case .fluent: return "rectangle.inset.filled"
        case .classic: return "macwindow"
        case .midnight: return "moon.stars"
        case .minimal: return "minus"
        case .retro: return "terminal"
        }
    }

    var panelWidth: CGFloat {
        switch self {
        case .fluent: return 408
        case .classic: return 424
        case .midnight: return 430
        case .minimal: return 354
        case .retro: return 418
        }
    }
}
