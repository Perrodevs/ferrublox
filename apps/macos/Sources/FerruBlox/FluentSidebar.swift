import SwiftUI

struct FluentSidebar: View {
    let language: AppLanguage
    @Binding var selection: Panel?
    @Environment(\.fluent) private var ink
    @FocusState private var focused: Bool

    private var groups: [(String, [Panel])] {
        [
            (language.text("Inicio", "Home"), [.general, .library, .performance]),
            (language.text("Configuración", "Settings"), [.fastFlags, .customization, .appearance]),
            (language.text("Herramientas", "Tools"), [.integrations, .diagnostics]),
            ("FerruBlox", [.about])
        ]
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ViewThatFits(in: .vertical) {
                destinations.fixedSize(horizontal: false, vertical: true)
                ScrollView { destinations }
            }
            .frame(maxHeight: .infinity, alignment: .topLeading)
            .focusable()
            .focused($focused)
            .accessibilityElement(children: .contain)
            .accessibilityLabel(language.text("Barra lateral", "Sidebar"))
            .onMoveCommand(perform: moveSelection)
            VStack(alignment: .leading, spacing: 10) {
                Divider()
                Label("Apple Silicon", systemImage: "cpu")
                    .font(.system(size: 11))
                    .foregroundStyle(ink.muted)
            }
            .padding(.horizontal, 14).padding(.bottom, 13)
        }
        .background(ink.sidebar)
    }

    private var destinations: some View {
        VStack(alignment: .leading, spacing: ink.compact ? 11 : 15) {
            FluentBrand()
                .padding(.leading, 5)
                .padding(.bottom, 4)
            ForEach(groups, id: \.0) { name, panels in
                VStack(alignment: .leading, spacing: 3) {
                    Text(name.uppercased())
                        .font(.system(size: 10, weight: .semibold))
                        .tracking(0.7)
                        .foregroundStyle(ink.muted)
                        .accessibilityAddTraits(.isHeader)
                        .padding(.leading, 10)
                        .padding(.bottom, 3)
                    ForEach(panels, id: \.self) { panel in
                        navigationRow(panel)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 11)
        .padding(.top, 13)
        .padding(.bottom, 10)
    }

    private func navigationRow(_ panel: Panel) -> some View {
        let selected = (selection ?? .general) == panel
        return Button {
            selection = panel
            focused = true
        } label: {
            HStack(spacing: 9) {
                Image(systemName: panel.symbol)
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(selected ? ink.accent : ink.muted)
                    .frame(width: 20)
                    .accessibilityHidden(true)
                Text(panel.title(language))
                    .font(.system(size: 13, weight: selected ? .semibold : .medium))
                Spacer(minLength: 0)
            }
            .frame(minHeight: ink.compact ? 29 : 33)
        }
        .fluentButton(.navigation(selected: selected))
        .overlay(alignment: .leading) {
            if selected {
                Capsule().fill(ink.accent).frame(width: 3, height: 16)
                    .allowsHitTesting(false).accessibilityHidden(true)
            }
        }
        .accessibilityLabel(panel.title(language))
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityIdentifier("nav." + panel.rawValue)
    }

    private func moveSelection(_ direction: MoveCommandDirection) {
        let ordered = Panel.allCases
        guard let index = ordered.firstIndex(of: selection ?? .general) else { return }
        if direction == .down && index + 1 < ordered.count { selection = ordered[index + 1] }
        if direction == .up && index > 0 { selection = ordered[index - 1] }
    }
}
