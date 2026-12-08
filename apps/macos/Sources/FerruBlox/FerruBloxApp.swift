import SwiftUI

@main
struct FerruBloxApp: App {
    @StateObject private var state = AppState()
    @StateObject private var launch = LaunchController()
    @AppStorage("appearance.theme") private var theme: AppTheme = .system
    @AppStorage("appearance.language") private var language: AppLanguage = .system

    var body: some Scene {
        Window("FerruBlox", id: "main") {
            MainWindow(theme: $theme, language: $language)
                .environmentObject(state)
                .environmentObject(launch)
                .environment(\.locale, language.locale)
                .preferredColorScheme(theme.scheme)
                .tint(.orange)
        }
        .defaultSize(width: 820, height: 550)
        .commands {
            CommandMenu(language.text("Navegación", "Navigation")) {
                ForEach(Array(Panel.allCases.enumerated()), id: \.element) { index, panel in
                    Button(panel.title(language)) { state.panel = panel }
                        .keyboardShortcut(KeyEquivalent(Character(String(index + 1))), modifiers: .command)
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
            LaunchWindow(language: language)
                .environmentObject(state)
                .environmentObject(launch)
                .environment(\.locale, language.locale)
                .preferredColorScheme(theme.scheme)
                .tint(.orange)
        }
        .windowResizability(.contentSize)
        .defaultPosition(.center)
    }
}
