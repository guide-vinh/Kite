import Foundation

/// A failure of the system's local notification centre.
public enum LocalNotificationError: Error, LocalizedError, Equatable {
    /// macOS could not ask for permission.
    case authorizationFailed
    /// macOS refused to show the notification.
    case postFailed

    public var errorDescription: String? {
        switch self {
        case .authorizationFailed:
            String(
                localized: "Kite could not ask macOS for permission to show notifications.",
                table: "NotificationErrors", bundle: .module
            )
        case .postFailed:
            String(localized: "macOS did not show the notification.", table: "NotificationErrors", bundle: .module)
        }
    }
}
