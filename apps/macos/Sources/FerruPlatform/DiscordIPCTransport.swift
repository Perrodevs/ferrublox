import Darwin
import Foundation
import Security

enum DiscordIPCError: Error, Equatable {
    case unavailable, untrusted, invalidFrame, deadline, disconnected, rejected
}

struct DiscordIPCFrame {
    enum Opcode: UInt32 { case handshake, message, close, ping, pong }
    static let maxPayload = 64 * 1024
    let opcode: Opcode
    let payload: Data

    var data: Data {
        var data = Data()
        for value in [opcode.rawValue, UInt32(payload.count)] {
            var littleEndian = value.littleEndian
            Swift.withUnsafeBytes(of: &littleEndian) { data.append(contentsOf: $0) }
        }
        data.append(payload)
        return data
    }

    static func header(_ data: Data) throws -> (Opcode, Int) {
        guard data.count == 8 else { throw DiscordIPCError.invalidFrame }
        let (opcode, length) = data.withUnsafeBytes {
            ($0.loadUnaligned(as: UInt32.self).littleEndian,
             $0.loadUnaligned(fromByteOffset: 4, as: UInt32.self).littleEndian)
        }
        guard let opcode = Opcode(rawValue: opcode), length <= maxPayload else {
            throw DiscordIPCError.invalidFrame
        }
        return (opcode, Int(length))
    }
}

struct DiscordIPCEnvelope: Decodable {
    let cmd: String?
    let evt: String?
    let nonce: String?

    var isReady: Bool { cmd == "DISPATCH" && evt == "READY" }
    func acknowledges(_ request: String) -> Bool { cmd == "SET_ACTIVITY" && nonce == request && evt == nil }
}

private struct DiscordIPCHandshake: Encodable {
    let v = 1
    let clientID: String

    enum CodingKeys: String, CodingKey { case v; case clientID = "client_id" }
}

struct DiscordIPCActivityRequest: Encodable {
    struct Arguments: Encodable {
        let pid: pid_t
        let activity: DiscordPresencePayload?

        private enum CodingKeys: String, CodingKey { case pid, activity }

        func encode(to encoder: Encoder) throws {
            var fields = encoder.container(keyedBy: CodingKeys.self)
            try fields.encode(pid, forKey: .pid)
            try fields.encode(activity, forKey: .activity)
        }
    }

    let cmd = "SET_ACTIVITY"
    let args: Arguments
    let nonce: String
}

final class DiscordIPCTransport: DiscordPresenceTransport, @unchecked Sendable {
    private static let handshakeTimeout: UInt64 = 1_500_000_000
    private static let requestTimeout: UInt64 = 1_000_000_000
    private static let socketTimeout: UInt64 = 100_000_000
    private static let socketRequirement =
        #"identifier "com.hnc.Discord" and anchor apple generic and certificate 1[field.1.2.840.113635.100.6.2.6] and certificate leaf[field.1.2.840.113635.100.6.1.13] and certificate leaf[subject.OU] = "53Q6R32WPB""#

    // Socket state and blocking I/O belong exclusively to this serial queue.
    private let queue = DispatchQueue(label: "FerruBlox.Discord", qos: .utility)
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()
    private var socket: Int32 = -1

    deinit { if socket >= 0 { Darwin.close(socket) } }

    func connect(applicationID: String) async throws {
        try await perform {
            self.closeSocket()
            self.socket = try Self.openVerifiedSocket()
            do {
                let handshake = DiscordIPCHandshake(clientID: applicationID)
                _ = try self.exchange(.handshake, request: handshake, timeout: Self.handshakeTimeout) { $0.isReady }
            } catch {
                self.closeSocket()
                throw error
            }
        }
    }

    func setPresence(_ payload: DiscordPresencePayload?) async throws {
        try await perform {
            let nonce = UUID().uuidString
            let request = DiscordIPCActivityRequest(args: .init(pid: getpid(), activity: payload), nonce: nonce)
            _ = try self.exchange(.message, request: request, timeout: Self.requestTimeout) {
                $0.acknowledges(nonce)
            }
        }
    }

    func check() async throws {
        try await perform {
            let deadline = Self.deadline(after: Self.requestTimeout)
            // Drain queued commands and respond to keepalives without retaining account data.
            for _ in 0..<8 {
                guard try self.readable() else { return }
                _ = try self.receive(deadline: deadline)
            }
        }
    }

    func disconnect() async {
        await withCheckedContinuation { continuation in
            queue.async {
                self.closeSocket()
                continuation.resume()
            }
        }
    }

    private func perform(_ work: @escaping @Sendable () throws -> Void) async throws {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            queue.async {
                do {
                    try work()
                    continuation.resume()
                } catch {
                    continuation.resume(throwing: error)
                }
            }
        }
    }

    private func closeSocket() {
        if socket >= 0 {
            Darwin.close(socket)
            socket = -1
        }
    }

    private static func openVerifiedSocket() throws -> Int32 {
        let environment = ProcessInfo.processInfo.environment
        let bases = ["XDG_RUNTIME_DIR", "TMPDIR", "TMP", "TEMP"].compactMap { environment[$0] }
            + [NSTemporaryDirectory(), "/tmp"]
        var candidates = Set<String>()
        var untrusted = false
        let deadline = deadline(after: handshakeTimeout)
        for base in bases where base.hasPrefix("/") {
            for slot in 0..<10 {
                guard DispatchTime.now().uptimeNanoseconds < deadline else { throw DiscordIPCError.unavailable }
                let path = URL(fileURLWithPath: base, isDirectory: true)
                    .appendingPathComponent("discord-ipc-\(slot)").path
                guard candidates.insert(path).inserted else { continue }
                var info = stat()
                guard lstat(path, &info) == 0 else { continue }
                guard info.st_mode & S_IFMT == S_IFSOCK, info.st_uid == getuid() else {
                    untrusted = true
                    continue
                }
                guard let fd = openSocket(path, deadline: min(deadline, Self.deadline(after: socketTimeout))) else {
                    continue
                }
                if trustedPeer(fd) { return fd }
                Darwin.close(fd)
                untrusted = true
            }
        }
        throw untrusted ? DiscordIPCError.untrusted : DiscordIPCError.unavailable
    }

    private static func openSocket(_ path: String, deadline: UInt64) -> Int32? {
        var address = sockaddr_un()
        let pathBytes = path.utf8CString
        guard pathBytes.count <= MemoryLayout.size(ofValue: address.sun_path),
              let offset = MemoryLayout<sockaddr_un>.offset(of: \.sun_path)
        else { return nil }
        let length = offset + pathBytes.count
        address.sun_len = UInt8(length)
        address.sun_family = sa_family_t(AF_UNIX)
        Swift.withUnsafeMutableBytes(of: &address.sun_path) { destination in
            pathBytes.withUnsafeBytes { destination.copyMemory(from: $0) }
        }

        let fd = Darwin.socket(AF_UNIX, SOCK_STREAM, 0)
        guard fd >= 0 else { return nil }
        var success = false
        defer { if !success { Darwin.close(fd) } }
        var on: Int32 = 1
        guard fcntl(fd, F_SETFD, FD_CLOEXEC) != -1,
              fcntl(fd, F_SETFL, O_NONBLOCK) != -1,
              setsockopt(fd, SOL_SOCKET, SO_NOSIGPIPE, &on, socklen_t(MemoryLayout.size(ofValue: on))) == 0
        else { return nil }
        let result = withUnsafePointer(to: &address) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { Darwin.connect(fd, $0, socklen_t(length)) }
        }
        if result != 0 {
            guard errno == EINPROGRESS, (try? wait(fd, for: POLLOUT, until: deadline)) != nil else { return nil }
            var result: Int32 = 0
            var size = socklen_t(MemoryLayout.size(ofValue: result))
            guard getsockopt(fd, SOL_SOCKET, SO_ERROR, &result, &size) == 0, result == 0 else { return nil }
        }
        success = true
        return fd
    }

    private static func trustedPeer(_ fd: Int32) -> Bool {
        var user = uid_t()
        var group = gid_t()
        guard getpeereid(fd, &user, &group) == 0, user == getuid() else { return false }
        var audit = audit_token_t()
        let auditSize = socklen_t(MemoryLayout.size(ofValue: audit))
        var size = auditSize
        guard getsockopt(fd, SOL_LOCAL, LOCAL_PEERTOKEN, &audit, &size) == 0, size == auditSize else { return false }
        let data = Swift.withUnsafeBytes(of: &audit) { Data($0) }
        let attributes = [kSecGuestAttributeAudit as String: data] as CFDictionary
        var code: SecCode?
        var requirement: SecRequirement?
        guard SecCodeCopyGuestWithAttributes(nil, attributes, [], &code) == errSecSuccess,
              SecRequirementCreateWithString(socketRequirement as CFString, [], &requirement) == errSecSuccess,
              let code, let requirement
        else { return false }
        return SecCodeCheckValidity(code, [], requirement) == errSecSuccess
    }

    private func exchange(
        _ opcode: DiscordIPCFrame.Opcode,
        request: some Encodable,
        timeout: UInt64,
        accepts: (DiscordIPCEnvelope) -> Bool
    ) throws -> DiscordIPCEnvelope {
        let deadline = Self.deadline(after: timeout)
        try send(.init(opcode: opcode, payload: encoder.encode(request)), deadline: deadline)
        for _ in 0..<32 {
            guard let message = try receive(deadline: deadline) else { continue }
            if message.evt == "ERROR" { throw DiscordIPCError.rejected }
            if accepts(message) { return message }
        }
        throw DiscordIPCError.invalidFrame
    }

    private func receive(deadline: UInt64) throws -> DiscordIPCEnvelope? {
        let (opcode, length) = try DiscordIPCFrame.header(read(count: 8, deadline: deadline))
        let data = try read(count: length, deadline: deadline)
        switch opcode {
        case .close: throw DiscordIPCError.disconnected
        case .ping:
            try send(.init(opcode: .pong, payload: data), deadline: deadline)
            return nil
        case .message:
            guard let envelope = try? decoder.decode(DiscordIPCEnvelope.self, from: data) else {
                throw DiscordIPCError.invalidFrame
            }
            return envelope
        case .pong: return nil
        case .handshake: throw DiscordIPCError.invalidFrame
        }
    }

    private func readable() throws -> Bool {
        var descriptor = pollfd(fd: socket, events: Int16(POLLIN), revents: 0)
        let count = Darwin.poll(&descriptor, 1, 0)
        if count == 0 || (count == -1 && errno == EINTR) { return false }
        guard count > 0, descriptor.revents & Int16(POLLIN) != 0 else {
            throw DiscordIPCError.disconnected
        }
        return true
    }

    private func read(count: Int, deadline: UInt64) throws -> Data {
        var data = Data(count: count)
        try data.withUnsafeMutableBytes { (bytes: UnsafeMutableRawBufferPointer) in
            guard let base = bytes.baseAddress else { return }
            var offset = 0
            while offset < count {
                try Self.wait(socket, for: POLLIN, until: deadline)
                let received = Darwin.recv(socket, base.advanced(by: offset), count - offset, 0)
                if received < 0 && Self.shouldRetry(errno) { continue }
                guard received > 0 else { throw DiscordIPCError.disconnected }
                offset += received
            }
        }
        return data
    }

    private func send(_ frame: DiscordIPCFrame, deadline: UInt64) throws {
        let data = frame.data
        try data.withUnsafeBytes { (bytes: UnsafeRawBufferPointer) in
            guard let base = bytes.baseAddress else { return }
            var offset = 0
            while offset < data.count {
                try Self.wait(socket, for: POLLOUT, until: deadline)
                let sent = Darwin.send(socket, base.advanced(by: offset), data.count - offset, 0)
                if sent < 0 && Self.shouldRetry(errno) { continue }
                guard sent > 0 else { throw DiscordIPCError.disconnected }
                offset += sent
            }
        }
    }

    private static func shouldRetry(_ error: Int32) -> Bool { error == EINTR || error == EWOULDBLOCK }

    private static func deadline(after interval: UInt64) -> UInt64 { DispatchTime.now().uptimeNanoseconds + interval }

    private static func wait(_ fd: Int32, for event: Int32, until deadline: UInt64) throws {
        guard fd >= 0 else { throw DiscordIPCError.disconnected }
        while true {
            let now = DispatchTime.now().uptimeNanoseconds
            guard now < deadline else { throw DiscordIPCError.deadline }
            let milliseconds = Int32((deadline - now + 999_999) / 1_000_000)
            var descriptor = pollfd(fd: fd, events: Int16(event), revents: 0)
            let result = Darwin.poll(&descriptor, 1, milliseconds)
            if result == 0 || (result < 0 && errno == EINTR) { continue }
            guard result > 0, descriptor.revents & Int16(event) != 0 else {
                throw DiscordIPCError.disconnected
            }
            return
        }
    }
}
