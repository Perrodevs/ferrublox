import Darwin
import Foundation

enum DirectoryDescriptor {
    /// Foundation can retain macOS aliases such as /var. Use the physical path for descriptor walking.
    static func resolved(_ url: URL, allowMissing: Bool = false) -> URL? {
        guard url.isFileURL else { return nil }
        let candidate = url.standardizedFileURL
        if let path = realpath(candidate.path, nil) {
            defer { free(path) }
            return URL(fileURLWithPath: String(cString: path), isDirectory: true)
        }
        guard allowMissing, errno == ENOENT, candidate.path != "/",
              let parent = resolved(candidate.deletingLastPathComponent(), allowMissing: true) else { return nil }
        return parent.appendingPathComponent(candidate.lastPathComponent, isDirectory: true)
    }

    /// Open an already resolved absolute path, holding each parent while opening its child.
    /// Refuse any symlink introduced after the caller resolved and approved the path.
    static func open(at url: URL, create: Bool = false) -> Int32 {
        let components = url.pathComponents
        guard url.isFileURL, components.first == "/" else {
            errno = EINVAL
            return -1
        }

        let flags = O_RDONLY | O_DIRECTORY | O_CLOEXEC | O_NOFOLLOW
        var directory = Darwin.open("/", flags)
        guard directory >= 0 else { return -1 }
        for component in components.dropFirst() {
            guard component != ".", component != ".." else {
                close(directory)
                errno = EINVAL
                return -1
            }
            var child = openat(directory, component, flags)
            if child < 0, create, errno == ENOENT {
                if mkdirat(directory, component, 0o700) == 0 || errno == EEXIST {
                    child = openat(directory, component, flags)
                }
            }
            let status = errno
            close(directory)
            guard child >= 0 else {
                errno = status
                return -1
            }
            directory = child
        }
        return directory
    }
}
