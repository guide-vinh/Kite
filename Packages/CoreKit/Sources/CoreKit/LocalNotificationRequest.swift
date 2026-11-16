/// One local notification: shown by the system, never sent anywhere. A request with the identifier of one already
/// shown replaces it.
public struct LocalNotificationRequest: Sendable, Equatable {
    public let identifier: String
    public let title: String
    public let subtitle: String?
    public let body: String
    /// Handed back when the user clicks the notification (`LocalNotificationPosting.setResponseHandler`).
    public let userInfo: [String: String]

    public init(identifier: String, title: String, subtitle: String?, body: String, userInfo: [String: String]) {
        self.identifier = identifier
        self.title = title
        self.subtitle = subtitle
        self.body = body
        self.userInfo = userInfo
    }
}
