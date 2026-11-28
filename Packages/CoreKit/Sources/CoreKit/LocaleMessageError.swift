import Foundation

/// An error whose readable message can be built in a given language. A view model keeps the typed error and the view
/// resolves it with its `\.locale` (`message(locale:)`), so a Vietnamese view in an English process shows Vietnamese
/// (RV-REL3). `errorDescription` stays the message in the process's language, for logs and Foundation.
public protocol LocaleMessageError: LocalizedError {
    /// The readable message in `locale`'s language; the process's language when the error's tables have none.
    func message(locale: Locale) -> String
}
