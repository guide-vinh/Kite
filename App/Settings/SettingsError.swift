import CoreKit
import Foundation

/// Why a setting could not be read or saved. Shown in the error banner (through `SettingsErrorCenter`); the key
/// name is included so the user can tell which setting is affected, never the value.
enum SettingsError: Error, LocaleMessageError, Equatable, Sendable {
    /// The value stored under `key` could not be decoded; the key's default is used instead.
    case unreadable(key: String)
    /// A new value for `key` could not be encoded, so it was not saved; it applies only until the app quits.
    case notSaved(key: String)

    /// The string table of these messages (`App/Resources/SettingsErrors.xcstrings`).
    static let table = "SettingsErrors"

    var errorDescription: String? {
        message(bundle: .main, locale: .current)
    }

    /// The message in `locale`'s language (the banner's `\.locale`).
    func message(locale: Locale) -> String {
        message(bundle: LocalizedBundle.bundle(for: locale), locale: locale)
    }

    private func message(bundle: Bundle, locale: Locale) -> String {
        switch self {
        case let .unreadable(key):
            String(
                localized: "settings.error.unreadable",
                defaultValue: "A saved setting (“\(key)”) could not be read, so its default value is used.",
                table: Self.table, bundle: bundle, locale: locale
            )
        case let .notSaved(key):
            String(
                localized: "settings.error.notSaved",
                defaultValue: "A setting (“\(key)”) could not be saved. The change applies only until you quit.",
                table: Self.table, bundle: bundle, locale: locale
            )
        }
    }
}
