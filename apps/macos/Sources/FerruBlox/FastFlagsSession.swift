import FerruPlatform
import Foundation

@MainActor
final class FastFlagsSession: ObservableObject {
    @Published private(set) var catalog: ConfigurationEngine.Catalog?
    @Published private(set) var draft: ConfigurationEngine.Draft?
    @Published private(set) var backups = [ConfigurationEngine.Backup]()
    @Published private(set) var changes: [ConfigurationEngine.Change]?
    @Published private(set) var busy = false
    @Published private(set) var canWrite = false
    @Published private(set) var feedback: String?
    @Published private(set) var needsReview = false
    @Published var document = "{}" {
        didSet { changes = nil }
    }

    var hasPendingEdits: Bool { document != (draft?.json ?? "{}") }
    var pendingJSON: String? { hasPendingEdits ? document : nil }
    private let engine: ConfigurationEngine
    weak var integrations: IntegrationCoordinator?

    init(engine: ConfigurationEngine = .local) { self.engine = engine }

    private var opened = false
    private var profileDraftStaged = false

    private func perform(_ action: @escaping @MainActor () async throws -> Void) {
        guard !busy else { return }
        busy = true
        feedback = nil
        Task {
            defer { busy = false }
            do { try await action() }
            catch {
                if let failure = error as? ConfigurationEngine.Failure {
                    feedback = failure.code
                    if failure.code == "external_change" { canWrite = false }
                } else if let failure = error as? ConfigurationFiles.Failure {
                    switch failure {
                    case .tooLarge: feedback = "too_large"
                    case .existingFile: feedback = "existing_file"
                    case .protectedDestination: feedback = "protected_destination"
                    default: feedback = "file_failed"
                    }
                } else { feedback = "file_failed" }
            }
        }
    }

    func open(onRevision: @escaping (String) -> Void) {
        guard !opened else { return }
        opened = true
        reload(onRevision: onRevision)
    }

    func reload(onRevision: @escaping (String) -> Void) {
        let engine = engine
        perform {
            if self.catalog == nil {
                self.catalog = try await Task.detached { try engine.catalog() }.value
            }
            let pending = self.hasPendingEdits || self.profileDraftStaged
            self.canWrite = false
            let new = try await Task.detached { try engine.state() }.value
            if !pending { self.document = new.json }
            if pending && new.valid && new.revision != self.draft?.revision {
                self.needsReview = true
                self.feedback = "base_changed"
            }
            if !new.valid {
                self.feedback = "invalid_draft"
                self.needsReview = false
            }
            self.draft = new
            self.profileDraftStaged = false
            self.changes = nil
            self.canWrite = true
            onRevision(new.revision)
            self.backups = try await Task.detached { try engine.backups() }.value
        }
    }

    func edit(key: String, value: ConfigurationEngine.Value?) {
        let (engine, text) = (engine, document)
        perform {
            self.document = try await Task.detached { try engine.edit(text, key: key, value: value) }.value
            self.feedback = "edited"
        }
    }

    func preview() {
        guard let draft, draft.valid else { return }
        let (engine, text) = (engine, document)
        perform {
            self.changes = try await Task.detached { try engine.compare(base: draft.json, json: text) }.value
            self.needsReview = false
        }
    }

    func save(onRevision: @escaping (String) -> Void) {
        guard canWrite, !needsReview, let draft else { return }
        let (engine, text) = (engine, document)
        perform {
            let new = try await Task.detached { try engine.save(text, expected: draft.revision) }.value
            self.accept(new, onRevision: onRevision)
            self.feedback = "saved"
            self.backups = try await Task.detached { try engine.backups() }.value
        }
    }

    func backup() {
        guard canWrite, let draft, draft.exists, draft.valid else { return }
        let engine = engine
        perform {
            self.backups = try await Task.detached { try engine.backup(expected: draft.revision) }.value
            self.feedback = "backed_up"
        }
    }

    func restore(id: String, onRevision: @escaping (String) -> Void) {
        guard canWrite, let draft else { return }
        let engine = engine
        perform {
            let new = try await Task.detached { try engine.restore(id: id, expected: draft.revision) }.value
            self.accept(new, onRevision: onRevision)
            self.feedback = "restored"
            self.backups = try await Task.detached { try engine.backups() }.value
        }
    }

    func readFile(_ url: URL) {
        let engine = engine
        perform {
            self.document = try await Task.detached { try engine.parse(ConfigurationFiles.read(from: url)) }.value
            self.feedback = "imported"
        }
    }

    /// A selected profile's draft enters the existing editor. It stays pending until Save.
    func stageProfileDraft(_ json: String) -> Bool {
        guard !busy else { return false }
        document = json
        profileDraftStaged = draft == nil
        needsReview = false
        feedback = "imported"
        return true
    }

    func exportFile(_ url: URL) {
        let (engine, text) = (engine, document)
        perform {
            try await Task.detached { try ConfigurationFiles.write(engine.export(text), to: url) }.value
            self.feedback = "exported"
            self.integrations?.notify(.exportCompleted)
        }
    }

    private func accept(_ new: ConfigurationEngine.Draft, onRevision: (String) -> Void) {
        document = new.json
        draft = new
        needsReview = false
        onRevision(new.revision)
    }
}
