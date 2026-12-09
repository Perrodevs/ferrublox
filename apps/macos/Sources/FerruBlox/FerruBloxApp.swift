import AppKit
import FerruPlatform
import SwiftUI

@main
struct FerruBloxApp: App {
    @StateObject private var state = AppState()
    @StateObject private var launch = LaunchController()
    @State private var integrations = IntegrationCoordinator()
    @NSApplicationDelegateAdaptor(FerruApplicationLifecycle.self) private var lifecycle
    @AppStorage("appearance.theme") private var legacyTheme = "system"
    @AppStorage("appearance.customization") private var appearanceData = Data()
    @AppStorage("appearance.language") private var language: AppLanguage = .system

    private var appearance: CustomizationEngine.Appearance {
        (try? JSONDecoder().decode(CustomizationEngine.Appearance.self, from: appearanceData))
            ?? .init(theme: .init(rawValue: legacyTheme) ?? .system)
    }

    private var visualSettings: Binding<CustomizationEngine.Appearance> {
        Binding(get: { appearance }, set: {
            if let encoded = try? JSONEncoder().encode($0) { appearanceData = encoded }
        })
    }

    var body: some Scene {
        let settings = appearance
        Window("FerruBlox", id: "main") {
            FluentRoot(appearance: settings) {
                MainWindow(appearance: visualSettings, language: $language, integrations: integrations)
            }
                .environmentObject(state)
                .environmentObject(launch)
                .onAppear { lifecycle.integrations = integrations }
                .environment(\.locale, language.locale)
                .preferredColorScheme(settings.theme.scheme)
        }
        .defaultSize(width: 930, height: 560)
        .commands {
            CommandMenu(language.text("Navegación", "Navigation")) {
                ForEach(Panel.allCases, id: \.self) { panel in
                    Button(panel.title(language)) { state.panel = panel }
                        .keyboardShortcut(panel.shortcut, modifiers: .command)
                }
                Divider()
                Button(language.text("Actualizar diagnóstico", "Refresh diagnostics")) {
                    Task { await state.refresh() }
                }
                .keyboardShortcut("r")
                .disabled(state.inspecting)
            }
        }

        Window(Text(verbatim: language.text("Lanzamiento de Roblox", "Roblox launch")), id: "launcher") {
            FluentRoot(appearance: settings) {
                LaunchWindow(language: language, theme: settings.bootstrapper.previewTheme,
                             reduceMotion: settings.reduce_motion)
            }
            .environmentObject(state)
            .environmentObject(launch)
            .environment(\.locale, language.locale)
            .preferredColorScheme(settings.theme.scheme)
        }
        .windowResizability(.contentSize)
        .defaultPosition(.center)
    }
}
