import Foundation

/// A failure of the system's local notification centre.
public enum LocalNotificationError: Error, LocaleMessageError, Equatable {
    /// macOS could not ask for permission.
    case authorizationFailed
    /// macOS refused to show the notification.
    case postFailed

    public var errorDescription: String? {
        message(bundle: .module, locale: .current)
    }

    /// The message in `locale`'s language, for a view that passes its `\.locale`.
    public func message(locale: Locale) -> String {
        message(bundle: CoreKitLanguageBundle.bundle(for: locale), locale: locale)
    }

    private func message(bundle: Bundle, locale: Locale) -> String {
        switch self {
        case .authorizationFailed:
            String(
                localized: "Kite could not ask macOS for permission to show notifications.",
                table: "NotificationErrors", bundle: bundle,
                locale: locale
            )
        case .postFailed:
            String(
                localized: "macOS did not show the notification.",
                table: "NotificationErrors", bundle: bundle, locale: locale
            )
        }
    }
}
