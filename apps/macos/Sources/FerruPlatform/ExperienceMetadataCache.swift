import Darwin
import Foundation

public actor ExperienceMetadataCache {
    private let support: URL
    private var loaded = false
    private var entries: [UInt64: ExperienceMetadata] = [:]
    private static let file = "metadata-v1.json"
    private static let limit = 72

    public init(support: URL) { self.support = support }

    public static var local: Self {
        .init(support: FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0])
    }

    public func values() -> [UInt64: ExperienceMetadata] {
        loadIfNeeded()
        return entries
    }

    public func keep(_ record: ExperienceMetadata) {
        loadIfNeeded()
        entries[record.place] = record
        let kept = entries.values.sorted { $0.fetchedAt > $1.fetchedAt }.prefix(Self.limit)
        entries = Dictionary(uniqueKeysWithValues: kept.map { ($0.place, $0) })
        let directory = openDirectory(create: true)
        guard directory >= 0 else { return }
        defer { close(directory) }
        guard let data = try? JSONEncoder().encode(Array(kept)) else { return }
        let temporary = ".metadata-" + UUID().uuidString
        let fd = openat(directory, temporary, O_WRONLY | O_CLOEXEC | O_CREAT | O_EXCL | O_NOFOLLOW, 0o600)
        guard fd >= 0 else { return }
        defer { unlinkat(directory, temporary, 0) }
        let handle = FileHandle(fileDescriptor: fd, closeOnDealloc: true)
        defer { try? handle.close() }
        do {
            try handle.write(contentsOf: data)
            try handle.synchronize()
            _ = renameat(directory, temporary, directory, Self.file)
        } catch {
            // Cache I/O is opportunistic. The current decoded value remains available in memory.
        }
    }

    private func loadIfNeeded() {
        guard !loaded else { return }
        loaded = true
        let directory = openDirectory(create: false)
        guard directory >= 0 else { return }
        defer { close(directory) }
        let fd = openat(directory, Self.file, O_RDONLY | O_CLOEXEC | O_NONBLOCK | O_NOFOLLOW)
        guard fd >= 0 else { return }
        let handle = FileHandle(fileDescriptor: fd, closeOnDealloc: true)
        defer { try? handle.close() }
        var info = stat()
        let limit = 128 * 1024
        guard fstat(fd, &info) == 0, info.st_mode & S_IFMT == S_IFREG, info.st_size <= limit,
              let data = try? handle.read(upToCount: limit + 1), data.count <= limit,
              let values = try? JSONDecoder().decode([ExperienceMetadata].self, from: data), values.count <= Self.limit else { return }
        for item in values where
            (1...UInt64(Int64.max)).contains(item.place) && (1...UInt64(Int64.max)).contains(item.universe) &&
            ExperienceMetadataService.label(item.name) == item.name &&
            item.creator.map({ ExperienceMetadataService.label($0) == $0 }) != false {
            entries[item.place] = item
        }
    }

    private func openDirectory(create: Bool) -> Int32 {
        guard support.isFileURL else { return -1 }
        let flags = O_RDONLY | O_DIRECTORY | O_CLOEXEC | O_NOFOLLOW
        let resolved = support.resolvingSymlinksInPath()
        guard !resolved.pathComponents.contains(where: { part in
            let name = part.lowercased()
            return name.hasSuffix(".app") || name == "roblox" || name.hasPrefix("com.roblox.")
        }) else { return -1 }
        let parent = open(resolved.path, flags)
        guard parent >= 0 else { return -1 }
        defer { close(parent) }
        let appName = "dev.posho.FerruBlox"
        if create { _ = mkdirat(parent, appName, 0o700) }
        let app = openat(parent, appName, flags)
        guard app >= 0 else { return -1 }
        defer { close(app) }
        if create { _ = mkdirat(app, "Metadata", 0o700) }
        return openat(app, "Metadata", flags)
    }
}
