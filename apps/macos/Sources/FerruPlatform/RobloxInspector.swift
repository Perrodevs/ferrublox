import AppKit
import CFerruBlox
import Darwin
import Foundation
import Security

public enum RobloxSignature: String, Sendable {
    case official, validOtherPublisher, unsigned, invalid, unavailable
}

public struct RobloxInstallation: Sendable {
    public let url: URL
    public let name: String
    public let version: String
    public let build: String
    public let architectures: [String]
    public let signature: RobloxSignature
}

public struct RobloxReport: Sendable {
    public let installations: [RobloxInstallation]
    /// A signed official player is running as a regular GUI application.
    public let isRunning: Bool
    public let engineVersion: String
}

public struct RobloxInspector: Sendable {
    static let playerID = "com.roblox.RobloxPlayer"

    public static var engineVersion: String { String(cString: ferrublox_version()) }

    public init() {}

    /// Runs synchronous disk and signature checks. Call from a background task.
    public func inspect() -> RobloxReport {
        let running = NSRunningApplication.runningApplications(withBundleIdentifier: Self.playerID)
        let interactive = running.filter { !$0.isTerminated && $0.activationPolicy == .regular }
        let active = PlayerWorkspace.observations(interactive).contains { $0.isRegular && $0.session != nil }
        return inspect(candidates: Self.candidates(running: running), isRunning: active)
    }

    static func candidates(running: [NSRunningApplication]) -> [URL] {
        var candidates = NSWorkspace.shared.urlsForApplications(withBundleIdentifier: Self.playerID)
        let directories = FileManager.default.urls(for: .applicationDirectory, in: [.localDomainMask, .userDomainMask])
        candidates += directories.map { $0.appendingPathComponent("Roblox.app", isDirectory: true) }
        candidates += running.compactMap(\.bundleURL)
        return candidates
    }

    func inspect(candidates: [URL], isRunning: Bool) -> RobloxReport {
        var seen = Set<URL>()
        let installations = candidates.compactMap { candidate -> RobloxInstallation? in
            let url = candidate.standardizedFileURL.resolvingSymlinksInPath()
            guard seen.insert(url).inserted else { return nil }
            return Self.installation(at: url)
        }
        return RobloxReport(
            installations: installations,
            isRunning: isRunning,
            engineVersion: Self.engineVersion
        )
    }

    static func installation(at url: URL) -> RobloxInstallation? {
        // Read fresh metadata on every refresh, including in-place client updates.
        guard let info = readMetadata(at: url),
              info["CFBundleIdentifier"] as? String == playerID else { return nil }
        let executable = info["CFBundleExecutable"] as? String
        return RobloxInstallation(
            url: url,
            name: (info["CFBundleName"] as? String) ?? url.deletingPathExtension().lastPathComponent,
            version: (info["CFBundleShortVersionString"] as? String) ?? "—",
            build: (info["CFBundleVersion"] as? String) ?? "—",
            architectures: architectures(at: url, executable: executable),
            signature: signature(at: url)
        )
    }

    static func readMetadata(at url: URL) -> [String: Any]? {
        guard let bytes = boundedRead(in: url, relativePath: "Contents/Info.plist", limit: 1_048_577),
              bytes.count <= 1_048_576 else { return nil }
        return (try? PropertyListSerialization.propertyList(from: bytes, format: nil)) as? [String: Any]
    }

    private static func boundedRead(in root: URL, relativePath: String, limit: Int) -> Data? {
        let url = root.appendingPathComponent(relativePath).resolvingSymlinksInPath()
        guard url.path.hasPrefix(root.path + "/") else { return nil }
        let descriptor = open(url.path, O_RDONLY | O_CLOEXEC | O_NONBLOCK | O_NOFOLLOW)
        guard descriptor >= 0 else { return nil }
        let handle = FileHandle(fileDescriptor: descriptor, closeOnDealloc: true)
        defer { try? handle.close() }
        var attributes = stat()
        guard fstat(descriptor, &attributes) == 0, attributes.st_mode & S_IFMT == S_IFREG else { return nil }
        return try? handle.read(upToCount: limit)
    }

    private static func architectures(at bundle: URL, executable: String?) -> [String] {
        guard let executable, !executable.isEmpty, executable != ".", executable != "..",
              !executable.contains("/"),
              let header = boundedRead(in: bundle, relativePath: "Contents/MacOS/" + executable, limit: 65_536)
        else { return [] }
        let flags = header.withUnsafeBytes { buffer in
            ferrublox_architectures(buffer.bindMemory(to: UInt8.self).baseAddress, buffer.count)
        }
        var architectures: [String] = []
        if flags & 1 != 0 { architectures.append("arm64") }
        if flags & 2 != 0 { architectures.append("x86_64") }
        if flags & 4 != 0 { architectures.append("other") }
        return architectures
    }

    // The installed Developer ID release's designated requirement pins these identifiers.
    static let publisherRequirement = """
        identifier "com.roblox.RobloxPlayer" and anchor apple generic
        and certificate 1[field.1.2.840.113635.100.6.2.6] exists
        and certificate leaf[field.1.2.840.113635.100.6.1.13] exists
        and certificate leaf[subject.OU] = "2CFABCH843"
        """

    private static func signature(at url: URL) -> RobloxSignature {
        var code: SecStaticCode?
        guard SecStaticCodeCreateWithPath(url as CFURL, [], &code) == errSecSuccess, let code
        else { return .unavailable }
        var requirement: SecRequirement?
        guard SecRequirementCreateWithString(publisherRequirement as CFString, [], &requirement) == errSecSuccess,
              let requirement else { return .unavailable }
        let flags = SecCSFlags(rawValue: kSecCSCheckAllArchitectures | kSecCSCheckNestedCode | kSecCSStrictValidate)
        switch SecStaticCodeCheckValidity(code, flags, requirement) {
        case errSecSuccess: return .official
        case errSecCSUnsigned: return .unsigned
        case errSecCSReqFailed:
            return SecStaticCodeCheckValidity(code, flags, nil) == errSecSuccess ? .validOtherPublisher : .invalid
        case errSecIO, errSecCSStaticCodeNotFound: return .unavailable
        default: return .invalid
        }
    }
}
