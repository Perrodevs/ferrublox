import FerruPlatform
import SwiftUI

@MainActor
final class LibraryCoordinator: ObservableObject {
    @Published private(set) var snapshot: ExperienceLibrary.State?
    @Published private(set) var metadata: [UInt64: ExperienceMetadata] = [:]
    @Published private(set) var changing = false
    @Published private(set) var issue: String?
    @Published private var lookupFailure: (place: UInt64, error: MetadataFailure)?
    @Published private(set) var lookingUp: UInt64?
    @Published var requestedFocus: UInt64?
    @Published var requestedPerformance: UUID?

    private let store: LibraryOperations
    private lazy var cache = ExperienceMetadataCache.local
    private(set) lazy var publicService = ExperienceMetadataService()
    private var lookup: Task<Void, Never>?
    private var reloadToken = UUID()
    private var artworkRelease: Task<Void, Never>?
    private var displayedRevision: UInt64 = 0
    private var viewGeneration = UUID()

    init(engine: ExperienceLibrary = .local) { store = LibraryOperations(engine: engine) }

    func reload(done: @escaping () -> Void = {}) {
        let token = UUID()
        reloadToken = token
        if snapshot == nil { issue = nil }
        Task {
            defer { done() }
            do {
                let stored = try await store.call { try $0.state() }
                let cached = await cache.values()
                guard token == reloadToken else { return }
                if metadata.isEmpty { metadata = cached }
                show(stored)
            } catch {
                if token == reloadToken { issue = Self.code(error) }
            }
        }
    }

    func metadataIssue(for place: UInt64) -> MetadataFailure? {
        lookupFailure?.place == place ? lookupFailure?.error : nil
    }

    func add(_ input: String, select: @escaping (UInt64) -> Void) {
        guard !changing else { return }
        let id: UInt64
        do { id = try ExperienceLibrary.parse(input) }
        catch { issue = Self.code(error); return }
        let generation = viewGeneration
        mutate({ try $0.favorite(id, enabled: true) }) {
            guard generation == self.viewGeneration else { return }
            select(id)
            self.fetch(id)
        }
    }

    func mutate(_ operation: @escaping @Sendable (ExperienceLibrary) throws -> ExperienceLibrary.State,
                done: @escaping () -> Void = {}) {
        guard !changing else { return }
        changing = true
        issue = nil
        reloadToken = UUID()
        Task {
            defer { changing = false }
            do {
                show(try await store.call(operation))
                done()
            } catch { issue = Self.code(error) }
        }
    }

    func fetch(_ place: UInt64, force: Bool = false) {
        guard force || metadata[place]?.isFresh() != true else { return }
        lookup?.cancel()
        lookupFailure = nil
        lookingUp = place
        let service = publicService
        let cache = cache
        lookup = Task { [weak self] in
            do {
                let result = try await service.metadata(place)
                try Task.checkCancellation()
                await cache.keep(result)
                let stored = await cache.values()
                guard !Task.isCancelled else { return }
                self?.metadata = stored
            } catch {
                if !Task.isCancelled {
                    self?.lookupFailure = (place, error as? MetadataFailure ?? .unavailable)
                }
            }
            guard !Task.isCancelled else { return }
            self?.lookingUp = nil
            self?.lookup = nil
        }
    }

    func leave() {
        viewGeneration = UUID()
        lookupFailure = nil
        lookup?.cancel()
        lookup = nil
        lookingUp = nil
        if artworkRequested {
            artworkRequested = false
            let service = publicService
            artworkRelease = Task { await service.releaseArtwork() }
        }
    }

    private var artworkRequested = false

    func artwork(_ universe: UInt64) async -> CGImage? {
        let generation = viewGeneration
        await artworkRelease?.value
        guard !Task.isCancelled, generation == viewGeneration else { return nil }
        artworkRelease = nil
        artworkRequested = true
        return try? await publicService.artwork(universe)
    }

    func record(_ entry: ExperienceLibrary.Entry) {
        updateFromEvent { try $0.record(entry) }
    }

    func link(_ entry: String, to performance: UUID, milliseconds: UInt64) {
        updateFromEvent { try $0.associate(entry, session: performance, milliseconds: milliseconds) }
    }

    func unlink(_ session: UUID) {
        updateFromEvent { try $0.disassociate(session) }
    }

    private func updateFromEvent(_ action: @escaping @Sendable (ExperienceLibrary) throws -> ExperienceLibrary.State) {
        Task {
            do {
                show(try await store.call(action))
            } catch {
                issue = Self.code(error)
            }
        }
    }

    private func show(_ result: LibraryOperations.Result) {
        guard result.revision > displayedRevision else { return }
        displayedRevision = result.revision
        snapshot = result.state
    }

    private static func code(_ error: Error) -> String {
        (error as? ExperienceLibrary.Failure)?.code ?? "unavailable"
    }
}

private actor LibraryOperations {
    struct Result: Sendable {
        let revision: UInt64
        let state: ExperienceLibrary.State
    }

    private var revision: UInt64 = 0
    let engine: ExperienceLibrary
    init(engine: ExperienceLibrary) { self.engine = engine }

    func call(_ operation: @Sendable (ExperienceLibrary) throws -> ExperienceLibrary.State) throws -> Result {
        let state = try operation(engine)
        revision += 1
        return Result(revision: revision, state: state)
    }
}
