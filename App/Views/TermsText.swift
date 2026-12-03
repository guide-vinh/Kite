import Foundation

/// The Terms & Conditions' texts (TERMS), from the Terms string table; the same content as TERMS.md at the repository
/// root. Pure; `bundle` selects the table (a language's `.lproj` in tests and renders).
enum TermsText {
    private static let table = "Terms"
    /// The terms' numbered paragraphs, in order.
    private static let itemKeys: [String.LocalizationValue] = [
        "terms.item.license", "terms.item.responsibility", "terms.item.thirdParty", "terms.item.privacy",
        "terms.item.liability", "terms.item.changes",
    ]

    /// "Terms & Conditions".
    static func title(bundle: Bundle = .main, locale: Locale = .current) -> String {
        text("terms.title", bundle: bundle, locale: locale)
    }

    /// The launch dialog's line under the title: read and accept to use Kite.
    static func launchIntro(bundle: Bundle = .main, locale: Locale = .current) -> String {
        text("terms.intro.launch", bundle: bundle, locale: locale)
    }

    /// The read-only window's line under the title: the terms the user accepted.
    static func readOnlyIntro(bundle: Bundle = .main, locale: Locale = .current) -> String {
        text("terms.intro.readOnly", bundle: bundle, locale: locale)
    }

    /// The terms themselves, in order.
    static func items(bundle: Bundle = .main, locale: Locale = .current) -> [String] {
        itemKeys.map { text($0, bundle: bundle, locale: locale) }
    }

    static func accept(bundle: Bundle = .main, locale: Locale = .current) -> String {
        text("terms.accept", bundle: bundle, locale: locale)
    }

    static func quit(bundle: Bundle = .main, locale: Locale = .current) -> String {
        text("terms.quit", bundle: bundle, locale: locale)
    }

    static func close(bundle: Bundle = .main, locale: Locale = .current) -> String {
        text("terms.close", bundle: bundle, locale: locale)
    }

    private static func text(_ key: String.LocalizationValue, bundle: Bundle, locale: Locale) -> String {
        String(localized: key, table: table, bundle: bundle, locale: locale)
    }
}
