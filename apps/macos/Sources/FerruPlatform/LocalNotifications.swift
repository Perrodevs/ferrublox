import Foundation
import UserNotifications

public enum NotificationAccess: String, Sendable {
    case unknown, notRequested, authorized, denied
}

public enum FerruNotification: String, Sendable {
    case launchError, recordingEnded, exportCompleted, playerUpdated, integrationError
}

public actor LocalNotifications {
    private let permission: @Sendable () async -> NotificationAccess
    private let request: @Sendable () async throws -> Bool
    private let publish: @Sendable (FerruNotification, String) async throws -> Void
    private var last: [FerruNotification: Date] = [:]

    public init() {
        permission = {
            let center = UNUserNotificationCenter.current()
            switch await center.notificationSettings().authorizationStatus {
            case .notDetermined: return .notRequested
            case .denied: return .denied
            case .authorized, .provisional, .ephemeral: return .authorized
            @unknown default: return .unknown
            }
        }
        request = { try await UNUserNotificationCenter.current().requestAuthorization(options: [.alert]) }
        publish = { event, message in
            let content = UNMutableNotificationContent()
            content.title = "FerruBlox"
            content.body = message
            let item = UNNotificationRequest(identifier: "ferrublox." + event.rawValue, content: content, trigger: nil)
            try await UNUserNotificationCenter.current().add(item)
        }
    }

    init(permission: @escaping @Sendable () async -> NotificationAccess,
         request: @escaping @Sendable () async throws -> Bool,
         publish: @escaping @Sendable (FerruNotification, String) async throws -> Void) {
        self.permission = permission
        self.request = request
        self.publish = publish
    }

    public func status() async -> NotificationAccess { await permission() }

    public func ask() async throws -> Bool { try await request() }

    @discardableResult
    public func send(_ event: FerruNotification, message: String, enabled: Bool, now: Date = Date()) async throws -> Bool {
        guard enabled, await permission() == .authorized else { return false }
        if let previous = last[event], now.timeIntervalSince(previous) < 30 { return false }
        last[event] = now
        do {
            try await publish(event, message)
            return true
        } catch {
            if last[event] == now { last[event] = nil }
            throw error
        }
    }
}
