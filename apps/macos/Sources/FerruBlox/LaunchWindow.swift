import AppKit
import FerruPlatform
import SwiftUI

struct LaunchWindow: View {
    let language: AppLanguage
    var theme: BootstrapperTheme = .fluent
    var reduceMotion = false
    @EnvironmentObject private var launch: LaunchController
    @EnvironmentObject private var state: AppState
    @Environment(\.dismiss) private var dismiss

    private var version: String? {
        switch launch.stage {
        case .dispatching(let version), .identifying(let version): return version
        default: return state.report?.installations.first(where: { $0.signature == .official })?.version
        }
    }

    var body: some View {
        LaunchProgressView(language: language, stage: launch.stage, outcome: launch.last?.outcome,
                           version: version, canCancel: launch.canCancel,
                           onCancel: launch.cancel, onClose: { dismiss() },
                           theme: theme, reduceMotion: reduceMotion)
            .task(id: "\(launch.generation)-\(launch.shouldClose)") {
                guard launch.shouldClose else { return }
                do { try await Task.sleep(nanoseconds: 1_650_000_000) } catch { return }
                if launch.shouldClose { dismiss() }
            }
    }
}

struct LaunchProgressView: View {
    let language: AppLanguage
    let stage: RobloxLaunchStage?
    let outcome: LaunchOutcome?
    let version: String?
    let canCancel: Bool
    let onCancel: () -> Void
    let onClose: () -> Void
    var theme: BootstrapperTheme = .fluent
    var reduceMotion = false
    var isSimulation = false
    @Environment(\.fluent) private var ink
    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion

    private var quietMotion: Bool { reduceMotion || systemReduceMotion }
    private var status: String {
        if let step = BootstrapperStep(stage) { return step.status(language) }
        return outcome?.title(language) ?? language.text("Listo para abrir Roblox.", "Ready to open Roblox.")
    }

    private var failed: Bool {
        if case .failure = outcome, stage == nil { return true }
        return false
    }

    private var midnightInk: FluentPalette {
        FluentPalette(dark: true, increasedContrast: ink.increasedContrast)
    }

    var body: some View {
        Group {
            switch theme {
            case .fluent: fluent
            case .classic: classic
            case .midnight: midnight
            case .minimal: minimal
            case .retro: retro
            }
        }
        .frame(width: theme.panelWidth)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("launch.theme.\(theme.rawValue)")
    }

    private var fluent: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .center) {
                FluentBrand(size: 47)
                Spacer()
                versionLabel(ink.muted)
            }
            FluentCard(title: "Roblox Player") { statusLine(ink) }
            actions
        }
        .padding(18)
        .background(ink.canvas)
    }

    private var classic: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .center, spacing: 14) {
                FluentBrand(size: 43)
                Spacer()
                versionLabel(ink.muted)
            }
            .padding(18)
            .background(ink.surface)
            Rectangle().fill(ink.border).frame(height: 1)
            VStack(alignment: .leading, spacing: 14) {
                Text("Roblox Player").font(.system(size: 16, weight: .semibold))
                statusLine(ink, showSpinner: false)
                if stage != nil { activityBar(.capsule, palette: ink) }
                actions
            }
            .padding(18)
        }
        .background(ink.canvas)
    }

    private var midnight: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .center) {
                FluentBrand(size: 37)
                Spacer()
                versionLabel(midnightInk.muted)
            }
            statusLine(midnightInk, showSpinner: false)
                .font(.system(size: 14, weight: .medium))
            if let step = BootstrapperStep(stage) {
                MidnightSteps(current: step, language: language, palette: midnightInk)
            }
            actions
        }
        .padding(18)
        .background(midnightInk.canvas)
        .foregroundStyle(midnightInk.text)
        .tint(midnightInk.accent)
        .environment(\.fluent, midnightInk)
        .environment(\.colorScheme, .dark)
    }

    private var minimal: some View {
        VStack(spacing: 12) {
            FluentBrand(size: 31)
                .padding(.bottom, 3)
            statusLine(ink, showSpinner: false, centered: true)
            if stage != nil { activityBar(.hairline, palette: ink) }
            versionLabel(ink.muted)
            actions
        }
        .padding(20)
        .background(ink.canvas)
    }

    private var retro: some View {
        VStack(alignment: .leading, spacing: 11) {
            HStack {
                FluentBrand(size: 34)
                Spacer()
                versionLabel(ink.muted)
            }
            .padding(9)
            .background(ink.selection)
            .overlay { Rectangle().strokeBorder(ink.border, lineWidth: 1) }
            VStack(alignment: .leading, spacing: 10) {
                statusLine(ink, showSpinner: false)
                    .font(.system(size: 13, weight: .medium, design: .monospaced))
                if stage != nil { activityBar(.blocks, palette: ink) }
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(ink.field)
            .overlay { Rectangle().strokeBorder(ink.border, lineWidth: 1) }
            actions
        }
        .padding(14)
        .background(ink.canvas)
        .overlay { Rectangle().strokeBorder(ink.border, lineWidth: 1) }
    }

    @ViewBuilder private func versionLabel(_ color: Color) -> some View {
        if let version {
            Text(version)
                .font(.system(size: 11, weight: .medium, design: .monospaced))
                .foregroundStyle(color)
        }
    }

    @ViewBuilder private func statusLine(_ palette: FluentPalette, showSpinner: Bool = true, centered: Bool = false) -> some View {
        if failed {
            FluentNotice(text: status, symbol: "exclamationmark.circle", tone: .error)
                .accessibilityIdentifier("launch.status")
        } else {
            HStack(spacing: 9) {
                if stage != nil && showSpinner {
                    if quietMotion {
                        Image(systemName: "hourglass")
                            .foregroundStyle(palette.accent)
                            .accessibilityHidden(true)
                    } else {
                        ProgressView().controlSize(.small).accessibilityHidden(true)
                    }
                }
                Text(status)
                    .multilineTextAlignment(centered ? .center : .leading)
                    .fixedSize(horizontal: false, vertical: true)
                    .foregroundStyle(palette.text)
            }
            .frame(maxWidth: .infinity, alignment: centered ? .center : .leading)
            .accessibilityIdentifier("launch.status")
        }
    }

    private enum ActivityBar { case capsule, hairline, blocks }

    @ViewBuilder private func activityBar(_ style: ActivityBar, palette: FluentPalette) -> some View {
        switch style {
        case .capsule:
            if quietMotion {
                Capsule().fill(palette.accent.opacity(0.3)).frame(height: 5).accessibilityHidden(true)
            } else {
                ProgressView().progressViewStyle(.linear).controlSize(.small).tint(palette.accent).accessibilityHidden(true)
            }
        case .hairline:
            if quietMotion {
                Rectangle().fill(palette.accent.opacity(0.37)).frame(height: 2).accessibilityHidden(true)
            } else {
                ProgressView().progressViewStyle(.linear).controlSize(.mini).tint(palette.accent).accessibilityHidden(true)
            }
        case .blocks:
            RetroActivity(palette: palette, staticIndicator: quietMotion)
        }
    }

    @ViewBuilder private var actions: some View {
        if isSimulation || canCancel || stage == nil {
            HStack {
                if isSimulation {
                    FluentBadge(text: language.text("Simulación", "Simulation"), symbol: "eye", tone: .warning)
                        .accessibilityIdentifier("launch.simulation")
                }
                Spacer()
                if canCancel {
                    Button(language.text("Cancelar", "Cancel"), action: onCancel)
                        .keyboardShortcut(isSimulation ? nil : .cancelAction)
                } else if stage == nil {
                    Button(language.text("Cerrar", "Close"), action: onClose)
                        .fluentButton(.primary)
                        .keyboardShortcut(isSimulation ? nil : .cancelAction)
                }
            }
        }
    }
}

private struct MidnightSteps: View {
    let current: BootstrapperStep
    let language: AppLanguage
    let palette: FluentPalette

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(BootstrapperStep.allCases) { step in
                let inProgress = step == current
                let completed = step.rawValue < current.rawValue
                Label {
                    Text(step.label(language))
                        .font(.system(size: 12, weight: inProgress ? .semibold : .regular))
                } icon: {
                    Image(systemName: completed ? "checkmark.circle.fill" : inProgress ? "circle.inset.filled" : "circle")
                        .foregroundStyle(completed ? palette.positive : inProgress ? palette.accent : palette.muted)
                        .accessibilityHidden(true)
                }
                .foregroundStyle(inProgress ? palette.text : palette.muted)
                .accessibilityValue(completed ? language.text("Completada", "Completed") : inProgress ? language.text("En curso", "In progress") : language.text("Pendiente", "Pending"))
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .fluentSurface(palette.surface, border: palette.border)
    }
}

private struct RetroActivity: View {
    let palette: FluentPalette
    let staticIndicator: Bool

    var body: some View {
        Group {
            if staticIndicator {
                blocks(active: nil)
            } else {
                TimelineView(.periodic(from: .now, by: 0.25)) { context in
                    let active = Int(context.date.timeIntervalSinceReferenceDate * 4) % 8
                    blocks(active: active)
                }
            }
        }
        .accessibilityHidden(true)
    }

    private func blocks(active: Int?) -> some View {
        HStack(spacing: 4) {
            ForEach(0..<8) { index in
                Rectangle().fill(active == index ? palette.accent : palette.accent.opacity(0.24))
                    .frame(height: 7)
            }
        }
    }
}

private enum BootstrapperStep: Int, CaseIterable, Identifiable {
    case detection, validation, dispatch, identification

    var id: Self { self }

    init?(_ stage: RobloxLaunchStage?) {
        switch stage {
        case .detecting: self = .detection
        case .validating: self = .validation
        case .dispatching: self = .dispatch
        case .identifying: self = .identification
        case nil: return nil
        }
    }

    func status(_ language: AppLanguage) -> String {
        switch self {
        case .detection: return language.text("Buscando Roblox Player…", "Locating Roblox Player…")
        case .validation: return language.text("Verificando la instalación…", "Verifying the installation…")
        case .dispatch: return language.text("Abriendo con macOS…", "Opening with macOS…")
        case .identification: return language.text("Confirmando el proceso…", "Confirming the process…")
        }
    }

    func label(_ language: AppLanguage) -> String {
        switch self {
        case .detection: return language.text("Buscar el cliente", "Locate the client")
        case .validation: return language.text("Verificar la instalación", "Verify the installation")
        case .dispatch: return language.text("Abrir con macOS", "Open with macOS")
        case .identification: return language.text("Confirmar el proceso", "Confirm the process")
        }
    }
}
