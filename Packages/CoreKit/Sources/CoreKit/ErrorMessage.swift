import Foundation

/// The readable message of any error in a view's language: `LocaleMessageError.message(locale:)` when the error
/// offers it, otherwise Foundation's `localizedDescription` (a system error, in the process's language).
public enum ErrorMessage {
    public static func text(_ error: any Error, locale: Locale) -> String {
        if let error = error as? any LocaleMessageError {
            return error.message(locale: locale)
        }
        return error.localizedDescription
    }
}
