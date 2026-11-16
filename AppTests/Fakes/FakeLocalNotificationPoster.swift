import CoreKit
import Foundation

/// Scripted `LocalNotificationPosting`: a permission answer, an optional failure, and every post, removal and
/// request recorded. `simulateClick` plays the user clicking a notification.
@MainActor
final class FakeLocalNotificationPoster: LocalNotificationPosting {
    var status: LocalNotificationAuthorization
    /// What macOS answers when asked (`requestAuthorization`); the status becomes it.
    var answer: LocalNotificationAuthorization = .authorized
    var requestError: LocalNotificationError?
    var postError: LocalNotificationError?
    private(set) var requestCount = 0
    private(set) var posted: [LocalNotificationRequest] = []
    private(set) var removed: [String] = []
    private var handler: (@MainActor ([String: String]) -> Void)?

    init(status: LocalNotificationAuthorization = .authorized) {
        self.status = status
    }

    func authorizationStatus() async -> LocalNotificationAuthorization {
        status
    }

    func requestAuthorization() async throws(LocalNotificationError) -> LocalNotificationAuthorization {
        requestCount += 1
        if let requestError {
            throw requestError
        }
        if status == .notDetermined {
            status = answer
        }
        return status
    }

    func post(_ request: LocalNotificationRequest) async throws(LocalNotificationError) {
        if let postError {
            throw postError
        }
        posted.append(request)
    }

    func removeNotifications(identifiers: [String]) {
        removed += identifiers
    }

    func setResponseHandler(_ handler: @escaping @MainActor ([String: String]) -> Void) {
        self.handler = handler
    }

    func simulateClick(_ userInfo: [String: String]) {
        handler?(userInfo)
    }
}
