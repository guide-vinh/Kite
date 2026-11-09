import Foundation

/// The one locale variable a child process needs for UTF-8: `LANG=ll_RR.UTF-8` when macOS has that locale, otherwise
/// `LC_CTYPE=UTF-8`. Shared by the login-shell capture (ProcessKit) and the terminal environment (TerminalKit), so the
/// rule has one copy. macOS has no `vi` locale at all, and a `LANG` it lacks leaves a shell in US-ASCII.
public struct UTF8LocaleVariable: Sendable, Equatable {
    public static let langKey = "LANG"
    public static let characterTypeKey = "LC_CTYPE"
    /// Valid on macOS for `LC_CTYPE` only, which is the only category it is used for.
    public static let fallback = Self(key: characterTypeKey, value: "UTF-8")

    /// Between language and region (`en_US`).
    private static let separator = "_"
    /// Appended to the name (`en_US.UTF-8`).
    private static let encodingSuffix = ".UTF-8"
    /// ISO 3166-1 alpha-2 country codes have exactly this many letters.
    private static let countryCodeLength = 2

    public let key: String
    public let value: String

    public init(key: String, value: String) {
        self.key = key
        self.value = value
    }

    /// `LANG` for `locale` when its name is well formed and installed, else `fallback`.
    public static func resolve(for locale: Locale, availability: POSIXLocaleAvailability) -> Self {
        guard let name = posixName(for: locale), availability.isInstalled(name) else {
            return fallback
        }
        return Self(key: langKey, value: name)
    }

    /// `ll_RR.UTF-8`, or `nil` when the locale has no language or no two-letter country region
    /// (e.g. `en_001` "World" is not a POSIX locale name). Never invents a region.
    private static func posixName(for locale: Locale) -> String? {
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
