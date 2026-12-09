import FerruPlatform
import SwiftUI

struct ExperienceLibraryView: View {
    let language: AppLanguage
    @ObservedObject var library: LibraryCoordinator
    let launch: (String) -> Void
    let showPerformance: (UUID) -> Void
    let toggleHistory: (Bool) -> Void
    @Environment(\.fluent) private var ink
    @Environment(\.openURL) private var openURL
    @State private var view = Content.favorites
    @State private var query = ""
    @State private var input = ""
    @State private var order = Ordering.recent
    @State private var collectionID: String?
    @State private var selected: UInt64?
    @State private var cover: Cover?
    @State private var naming: NamedCollection?
    @State private var deletion: Deletion?

    private struct CoverRequest: Hashable {
        let place: UInt64
        let universe: UInt64
    }

    private struct Cover {
        let request: CoverRequest
        let image: CGImage
    }

    private enum Content: Hashable { case favorites, history }
    private enum Ordering: Hashable { case recent, name, place }

    private enum Deletion: Identifiable {
        case collection(ExperienceLibrary.Collection)
        case history(String)
        case allHistory

        var id: String {
            switch self {
            case .collection(let value): return "collection-" + value.id
            case .history(let id): return "entry-" + id
            case .allHistory: return "all"
            }
        }
    }

    private struct NamedCollection: Identifiable {
        let id = UUID()
        var collection: ExperienceLibrary.Collection? = nil
    }

    private var t: (String, String) -> String { language.text }

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            Picker(t("Biblioteca", "Library"), selection: $view) {
                Text(t("Favoritos", "Favorites")).tag(Content.favorites)
                Text(t("Actividad", "Activity")).tag(Content.history)
            }
            .pickerStyle(.segmented).labelsHidden()
            .padding(.horizontal, FluentLayout.inset)
            .accessibilityIdentifier("library.tabs")
            if let issue = library.issue {
                FluentNotice(text: message(issue), symbol: "exclamationmark.circle", tone: .error)
                    .padding(.horizontal, FluentLayout.inset)
            }
            FluentPage {
                if let state = library.snapshot {
                    if view == .favorites {
                        favorites(state)
                    } else {
                        history(state)
                    }
                } else if library.issue == nil {
                    FluentProgress(text: t("Cargando biblioteca…", "Loading library…"))
                } else {
                    Button(t("Recargar", "Reload")) { library.reload() }
                }
            }
        }
        .onAppear { library.reload(); applyFocus() }
        .onChange(of: library.requestedFocus) { _ in applyFocus() }
        .onDisappear { cover = nil; library.leave() }
        .onChange(of: view) { new in
            if new != .favorites { cover = nil; library.leave() }
        }
        .sheet(item: $naming) { item in
            CollectionNameSheet(original: item.collection?.name ?? "", language: language, library: library) { name in
                library.mutate({ engine in
                    if let id = item.collection?.id { return try engine.renameCollection(id, name: name) }
                    return try engine.createCollection(name)
                }) { naming = nil }
            }
        }
        .sheet(item: $deletion) { item in
            removal(item)
        }
    }

    private func applyFocus() {
        guard let id = library.requestedFocus else { return }
        view = .favorites
        selected = id
        library.requestedFocus = nil
    }

    @ViewBuilder private func favorites(_ state: ExperienceLibrary.State) -> some View {
        if let selected, state.favorites.contains(where: { $0.place_id == selected }) {
            details(selected, state: state)
        } else {
            FluentCard(title: t("Añadir experiencia", "Add experience")) {
                HStack {
                    TextField(t("Place ID o URL oficial de Roblox", "Place ID or official Roblox URL"), text: $input)
                        .textFieldStyle(.roundedBorder)
                        .accessibilityIdentifier("library.add.input")
                        .onSubmit(add)
                    Button(t("Añadir", "Add"), action: add)
                        .fluentButton(.primary).disabled(library.changing || input.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                        .accessibilityIdentifier("library.add")
                }
            }
            FluentCard(title: t("Tus favoritos", "Your favorites")) {
                TextField(t("Buscar por nombre, creador o Place ID", "Search name, creator or Place ID"), text: $query)
                    .textFieldStyle(.roundedBorder)
                    .accessibilityIdentifier("library.search")
                FluentChoice(title: t("Colección", "Collection"), selection: $collectionID) {
                    Text(t("Todos los favoritos", "All favorites")).tag(String?.none)
                    ForEach(state.collections) { item in Text(item.name).tag(Optional(item.id)) }
                }.accessibilityIdentifier("library.collection")
                FluentChoice(title: t("Orden", "Sort"), selection: $order) {
                    Text(t("Más recientes", "Most recent")).tag(Ordering.recent)
                    Text(t("Nombre", "Name")).tag(Ordering.name)
                    Text("Place ID").tag(Ordering.place)
                }
                HStack {
                    Button(t("Nueva colección…", "New collection…")) { naming = NamedCollection() }
                        .accessibilityIdentifier("library.collection.create")
                    if let current = state.collections.first(where: { $0.id == collectionID }) {
                        Menu(t("Administrar colección", "Manage collection")) {
                            Button(t("Renombrar…", "Rename…")) { naming = NamedCollection(collection: current) }
                            Button(t("Eliminar…", "Delete…"), role: .destructive) { deletion = .collection(current) }
                        }
                    }
                }
            }
            let rows = filtered(state)
            if rows.isEmpty {
                FluentEmpty(text: t("No hay experiencias para mostrar.", "No experiences to show."), symbol: "bookmark")
            } else {
                ForEach(rows) { favorite in
                    favoriteRow(favorite)
                }
            }
        }
    }

    private func add() {
        library.add(input) {
            selected = $0
            input = ""
        }
    }

    private func favoriteRow(_ favorite: ExperienceLibrary.Favorite) -> some View {
        let cached = library.metadata[favorite.place_id]
        return Button {
            selected = favorite.place_id
        } label: {
            HStack(spacing: 10) {
                Image(systemName: "bookmark.fill").foregroundStyle(ink.accent).accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 3) {
                    Text(cached?.name ?? "Place ID \(favorite.place_id)")
                    if let cached {
                        Text(cached.creator ?? "Place ID \(favorite.place_id)")
                            .font(.caption).foregroundStyle(ink.muted)
                    }
                }
                Spacer()
                Image(systemName: "chevron.right").font(.caption).foregroundStyle(ink.muted).accessibilityHidden(true)
            }.frame(minHeight: 37)
        }
        .accessibilityIdentifier("library.favorite.\(favorite.place_id)")
    }

    private func filtered(_ state: ExperienceLibrary.State) -> [ExperienceLibrary.Favorite] {
        let places = state.collections.first(where: { $0.id == collectionID }).map { Set($0.place_ids) }
        return state.favorites.filter { item in
            let cached = library.metadata[item.place_id]
            return (places?.contains(item.place_id) ?? true) &&
                (query.isEmpty || [cached?.name, cached?.creator, String(item.place_id)].compactMap { $0 }
                    .contains { $0.localizedCaseInsensitiveContains(query) })
        }.sorted { a, b in
            switch order {
            case .recent: return (a.added_ms, a.place_id) > (b.added_ms, b.place_id)
            case .place: return a.place_id < b.place_id
            case .name:
                let aName = library.metadata[a.place_id]?.name ?? String(a.place_id)
                let bName = library.metadata[b.place_id]?.name ?? String(b.place_id)
                let comparison = aName.localizedStandardCompare(bName)
                return comparison == .orderedSame ? a.place_id < b.place_id : comparison == .orderedAscending
            }
        }
    }

    @ViewBuilder private func details(_ place: UInt64, state: ExperienceLibrary.State) -> some View {
        let cached = library.metadata[place]
        Button { selected = nil; library.leave() } label: {
            Label(t("Volver a favoritos", "Back to favorites"), systemImage: "chevron.left")
        }.accessibilityIdentifier("library.back")
        FluentCard {
            HStack(alignment: .top, spacing: 12) {
                artwork(place: place, universe: cached?.universe)
                VStack(alignment: .leading, spacing: 5) {
                    Text(cached?.name ?? "Place ID \(place)").font(.system(size: 20, weight: .semibold))
                        .accessibilityAddTraits(.isHeader)
                    if let creator = cached?.creator { Text(creator).foregroundStyle(ink.muted) }
                    if cached != nil { Text("Place ID \(place)").monospacedDigit().foregroundStyle(ink.muted) }
                    if cached?.isFresh() == false {
                        FluentBadge(text: t("Datos guardados · actualización disponible", "Cached data · update available"), symbol: "clock")
                    } else if cached == nil {
                        Text(t("Ficha pública sin datos guardados.", "No cached public information.")).foregroundStyle(ink.muted)
                    }
                }
                Spacer(minLength: 0)
            }
            if library.lookingUp == place {
                FluentProgress(text: t("Consultando Roblox…", "Checking Roblox…"))
            } else if let error = library.metadataIssue(for: place) {
                FluentNotice(text: metadataMessage(error), symbol: "info.circle", tone: .warning)
            }
            Button(t("Actualizar ficha", "Refresh information")) { library.fetch(place, force: true) }
                .disabled(library.lookingUp != nil).accessibilityIdentifier("library.metadata.refresh")
            ViewThatFits(in: .horizontal) {
                HStack { placeActions(place) }.fixedSize(horizontal: true, vertical: false)
                VStack(alignment: .leading) { placeActions(place) }
            }
        }
        if !state.collections.isEmpty {
            FluentCard(title: t("Colecciones", "Collections")) {
                ForEach(state.collections) { item in
                    FluentToggleRow(title: item.name, isOn: Binding(get: { item.place_ids.contains(place) }, set: { enabled in
                        library.mutate { try $0.member(place, of: item.id, enabled: enabled) }
                    })).disabled(library.changing)
                }
            }
        }
        Button(t("Quitar de favoritos", "Remove favorite")) {
            library.mutate({ try $0.favorite(place, enabled: false) }) {
                selected = nil
                cover = nil
                library.leave()
            }
        }.disabled(library.changing).accessibilityIdentifier("library.favorite.remove")
    }

    private func artwork(place: UInt64, universe: UInt64?) -> some View {
        let request = universe.map { CoverRequest(place: place, universe: $0) }
        return ZStack {
            RoundedRectangle(cornerRadius: 8).fill(ink.field)
            if let cover, cover.request == request {
                Image(decorative: cover.image, scale: 1).resizable().scaledToFit()
            } else {
                Image(systemName: "photo").font(.system(size: 26)).foregroundStyle(ink.muted)
            }
        }
        .frame(width: 104, height: 104)
        .fluentSurface(ink.field, border: ink.border)
        .accessibilityHidden(true)
        .task(id: request) {
            guard let request else { return }
            let image = await library.artwork(request.universe)
            if !Task.isCancelled { cover = image.map { Cover(request: request, image: $0) } }
        }
    }

    @ViewBuilder private func placeActions(_ place: UInt64) -> some View {
        Button(t("Abrir página oficial", "Open official page")) { openURL(ExperienceLibrary.page(place)) }
            .accessibilityIdentifier("library.officialPage")
        Button(t("Solicitar lanzamiento", "Request launch")) { launch(String(place)) }
            .fluentButton(.primary).accessibilityIdentifier("library.launch")
    }

    @ViewBuilder private func history(_ state: ExperienceLibrary.State) -> some View {
        FluentCard(title: t("Historial local", "Local history")) {
            FluentToggleRow(title: t("Guardar solicitudes de lanzamiento", "Keep launch requests"),
                            isOn: Binding(get: { state.history_enabled }, set: toggleHistory))
                .disabled(library.changing).accessibilityIdentifier("library.history.enabled")
            Text(t("Una solicitud y un proceso verificado son evidencias distintas. El historial carece de confirmación de la experiencia.",
                   "A request and a verified process are separate evidence. History has no confirmation of the experience."))
                .foregroundStyle(ink.muted)
            if !state.history.isEmpty {
                Button(t("Borrar historial…", "Clear history…")) { deletion = .allHistory }
            }
        }
        if state.history.isEmpty {
            FluentEmpty(text: t("No hay solicitudes guardadas.", "No saved requests."), symbol: "clock")
        }
        ForEach(state.history) { entry in
            FluentCard(title: entryName(entry)) {
                LabeledContent(t("Fecha", "Date")) {
                    Text(Date(timeIntervalSince1970: Double(entry.date_ms) / 1_000).formatted(date: .abbreviated, time: .shortened))
                }
                LabeledContent(t("Lanzamiento", "Launch"), value: entry.outcome.title(language))
                LabeledContent(t("Proceso", "Process"), value: entry.player_verified ? t("Verificado", "Verified") : t("Sin verificar", "Unverified"))
                if let version = entry.version { LabeledContent(t("Versión", "Version"), value: version) }
                if let duration = entry.duration_ms {
                    LabeledContent(t("Duración de la grabación", "Recording duration"), value: labDuration(Double(duration) / 1_000))
                }
                HStack {
                    if let key = entry.performance_id, let uuid = UUID(uuidString: key) {
                        Button(t("Ver sesión de Rendimiento", "View Performance session")) { showPerformance(uuid) }
                    }
                    Button(t("Eliminar registro…", "Delete entry…")) { deletion = .history(entry.id) }
                }
            }
        }
    }

    private func entryName(_ entry: ExperienceLibrary.Entry) -> String {
        guard let id = entry.place_id else { return t("Apertura del Player", "Player opening") }
        let title = library.metadata[id]?.name ?? "Place ID \(id)"
        return t("Solicitada", "Requested") + " · " + title
    }

    private func removal(_ item: Deletion) -> some View {
        let title: String
        let explanation: String
        switch item {
        case .collection(let collection):
            title = t("¿Eliminar colección?", "Delete collection?")
            explanation = collection.name + " · " + t("Se conservan los favoritos.", "Favorites are kept.")
        case .history, .allHistory:
            title = t("¿Eliminar del historial?", "Remove from history?")
            explanation = t("Se conservan las sesiones de Rendimiento.", "Performance sessions are kept.")
        }
        return FluentDialog(title: title, symbol: "trash") {
            Text(explanation)
        } actions: {
            Button(t("Cancelar", "Cancel"), role: .cancel) { deletion = nil }.keyboardShortcut(.cancelAction)
            Button(t("Eliminar", "Delete"), role: .destructive) {
                deletion = nil
                switch item {
                case .collection(let value):
                    library.mutate({ try $0.removeCollection(value.id) }) {
                        if collectionID == value.id { collectionID = nil }
                    }
                case .history(let id): library.mutate { try $0.removeHistory(id) }
                case .allHistory: library.mutate { try $0.clearHistory() }
                }
            }.fluentButton(.danger)
        }
    }

    private func message(_ code: String) -> String {
        switch code {
        case "invalid_input", "invalid_place", "invalid_url":
            return t("Escribe un Place ID válido o una URL HTTPS de roblox.com/games.", "Enter a valid Place ID or an HTTPS roblox.com/games URL.")
        case "invalid_name", "duplicate_name":
            return t("Elige un nombre válido que aún no se use.", "Choose a valid name that is not in use.")
        case "store_full", "limit":
            return t("La biblioteca alcanzó su límite.", "The library reached its limit.")
        default:
            return t("No se pudo completar la operación de biblioteca.", "The library operation could not finish.")
        }
    }

    private func metadataMessage(_ error: MetadataFailure) -> String {
        switch error {
        case .notFound: return t("El servicio público no devolvió una ficha para este Place ID.", "The public service returned no information for this Place ID.")
        case .rateLimited: return t("El servicio pidió esperar. La ficha guardada queda disponible.", "The service asked to wait. Cached information remains available.")
        case .unavailable, .invalidResponse:
            return t("Ficha temporalmente no disponible. Los favoritos locales siguen accesibles.", "Public information is temporarily unavailable. Local favorites remain accessible.")
        }
    }
}

private struct CollectionNameSheet: View {
    let language: AppLanguage
    @ObservedObject var library: LibraryCoordinator
    let save: (String) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var name: String
    private let editing: Bool

    init(original: String, language: AppLanguage, library: LibraryCoordinator, save: @escaping (String) -> Void) {
        self.language = language
        self.library = library
        self.save = save
        _name = State(initialValue: original)
        editing = !original.isEmpty
    }

    var body: some View {
        let t = language.text
        FluentDialog(title: editing ? t("Renombrar colección", "Rename collection") : t("Nueva colección", "New collection"),
                     symbol: "folder") {
            TextField(t("Nombre", "Name"), text: $name).textFieldStyle(.roundedBorder)
                .accessibilityIdentifier("library.collection.name")
            if library.issue != nil {
                FluentNotice(text: t("Revisa el nombre o los límites de la biblioteca.", "Check the name or the library limits."),
                             symbol: "exclamationmark.circle", tone: .error)
            }
        } actions: {
            Button(t("Cancelar", "Cancel"), role: .cancel) { dismiss() }.keyboardShortcut(.cancelAction)
            Button(t("Guardar", "Save")) { save(name) }
                .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || library.changing)
                .fluentButton(.primary).accessibilityIdentifier("library.collection.save")
        }
    }
}

private extension ExperienceLibrary.Outcome {
    func title(_ language: AppLanguage) -> String {
        switch self {
        case .started: return language.text("Player abierto", "Player opened")
        case .reused: return language.text("Player existente activado", "Existing Player activated")
        case .experience: return language.text("Solicitud entregada", "Request delivered")
        case .cancelled: return language.text("Cancelado", "Cancelled")
        case .failure: return language.text("Falló", "Failed")
        }
    }
}
