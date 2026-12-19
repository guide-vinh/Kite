import CoreKit
import Foundation

/// A file tree action that failed outside the file operation service (shown in the window's error banner).
enum FileActionError: Error, LocaleMessageError, Equatable {
    /// The system found no app to open the item, or the app could not open it.
    case openFailed(path: String)
    /// Undo of Move to Trash: an item was not put back because an item with its name is at its old place now.
    case putBackRefused(name: String)

    var errorDescription: String? {
        message(bundle: .main, locale: .current)
    }

    /// The message in `locale`'s language (the banner's `\.locale`).
    func message(locale: Locale) -> String {
        message(bundle: LocalizedBundle.bundle(for: locale), locale: locale)
    }

    private func message(bundle: Bundle, locale: Locale) -> String {
        switch self {
        case let .openFailed(path):
            String(localized: "fileAction.error.openFailed \(path)", table: "Workspace", bundle: bundle, locale: locale)
        case let .putBackRefused(name):
            String(
                localized: "fileAction.error.putBackRefused \(name)", table: "Workspace", bundle: bundle, locale: locale
            )
        }
    }
}
