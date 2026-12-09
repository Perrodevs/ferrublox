import AppKit
import FerruPlatform
import SwiftUI

struct FluentPalette {
    let dark: Bool
    let increasedContrast: Bool
    var appearance = CustomizationEngine.Appearance()
    var compact: Bool { appearance.density == .compact }

    var canvas: Color { color(0x121419, 0xf5f2ee) }
    var sidebar: Color { color(0x191b20, 0xeae5df) }
    var surface: Color { color(0x202229, 0xfffcf8) }
    var field: Color { color(0x17191e, 0xf4f0eb) }
    var text: Color { color(0xf5f1ee, 0x25201d) }
    var muted: Color { color(0xbab8c0, 0x615851) }
    var border: Color {
        increasedContrast ? color(0x777983, 0x8f8176) : color(0x41434d, 0xcec5bb)
    }
    var accent: Color {
        switch appearance.accent {
        case .orange: return color(0xffa470, 0x943711)
        case .blue: return color(0xa5c9ff, 0x255997)
        case .teal: return color(0x87dfcd, 0x196552)
        case .violet: return color(0xd9bbff, 0x663c92)
        }
    }
    var selection: Color {
        switch appearance.accent {
        case .orange: return color(0x3f2e29, 0xf5daca)
        case .blue: return color(0x26374c, 0xd9e8fa)
        case .teal: return color(0x233d39, 0xd5eee6)
        case .violet: return color(0x392e49, 0xeadcf8)
        }
    }
    var primary: Color {
        appearance.accent == .orange ? color(0xff9961, 0x9e3c17) : accent
    }
    var onPrimary: Color {
        appearance.accent == .orange ? color(0x281303, 0xffffff) : color(0x13151a, 0xffffff)
    }
    var positive: Color { color(0xa3d8b2, 0x296141) }
    var warning: Color { color(0xffbd78, 0x8a3e13) }
    var error: Color { color(0xffaaa1, 0x97332b) }
    var comparison: Color {
        appearance.accent == .blue ? color(0xffa470, 0x943711) : color(0x99c6ff, 0x255b9c)
    }

    private func color(_ darkValue: UInt32, _ lightValue: UInt32) -> Color {
        let value = dark ? darkValue : lightValue
        return Color(red: Double(value >> 16 & 255) / 255,
                     green: Double(value >> 8 & 255) / 255,
                     blue: Double(value & 255) / 255)
    }
}

private struct FluentPaletteKey: EnvironmentKey {
    static let defaultValue = FluentPalette(dark: false, increasedContrast: false)
}

extension EnvironmentValues {
    var fluent: FluentPalette {
        get { self[FluentPaletteKey.self] }
        set { self[FluentPaletteKey.self] = newValue }
    }
}

enum FluentLayout {
    static let inset: CGFloat = 26
    static let gap: CGFloat = 12
    static let radius: CGFloat = 8
    static let controlRadius: CGFloat = 6
}

struct FluentRoot<Content: View>: View {
    @Environment(\.colorScheme) private var scheme
    @Environment(\.colorSchemeContrast) private var contrast
    var appearance = CustomizationEngine.Appearance()
    @ViewBuilder let content: Content

    var body: some View {
        let palette = FluentPalette(dark: scheme == .dark, increasedContrast: contrast == .increased, appearance: appearance)
        content
            .font(.system(size: 13))
            .foregroundStyle(palette.text)
            .tint(palette.accent)
            .buttonStyle(FluentButtonStyle())
            .environment(\.fluent, palette)
    }
}

struct FluentButtonStyle: ButtonStyle {
    enum Kind { case standard, primary, navigation(selected: Bool), row, danger }

    var kind: Kind = .standard

    func makeBody(configuration: Configuration) -> some View {
        FluentButtonSurface(kind: kind, configuration: configuration)
    }
}

private struct FluentButtonSurface: View {
    let kind: FluentButtonStyle.Kind
    let configuration: ButtonStyleConfiguration
    @Environment(\.fluent) private var ink
    @Environment(\.isEnabled) private var enabled
    @Environment(\.isFocused) private var focused
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var hovered = false

    private var selected: Bool {
        if case .navigation(let selected) = kind { return selected }
        return false
    }

    private var fill: Color {
        switch kind {
        case .primary: return ink.primary
        case .danger: return ink.error.opacity(0.11)
        case .standard: return ink.surface
        case .navigation: return selected ? ink.selection : .clear
        case .row: return .clear
        }
    }

    private var foreground: Color {
        switch kind {
        case .primary: return ink.onPrimary
        case .danger: return ink.error
        default: return ink.text
        }
    }

    private var showsFocus: Bool {
        guard focused, enabled else { return false }
        if case .navigation = kind { return selected }
        return true
    }

    private var outlined: Bool {
        switch kind {
        case .standard, .danger: return true
        default: return false
        }
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: FluentLayout.controlRadius)
        configuration.label
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(foreground)
            .padding(.horizontal, 10)
            .frame(minHeight: ink.compact ? 26 : 30)
            .background {
                shape.fill(fill)
                    .overlay {
                        if enabled && (hovered || configuration.isPressed) {
                            shape.fill(ink.text.opacity(configuration.isPressed ? 0.19 : 0.08))
                        }
                    }
            }
            .overlay {
                if showsFocus {
                    shape.strokeBorder(ink.accent, lineWidth: 2)
                } else if outlined {
                    shape.strokeBorder(ink.border, lineWidth: 1)
                }
            }
            .contentShape(shape)
            .opacity(enabled ? 1 : 0.49)
            .onHover { hovered = $0 }
            .animation(reduceMotion || ink.appearance.reduce_motion ? nil : .easeOut(duration: 0.10), value: hovered)
    }
}

extension View {
    func fluentButton(_ kind: FluentButtonStyle.Kind = .standard) -> some View {
        buttonStyle(FluentButtonStyle(kind: kind))
    }

    func fluentSurface(_ fill: Color, border: Color, radius: CGFloat = FluentLayout.radius) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius)
        return background(fill, in: shape)
            .clipShape(shape)
            .overlay { shape.strokeBorder(border, lineWidth: 1).allowsHitTesting(false) }
    }
}

struct FluentPage<Content: View>: View {
    @ViewBuilder let content: Content
    @Environment(\.fluent) private var ink

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: ink.compact ? 8 : FluentLayout.gap) {
                content
            }
            .padding(.horizontal, FluentLayout.inset)
            .padding(.bottom, 18)
            .frame(maxWidth: 900)
            .frame(maxWidth: .infinity)
        }
    }
}

struct FluentRows<Content: View>: View {
    @ViewBuilder let content: Content
    @Environment(\.fluent) private var ink

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 0) { content }
                .padding(5)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .fluentSurface(ink.surface, border: ink.border)
    }
}

struct FluentHeading: View {
    let title: String

    var body: some View {
        Text(title)
            .font(.system(size: 13, weight: .semibold))
            .accessibilityAddTraits(.isHeader)
    }
}

struct FluentCard<Content: View>: View {
    var title: String? = nil
    @ViewBuilder let content: Content
    @Environment(\.fluent) private var ink

    var body: some View {
        VStack(alignment: .leading, spacing: ink.compact ? 6 : 9) {
            if let title { FluentHeading(title: title) }
            content
        }
        .labeledContentStyle(FluentLabelStyle())
        .padding(ink.compact ? 10 : 13)
        .frame(maxWidth: .infinity, alignment: .leading)
        .fluentSurface(ink.surface, border: ink.border)
    }
}

private struct FluentLabelStyle: LabeledContentStyle {
    @Environment(\.fluent) private var ink

    func makeBody(configuration: Configuration) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            configuration.label.foregroundStyle(ink.muted)
            Spacer(minLength: 8)
            configuration.content
                .fontWeight(.medium)
                .monospacedDigit()
                .multilineTextAlignment(.trailing)
        }
    }
}

struct FluentBadge: View {
    enum Tone {
        case neutral, positive, warning, error

        func color(_ ink: FluentPalette) -> Color {
            switch self {
            case .neutral: return ink.muted
            case .positive: return ink.positive
            case .warning: return ink.warning
            case .error: return ink.error
            }
        }
    }

    let text: String
    let symbol: String
    var tone: Tone = .neutral
    @Environment(\.fluent) private var ink

    var body: some View {
        Label(text, systemImage: symbol)
            .font(.system(size: 12, weight: .medium))
            .foregroundStyle(tone.color(ink))
    }
}

struct FluentNotice: View {
    let text: String
    let symbol: String
    var tone: FluentBadge.Tone = .neutral
    @Environment(\.fluent) private var ink

    var body: some View {
        Label {
            Text(text).fixedSize(horizontal: false, vertical: true)
        } icon: {
            Image(systemName: symbol).foregroundStyle(tone.color(ink))
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .fluentSurface(tone.color(ink).opacity(0.08), border: tone.color(ink).opacity(0.38))
    }
}

struct FluentEmpty: View {
    let text: String
    let symbol: String
    @Environment(\.fluent) private var ink

    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: symbol)
                .font(.system(size: 19, weight: .medium))
                .foregroundStyle(ink.accent)
                .accessibilityHidden(true)
            Text(text).multilineTextAlignment(.center).foregroundStyle(ink.muted)
        }
        .padding(18)
        .frame(maxWidth: .infinity, minHeight: 88)
    }
}

struct FluentSearch: View {
    let prompt: String
    @Binding var text: String
    @FocusState private var focused: Bool
    @Environment(\.fluent) private var ink

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass").foregroundStyle(ink.muted).accessibilityHidden(true)
            TextField(prompt, text: $text)
                .textFieldStyle(.plain)
                .focused($focused)
                .accessibilityIdentifier("flags.search")
        }
        .padding(.horizontal, 10)
        .frame(minHeight: 33)
        .fluentSurface(ink.field, border: focused ? ink.accent : ink.border, radius: FluentLayout.controlRadius)
    }
}

struct FluentChoice<Selection: Hashable, Options: View>: View {
    let title: String
    @Binding var selection: Selection
    @ViewBuilder let options: Options
    @Environment(\.fluent) private var ink

    var body: some View {
        HStack(spacing: 10) {
            Text(title).foregroundStyle(ink.muted).accessibilityHidden(true)
            Spacer(minLength: 5)
            Picker(title, selection: $selection) { options }
                .labelsHidden()
                .fixedSize()
        }
    }
}

struct FluentToggleRow: View {
    let title: String
    @Binding var isOn: Bool

    var body: some View {
        Toggle(title, isOn: $isOn).toggleStyle(.switch).controlSize(.small)
    }
}

struct FluentProgress: View {
    let text: String

    var body: some View {
        HStack(spacing: 9) {
            ProgressView().controlSize(.small).accessibilityHidden(true)
            Text(text)
        }
    }
}

struct FluentMetric<Value: View>: View {
    let label: String
    @ViewBuilder let value: Value
    @Environment(\.fluent) private var ink

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label).font(.system(size: 12)).foregroundStyle(ink.muted)
            value.font(.system(size: 13, weight: .semibold)).monospacedDigit()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

struct FluentBrand: View {
    var size: CGFloat = 34
    private static let pliegue = Bundle.main.url(forResource: "FerruBlox", withExtension: "icns")
        .flatMap(NSImage.init(contentsOf:))

    var body: some View {
        HStack(spacing: 8) {
            Image(nsImage: Self.pliegue ?? NSApplication.shared.applicationIconImage)
                .resizable().aspectRatio(contentMode: .fit)
                .frame(width: size, height: size)
                .accessibilityHidden(true)
            Text("FerruBlox").font(.system(size: size >= 44 ? 22 : 18, weight: .semibold))
        }
    }
}

struct FluentDialog<Content: View, Actions: View>: View {
    let title: String
    let symbol: String
    @ViewBuilder let content: Content
    @ViewBuilder let actions: Actions
    @Environment(\.fluent) private var ink

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Label(title, systemImage: symbol)
                .font(.system(size: 17, weight: .semibold))
                .accessibilityAddTraits(.isHeader)
            content
            HStack(spacing: 8) {
                Spacer(minLength: 4)
                actions
            }
            .padding(.top, 2)
        }
        .padding(18)
        .frame(minWidth: 350, idealWidth: 416)
        .background(ink.canvas)
    }
}

struct FluentToast: View {
    let text: String
    @Environment(\.fluent) private var ink

    var body: some View {
        FluentBadge(text: text, symbol: "checkmark.circle", tone: .positive)
            .padding(8)
            .fluentSurface(ink.positive.opacity(0.08), border: ink.positive.opacity(0.32))
    }
}
