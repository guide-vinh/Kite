import CoreKit
import Foundation

/// Why Reopen Closed Tab brought nothing back (REOPENTAB), shown in the window's banner. The entry is dropped.
enum ReopenClosedTabError: Error, LocaleMessageError, Equatable {
    /// The closed tab's file is gone (deleted, moved or renamed outside Kite).
    case fileMissing(name: String)

    var errorDescription: String? {
        message(locale: .current)
    }

    func message(locale: Locale) -> String {
        let bundle = LocalizedBundle.bundle(for: locale)
        switch self {
        case let .fileMissing(name):
            return String(
                localized: "reopenClosedTab.error.fileMissing \(name)", table: "Workspace", bundle: bundle,
                locale: locale
            )
        }
    }
}
