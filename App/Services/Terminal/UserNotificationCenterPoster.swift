import CoreKit
import UserNotifications

/// `LocalNotificationPosting` over `UNUserNotificationCenter` (step 50 W4): local notifications only, no network.
/// Becomes the centre's delegate at once, so a click that launches or activates Kite reaches the response handler.
/// While Kite is active a notification still shows as a banner (a tab the user cannot see asked for them). The
/// system's default sound only; no badge (the Dock badge is `AppKitDockBadge`'s).
@MainActor
final class UserNotificationCenterPoster: NSObject, LocalNotificationPosting {
    private let center: UNUserNotificationCenter
    private var handler: (@MainActor ([String: String]) -> Void)?

    override init() {
        center = UNUserNotificationCenter.current()
        super.init()
        center.delegate = self
    }

    func authorizationStatus() async -> LocalNotificationAuthorization {
        switch await center.notificationSettings().authorizationStatus {
        case .notDetermined: .notDetermined
        case .authorized, .provisional, .ephemeral: .authorized
        case .denied: .denied
        @unknown default: .denied
        }
    }

    func requestAuthorization() async throws(LocalNotificationError) -> LocalNotificationAuthorization {
        do {
            _ = try await center.requestAuthorization(options: [.alert, .sound])
        } catch {
            throw .authorizationFailed
        }
        return await authorizationStatus()
    }

    func post(_ request: LocalNotificationRequest) async throws(LocalNotificationError) {
        let content = UNMutableNotificationContent()
        content.title = request.title
        content.subtitle = request.subtitle ?? ""
        content.body = request.body
        content.sound = .default
        content.threadIdentifier = request.identifier
        content.userInfo = request.userInfo
        do {
            try await center.add(UNNotificationRequest(identifier: request.identifier, content: content, trigger: nil))
        } catch {
            throw .postFailed
        }
    }

    func removeNotifications(identifiers: [String]) {
        center.removeDeliveredNotifications(withIdentifiers: identifiers)
        center.removePendingNotificationRequests(withIdentifiers: identifiers)
    }

    func setResponseHandler(_ handler: @escaping @MainActor ([String: String]) -> Void) {
        self.handler = handler
    }

    fileprivate func handle(_ userInfo: [String: String]) {
        handler?(userInfo)
    }

    /// Only the string pairs of `userInfo` (Kite puts nothing else there).
    fileprivate nonisolated static func strings(_ userInfo: [AnyHashable: Any]) -> [String: String] {
        var strings: [String: String] = [:]
        for case let (key as String, value as String) in userInfo {
            strings[key] = value
        }
        return strings
    }
}

extension UserNotificationCenterPoster: UNUserNotificationCenterDelegate {
    nonisolated func userNotificationCenter(
        _: UNUserNotificationCenter, didReceive response: UNNotificationResponse
    ) async {
        let userInfo = Self.strings(response.notification.request.content.userInfo)
        await handle(userInfo)
    }

    nonisolated func userNotificationCenter(
        _: UNUserNotificationCenter, willPresent _: UNNotification
    ) async -> UNNotificationPresentationOptions {
        [.banner, .list, .sound]
    }
}
