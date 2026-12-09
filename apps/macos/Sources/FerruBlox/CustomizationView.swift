import FerruPlatform
import SwiftUI

struct CustomizationView: View {
    @Binding var appearance: CustomizationEngine.Appearance
    let language: AppLanguage
    @ObservedObject var library: CustomizationLibrary
    let openDraft: (String) -> Bool
    @State private var category: Category = .bootstrapper
    @State private var preview = false

    private enum Category: String, CaseIterable {
        case bootstrapper, cursor, sound, visual, profiles

        var kind: CustomizationEngine.ResourceKind? {
            CustomizationEngine.ResourceKind(rawValue: rawValue)
        }

        func title(_ language: AppLanguage) -> String {
            if let kind { return language.resourceTitle(kind) }
            return self == .bootstrapper ? "Bootstrapper" : language.text("Perfiles", "Profiles")
        }
    }

    private var l: (String, String) -> String { language.text }

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            Picker(l("Categoría", "Category"), selection: $category) {
                ForEach(Category.allCases, id: \.self) { item in Text(item.title(language)).tag(item) }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .padding(.horizontal, FluentLayout.inset)
            .accessibilityIdentifier("customization.tabs")

            if category != .bootstrapper {
                if let problem = library.problem {
                    FluentNotice(text: language.customizationError(problem), symbol: "exclamationmark.circle", tone: .error)
                        .padding(.horizontal, FluentLayout.inset)
                }
                if let message = library.feedback {
                    FluentToast(text: message).padding(.horizontal, FluentLayout.inset)
                }
            }

            if category == .bootstrapper {
                bootstrapper
            } else if let snapshot = library.state {
                if let kind = category.kind {
                    ResourceLibraryView(kind: kind, assets: snapshot.assets.filter { $0.kind == kind },
                                        language: language, library: library)
                        .id(kind)
                } else {
                    ProfileLibraryView(appearance: $appearance, library: library, state: snapshot,
                                       language: language, openDraft: openDraft)
                }
            } else {
                FluentPage {
                    FluentCard {
                        if library.busy {
                            FluentProgress(text: l("Leyendo la biblioteca…", "Loading the library…"))
                        } else {
                            Button(l("Recargar biblioteca", "Reload library")) { library.refresh() }
                        }
                    }
                }
            }
        }
        .task(id: category != .bootstrapper) {
            if category != .bootstrapper { library.refresh() }
        }
        .sheet(isPresented: $preview) {
            BootstrapperPreview(language: language, theme: appearance.bootstrapper.previewTheme,
                                reduceMotion: appearance.reduce_motion)
        }
    }

    private var bootstrapper: some View {
        FluentPage {
            FluentCard(title: l("Ventana de lanzamiento de FerruBlox", "FerruBlox launch window")) {
                FluentBadge(text: l("Personalización de FerruBlox", "FerruBlox customization"), symbol: "checkmark.circle", tone: .positive)
                BootstrapperChoice(selection: $appearance.bootstrapper, language: language) { preview = true }
            }
            FluentCard(title: l("Estilos originales", "Original styles")) {
                ForEach(BootstrapperTheme.allCases) { theme in
                    LabeledContent {
                        if appearance.bootstrapper.rawValue == theme.rawValue {
                            FluentBadge(text: l("Seleccionado", "Selected"), symbol: "checkmark")
                        }
                    } label: {
                        Label {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(theme.title(language)).fontWeight(.semibold)
                                Text(theme.detail(language)).font(.caption)
                            }
                        } icon: { Image(systemName: theme.symbol) }
                    }
                }
            }
        }
    }
}
