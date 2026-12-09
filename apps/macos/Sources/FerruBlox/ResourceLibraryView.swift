import AppKit
import FerruPlatform
import SwiftUI
import UniformTypeIdentifiers

struct ResourceLibraryView: View {
    let kind: CustomizationEngine.ResourceKind
    let assets: [CustomizationEngine.Asset]
    let language: AppLanguage
    @ObservedObject var library: CustomizationLibrary
    @Environment(\.fluent) private var ink
    @State private var choice: Choice = .original(false)
    @State private var image: CGImage?
    @State private var soundData: Data?
    @State private var sound: NSSound?
    @State private var previewFailed = false
    @State private var loadingPreview = false
    @State private var removal: CustomizationEngine.Asset?

    private enum Choice: Hashable {
        case original(Bool)
        case imported(String)
    }

    private var l: (String, String) -> String { language.text }
    private var currentAsset: CustomizationEngine.Asset? {
        guard case .imported(let id) = choice else { return nil }
        return assets.first { $0.id == id }
    }

    var body: some View {
        FluentPage {
            FluentCard(title: l("Vista previa local", "Local preview")) {
                FluentBadge(text: l("Aplicación al cliente bloqueada", "Applying to Player is blocked"),
                            symbol: "lock.shield", tone: .warning)
                Text(blockReason).font(.caption).foregroundStyle(ink.muted)
                FluentChoice(title: l("Recurso", "Resource"), selection: $choice) {
                    Text(originalName(false)).tag(Choice.original(false))
                    Text(originalName(true)).tag(Choice.original(true))
                    ForEach(assets) { asset in Text(asset.name).tag(Choice.imported(asset.id)) }
                }.accessibilityIdentifier("customization.resource.choice")
                preview
            }
            FluentCard(title: l("Biblioteca local", "Local library")) {
                Text(formatDescription).foregroundStyle(ink.muted).font(.caption)
                Button(l("Importar archivo…", "Import file…"), action: importFile)
                    .accessibilityIdentifier("customization.resource.import")
                    .disabled(library.busy)
                ForEach(assets) { asset in
                    Divider()
                    HStack(spacing: 8) {
                        Button {
                            choice = .imported(asset.id)
                        } label: {
                            VStack(alignment: .leading, spacing: 3) {
                                Text(asset.name)
                                Text(asset.format.uppercased() + " · " + ByteCountFormatter.string(fromByteCount: Int64(asset.size), countStyle: .file))
                                    .font(.caption).foregroundStyle(ink.muted)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }.fluentButton(.row)
                        Button {
                            removal = asset
                        } label: {
                            Image(systemName: "trash")
                        }
                        .accessibilityLabel(l("Eliminar recurso", "Delete resource") + " " + asset.name)
                        .disabled(library.busy)
                    }
                }
            }
        }
        .task(id: choice) { await loadPreview() }
        .task(id: sound) {
            guard let active = sound else { return }
            let duration = active.duration
            guard duration.isFinite && duration > 0 && duration <= 20.1 else { return }
            do { try await Task.sleep(for: .seconds(duration + 0.1)) } catch { return }
            if sound === active { sound = nil }
        }
        .onDisappear { sound?.stop(); sound = nil; image = nil; soundData = nil }
        .sheet(item: $removal) { asset in
            FluentDialog(title: l("¿Eliminar el recurso local?", "Delete the local resource?"), symbol: "trash") {
                Text(asset.name)
            } actions: {
                Button(l("Cancelar", "Cancel"), role: .cancel) { removal = nil }.keyboardShortcut(.cancelAction)
                Button(l("Eliminar", "Delete"), role: .destructive) {
                    removal = nil
                    library.change({ try $0.removeAsset(asset.id) }) { _ in
                        if choice == .imported(asset.id) { choice = .original(false) }
                    }
                }.fluentButton(.danger)
            }
        }
    }

    private var blockReason: String {
        l("Los recursos del Player están sellados. Esta biblioteca conserva archivos propios para preparar y probar cambios.",
          "Player resources are sealed. This library keeps local files for preparation and preview.")
    }

    private var formatDescription: String {
        switch kind {
        case .cursor: return l("PNG estático · hasta 256 × 256 · 1 MiB.", "Static PNG · up to 256 × 256 · 1 MiB.")
        case .visual: return l("PNG estático · hasta 2048 × 2048 · 1 MiB.", "Static PNG · up to 2048 × 2048 · 1 MiB.")
        case .sound: return l("WAV PCM · hasta 20 s · 1 MiB.", "PCM WAV · up to 20 s · 1 MiB.")
        }
    }

    private func originalName(_ alternate: Bool) -> String {
        switch kind {
        case .cursor: return alternate ? l("Mira Pliegue", "Pliegue crosshair") : l("Puntero Pliegue", "Pliegue pointer")
        case .sound: return alternate ? l("Confirmación original", "Original confirmation") : l("Pulso original", "Original pulse")
        case .visual: return alternate ? l("Mosaico grafito", "Graphite mosaic") : l("Pliegue diagonal", "Diagonal Pliegue")
        }
    }

    @ViewBuilder private var preview: some View {
        if loadingPreview {
            FluentProgress(text: l("Cargando recurso…", "Loading resource…")).frame(minHeight: 50)
        } else if previewFailed {
            FluentNotice(text: language.customizationError("invalid_asset"), symbol: "exclamationmark.circle", tone: .error)
        } else if kind == .sound {
            HStack(spacing: 9) {
                Button(l("Reproducir", "Play"), action: play).fluentButton(.primary)
                    .accessibilityIdentifier("customization.sound.play")
                Button(l("Detener", "Stop")) { sound?.stop(); sound = nil }.disabled(sound == nil)
            }
            .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
        } else {
            ZStack {
                RoundedRectangle(cornerRadius: FluentLayout.radius).fill(ink.field)
                if let image {
                    Image(decorative: image, scale: 1)
                        .interpolation(kind == .cursor ? .none : .high).resizable().scaledToFit()
                        .frame(maxWidth: kind == .cursor ? 98 : 420, maxHeight: 136)
                } else if case .original(let alternate) = choice {
                    if kind == .cursor {
                        CursorShape(crosshair: alternate)
                            .fill(ink.accent, style: FillStyle(eoFill: true))
                            .overlay { CursorShape(crosshair: alternate).stroke(ink.text, lineWidth: 1.25) }
                            .frame(width: 59, height: 70)
                    } else {
                        VisualSwatch(alternate: alternate).frame(maxWidth: 330, maxHeight: 112)
                    }
                }
            }
            .padding(1)
            .frame(height: 155)
            .fluentSurface(ink.field, border: ink.border)
            .accessibilityLabel(l("Previsualización del recurso", "Resource preview"))
            .accessibilityIdentifier("customization.resource.preview")
        }
    }

    private func importFile() {
        CustomizationPicker.open(types: kind == .sound ? [.wav] : [.png]) { url in
            let kind = kind
            let basename = url.deletingPathExtension().lastPathComponent
            let safeScalars = basename.unicodeScalars.filter {
                !CharacterSet.controlCharacters.contains($0) && !"/\\:".unicodeScalars.contains($0)
            }
            let clipped = String(String.UnicodeScalarView(safeScalars))
                .prefix(whileAccumulatedUTF8Fits: 120).trimmingCharacters(in: .whitespacesAndNewlines)
            let name = clipped.isEmpty || clipped == "." || clipped == ".."
                ? l("Recurso importado", "Imported resource") : clipped
            library.change({ try $0.importAsset(kind: kind, name: name, from: url) },
                           feedback: l("Recurso guardado en la biblioteca local.", "Resource saved in the local library.")) { asset in
                choice = .imported(asset.id)
            }
        }
    }

    @MainActor private func loadPreview() async {
        sound?.stop()
        sound = nil
        image = nil
        soundData = nil
        previewFailed = false
        loadingPreview = false
        guard case .imported = choice else { return }
        guard let asset = currentAsset else { previewFailed = true; return }
        let selection = choice
        let engine = library.engine
        loadingPreview = true
        do {
            let content = try await Task.detached(priority: .userInitiated) {
                let bytes = try engine.resource(asset.id)
                if asset.kind == .sound { return ResourcePreview.audio(bytes) }
                return ResourcePreview.image(try CustomizationMedia.thumbnail(bytes, as: asset.kind))
            }.value
            guard !Task.isCancelled, choice == selection else { return }
            switch content {
            case .image(let thumbnail): image = thumbnail
            case .audio(let bytes): soundData = bytes
            }
        } catch {
            guard !Task.isCancelled, choice == selection else { return }
            previewFailed = true
        }
        loadingPreview = false
    }

    private func play() {
        sound?.stop()
        let data: Data?
        if case .original(let alternate) = choice {
            data = OriginalTone.data(alternate: alternate)
        } else {
            data = soundData
        }
        guard let data, let player = NSSound(data: data) else { previewFailed = true; return }
        player.volume = 0.22
        sound = player
        if !player.play() { previewFailed = true }
    }
}

private enum ResourcePreview: Sendable {
    case image(CGImage)
    case audio(Data)
}

private struct CursorShape: Shape {
    let crosshair: Bool

    func path(in rect: CGRect) -> Path {
        var path = Path()
        if crosshair {
            path.addEllipse(in: rect.insetBy(dx: 10, dy: 15))
            path.addEllipse(in: rect.insetBy(dx: 19, dy: 24))
            let center = CGPoint(x: rect.midX, y: rect.midY)
            path.addRect(CGRect(x: center.x - 1.5, y: center.y - 25, width: 3, height: 7))
            path.addRect(CGRect(x: center.x - 1.5, y: center.y + 18, width: 3, height: 7))
            path.addRect(CGRect(x: center.x - 25, y: center.y - 1.5, width: 7, height: 3))
            path.addRect(CGRect(x: center.x + 18, y: center.y - 1.5, width: 7, height: 3))
        } else {
            let points: [(CGFloat, CGFloat)] = [
                (0.12, 0.08), (0.9, 0.61), (0.56, 0.65), (0.68, 0.88),
                (0.49, 0.96), (0.38, 0.72), (0.12, 0.89)
            ]
            path.addLines(points.map { CGPoint(x: rect.minX + $0.0 * rect.width, y: rect.minY + $0.1 * rect.height) })
            path.closeSubpath()
        }
        return path
    }
}

private struct VisualSwatch: View {
    let alternate: Bool
    @Environment(\.fluent) private var ink

    var body: some View {
        Canvas { context, size in
            for column in 0..<8 {
                for row in 0..<3 {
                    let step = size.width / 8
                    let top = size.height / 3
                    let box = CGRect(x: CGFloat(column) * step, y: CGFloat(row) * top, width: step - 3, height: top - 3)
                    var fold = Path()
                    fold.move(to: box.origin)
                    fold.addLine(to: CGPoint(x: box.maxX, y: box.minY))
                    fold.addLine(to: CGPoint(x: box.minX, y: box.maxY))
                    fold.closeSubpath()
                    let visible = (column + row).isMultiple(of: alternate ? 3 : 2)
                    context.fill(Path(box), with: .color(visible ? ink.selection : ink.surface))
                    context.fill(fold, with: .color(visible ? ink.accent : ink.muted.opacity(0.28)))
                }
            }
        }
    }
}

private enum OriginalTone {
    static func data(alternate: Bool) -> Data {
        let rate = 22_050
        let count = alternate ? 4400 : 2400
        let length = count * 2
        var bytes = Data("RIFF".utf8)
        func append(_ value: UInt32, width: Int) {
            for offset in 0..<width { bytes.append(UInt8(truncatingIfNeeded: value >> (8 * offset))) }
        }
        append(UInt32(36 + length), width: 4)
        bytes.append(contentsOf: "WAVEfmt ".utf8)
        append(16, width: 4)
        append(1, width: 2)
        append(1, width: 2)
        append(UInt32(rate), width: 4)
        append(UInt32(rate * 2), width: 4)
        append(2, width: 2)
        append(16, width: 2)
        bytes.append(contentsOf: "data".utf8)
        append(UInt32(length), width: 4)
        for index in 0..<count {
            let fraction = Double(index) / Double(count)
            let time = Double(index) / Double(rate)
            let wave = sin(2 * .pi * (alternate ? 660 : 440) * time) +
                (alternate ? 0.35 * sin(2 * .pi * 990 * time) : 0)
            let ramp = min(1, fraction * 40) * pow(1 - fraction, 2)
            append(UInt32(bitPattern: Int32(wave * ramp * 8500)), width: 2)
        }
        return bytes
    }
}

private extension String {
    func prefix(whileAccumulatedUTF8Fits limit: Int) -> String {
        var length = 0
        return String(prefix { character in
            length += String(character).utf8.count
            return length <= limit
        })
    }
}
