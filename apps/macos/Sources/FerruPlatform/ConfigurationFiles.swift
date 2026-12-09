import Darwin
import Foundation

/// File operations on documents explicitly selected in the macOS picker.
public enum ConfigurationFiles {
    public enum Failure: Error { case invalidDocument, tooLarge, protectedDestination, existingFile, writeFailed }

    public static func read(from url: URL) throws -> String {
        let data = try readBytes(from: url, limit: ConfigurationEngine.maxDocumentBytes)
        guard let json = String(data: data, encoding: .utf8) else { throw Failure.invalidDocument }
        return json
    }

    static func readBytes(from url: URL, limit: Int) throws -> Data {
        guard url.isFileURL else { throw Failure.invalidDocument }
        let access = url.startAccessingSecurityScopedResource()
        defer { if access { url.stopAccessingSecurityScopedResource() } }

        let fd = open(url.path, O_RDONLY | O_CLOEXEC | O_NONBLOCK | O_NOFOLLOW)
        guard fd >= 0 else { throw Failure.invalidDocument }
        let file = FileHandle(fileDescriptor: fd, closeOnDealloc: true)
        defer { try? file.close() }
        var attributes = stat()
        guard fstat(fd, &attributes) == 0, attributes.st_mode & S_IFMT == S_IFREG else {
            throw Failure.invalidDocument
        }
        guard attributes.st_size <= limit else { throw Failure.tooLarge }
        let data = try file.read(upToCount: limit + 1) ?? Data()
        guard data.count <= limit else { throw Failure.tooLarge }
        return data
    }

    public static func write(_ json: String, to url: URL) throws {
        try write(Data(json.utf8), to: url, extensions: ["json"], byteLimit: ConfigurationEngine.maxDocumentBytes)
    }

    public static func writePerformanceExport(_ bytes: Data, to url: URL) throws {
        try write(bytes, to: url, extensions: ["json", "csv"], byteLimit: PerformanceArchive.byteLimit)
    }

    static func write(_ bytes: Data, to url: URL, extensions: Set<String>, byteLimit: Int) throws {
        let access = url.startAccessingSecurityScopedResource()
        defer { if access { url.stopAccessingSecurityScopedResource() } }

        let name = url.lastPathComponent
        guard url.isFileURL, extensions.contains(url.pathExtension.lowercased()),
              ![".", ".."].contains(name) else { throw Failure.protectedDestination }
        guard let parent = DirectoryDescriptor.resolved(url.deletingLastPathComponent()) else { throw Failure.writeFailed }
        guard !parent.pathComponents.contains(where: isProtected) else { throw Failure.protectedDestination }
        guard bytes.count <= byteLimit else { throw Failure.tooLarge }

        // The destination appears only after the temporary file has been written.
        // link(2) publishes without overwriting even if another writer races the save panel.
        let directory = DirectoryDescriptor.open(at: parent)
        guard directory >= 0 else { throw Failure.writeFailed }
        defer { close(directory) }
        let temporary = ".ferrublox-export-" + UUID().uuidString
        let fd = openat(directory, temporary, O_WRONLY | O_CREAT | O_EXCL | O_CLOEXEC, 0o600)
        guard fd >= 0 else { throw Failure.writeFailed }
        defer { unlinkat(directory, temporary, 0) }

        let handle = FileHandle(fileDescriptor: fd, closeOnDealloc: true)
        defer { try? handle.close() }
        try handle.write(contentsOf: bytes)
        try handle.synchronize()
        guard linkat(directory, temporary, directory, name, 0) == 0 else {
            throw errno == EEXIST ? Failure.existingFile : Failure.writeFailed
        }
    }
    private static func isProtected(_ component: String) -> Bool {
        let name = component.lowercased()
        return name.hasSuffix(".app") || name == "roblox" || name.hasPrefix("com.roblox.") || name == "dev.posho.ferrublox"
    }
}
