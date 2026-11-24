import Foundation

/// The restored tab's separator line (`Resources/Localizable.xcstrings`, English + Vietnamese; brief 49 Peer 5).
public enum TerminalRestoreStrings {
    static let separatorKey = "terminal.restore.separator"
    private static let separatorDefault = "Restored %@"

    /// Every key of the catalog this type uses (the localization test checks the catalog against it).
    static let keys = [separatorKey]

    /// "Restored <date, time>" in the language of `bundle` (TerminalKit's own, or one `.lproj` of it in tests), the
    /// date and time of the save formatted for `locale`.
    public static func separator(savedAt date: Date, locale: Locale, bundle: Bundle? = nil) -> String {
        let format = (bundle ?? .module)
            .localizedString(forKey: separatorKey, value: separatorDefault, table: "Localizable")
        let when = date.formatted(Date.FormatStyle(date: .abbreviated, time: .shortened).locale(locale))
        return String(format: format, locale: locale, when)
    }

    /// TerminalKit's strings in one language (`"en"`, `"vi"`), for renders that show both; `nil` if it is not built.
    public static func bundle(forLanguage language: String) -> Bundle? {
        Bundle.module.path(forResource: language, ofType: "lproj").flatMap(Bundle.init(path:))
    }
}
