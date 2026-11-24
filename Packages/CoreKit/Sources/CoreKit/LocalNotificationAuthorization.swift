/// Whether macOS lets Kite post local notifications.
public enum LocalNotificationAuthorization: Sendable, Equatable {
    /// The user was never asked.
    case notDetermined
    /// The user said no (or turned them off in System Settings).
    case denied
    /// Allowed (also provisional or ephemeral).
    case authorized
}
