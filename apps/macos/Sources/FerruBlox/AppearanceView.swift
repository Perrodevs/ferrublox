import FerruPlatform
import SwiftUI

extension CustomizationEngine.Appearance.Bootstrapper {
    var previewTheme: BootstrapperTheme { BootstrapperTheme(rawValue: rawValue) ?? .fluent }
}

struct AppearanceView: View {
    @Binding var appearance: CustomizationEngine.Appearance
    @Binding var language: AppLanguage
    @State private var preview = false

    private var l: (String, String) -> String { language.text }

    var body: some View {
        FluentPage {
            FluentCard(title: l("Pantalla", "Display")) {
                Picker(l("Tema", "Theme"), selection: $appearance.theme) {
                    ForEach(CustomizationEngine.Appearance.Theme.allCases, id: \.self) { theme in
                        Text(theme.title(language)).tag(theme)
                    }
                }
                .pickerStyle(.segmented)
                .accessibilityIdentifier("appearance.theme")
                FluentChoice(title: l("Color de acento", "Accent color"), selection: $appearance.accent) {
                    ForEach(CustomizationEngine.Appearance.Accent.allCases, id: \.self) { choice in
                        Text(choice.title(language)).tag(choice)
                    }
                }.accessibilityIdentifier("appearance.accent")
                FluentChoice(title: l("Densidad", "Density"), selection: $appearance.density) {
                    Text(l("Estándar", "Standard")).tag(CustomizationEngine.Appearance.Density.standard)
                    Text(l("Compacta", "Compact")).tag(CustomizationEngine.Appearance.Density.compact)
                }.accessibilityIdentifier("appearance.density")
                FluentToggleRow(title: l("Reducir animaciones de FerruBlox", "Reduce FerruBlox animations"),
                                isOn: $appearance.reduce_motion)
                    .accessibilityIdentifier("appearance.motion")
            }
            FluentCard(title: l("Ventana de lanzamiento", "Launch window")) {
                BootstrapperChoice(selection: $appearance.bootstrapper, language: language) { preview = true }
            }
            FluentCard(title: l("Idioma de la aplicación", "App language")) {
                FluentChoice(title: l("Idioma", "Language"), selection: $language) {
                    Text(l("Del sistema", "System default")).tag(AppLanguage.system)
                    Text("Español").tag(AppLanguage.es)
                    Text("English").tag(AppLanguage.en)
                }.accessibilityIdentifier("appearance.language")
            }
            Button(l("Restaurar apariencia predeterminada", "Restore default appearance")) {
                appearance = .init()
            }.accessibilityIdentifier("appearance.defaults")
        }
        .sheet(isPresented: $preview) {
            BootstrapperPreview(language: language, theme: appearance.bootstrapper.previewTheme,
                                reduceMotion: appearance.reduce_motion)
        }
    }

}

struct BootstrapperChoice: View {
    @Binding var selection: CustomizationEngine.Appearance.Bootstrapper
    let language: AppLanguage
    let onPreview: () -> Void

    var body: some View {
        FluentChoice(title: language.text("Tema del bootstrapper", "Bootstrapper theme"), selection: $selection) {
            ForEach(CustomizationEngine.Appearance.Bootstrapper.allCases, id: \.self) { option in
                Text(option.previewTheme.title(language)).tag(option)
            }
        }.accessibilityIdentifier("appearance.bootstrapper")
        Button(action: onPreview) {
            Label(language.text("Previsualizar lanzamiento", "Preview launch"), systemImage: "play.rectangle")
        }.accessibilityIdentifier("appearance.preview")
    }
}

extension CustomizationEngine.Appearance.Accent {
    func title(_ language: AppLanguage) -> String {
        switch self {
        case .orange: return language.text("Naranja Pliegue", "Pliegue Orange")
        case .blue: return language.text("Azul", "Blue")
        case .teal: return language.text("Verde agua", "Teal")
        case .violet: return language.text("Violeta", "Violet")
        }
    }
}

extension CustomizationEngine.Appearance.Theme {
    func title(_ language: AppLanguage) -> String {
        switch self {
        case .system: return language.text("Automático", "Automatic")
        case .light: return language.text("Claro", "Light")
        case .dark: return language.text("Oscuro", "Dark")
        }
    }
}
