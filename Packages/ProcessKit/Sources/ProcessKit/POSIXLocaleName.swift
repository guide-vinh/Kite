import Foundation

/// Builds a POSIX locale name (`ll_RR.UTF-8`) for `LANG`. Same rule as TerminalKit's `posixLocaleName`;
/// duplicated because kits must not depend on each other (CLAUDE.md §2).
enum POSIXLocaleName {
    /// Between language and region (`en_US`).
    private static let separator = "_"
    /// Appended to the name (`en_US.UTF-8`).
    private static let encodingSuffix = ".UTF-8"
    /// ISO 3166-1 alpha-2 country codes have exactly this many letters.
    private static let countryCodeLength = 2

    /// `ll_RR.UTF-8`, or `nil` when the locale has no language or no two-letter country region
    /// (e.g. `en_001` "World" is not a POSIX locale name). Never invents a region.
    static func make(for locale: Locale) -> String? {
        guard let language = locale.language.languageCode?.identifier,
              let region = locale.region?.identifier, isCountryCode(region)
        else {
            return nil
        }
        return language + separator + region + encodingSuffix
    }

    /// Exactly two ASCII letters.
    private static func isCountryCode(_ region: String) -> Bool {
        region.count == countryCodeLength
            && region.unicodeScalars.allSatisfy { $0.isASCII && CharacterSet.letters.contains($0) }
    }
}
