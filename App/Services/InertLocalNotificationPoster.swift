import CoreKit

/// `LocalNotificationPosting` for the hosted test app (`AppEnvironment` under test): never asks macOS, never posts, so
/// no hosted test can show a permission question or a notification through the composition root.
@MainActor
final class InertLocalNotificationPoster: LocalNotificationPosting {
    func authorizationStatus() async -> LocalNotificationAuthorization {
        .notDetermined
    }

    func requestAuthorization() async throws(LocalNotificationError) -> LocalNotificationAuthorization {
        .notDetermined
    }

    func post(_: LocalNotificationRequest) async throws(LocalNotificationError) {}

    func removeNotifications(identifiers _: [String]) {}

    func setResponseHandler(_: @escaping @MainActor ([String: String]) -> Void) {}
}
