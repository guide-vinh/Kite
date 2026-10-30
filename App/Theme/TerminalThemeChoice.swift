/// The terminal palette the user chose: the app theme's own terminal palette, or the one of a specific theme.
///
/// Stored as a single JSON string: `"matchAppTheme"` or a `ThemeID` raw value. Any other stored string (e.g. a theme
/// that no longer exists) fails to decode, so the settings store falls back to
/// `AppSettings.terminalTheme.defaultValue`.
enum TerminalThemeChoice: Codable, Sendable, Hashable {
    case matchAppTheme
    case theme(ThemeID)

    /// The stored value of `.matchAppTheme` (no `ThemeID` raw value may equal it).
    static let matchAppThemeStorageValue = "matchAppTheme"

    /// Every choice, in the order the Settings picker lists them: "Match app theme", then each theme.
    static var allChoices: [TerminalThemeChoice] {
        [.matchAppTheme] + ThemeID.allCases.map(TerminalThemeChoice.theme)
    }

    /// The theme whose terminal palette is used when the app theme is `appTheme`.
    func resolved(appTheme: ThemeID) -> ThemeID {
        switch self {
        case .matchAppTheme: appTheme
        case let .theme(theme): theme
        }
    }

    /// The single string this choice is stored as.
    var storageValue: String {
        switch self {
        case .matchAppTheme: Self.matchAppThemeStorageValue
        case let .theme(theme): theme.rawValue
        }
    }

    init(from decoder: any Decoder) throws {
        let container = try decoder.singleValueContainer()
        let value = try container.decode(String.self)
        if value == Self.matchAppThemeStorageValue {
            self = .matchAppTheme
        } else if let theme = ThemeID(rawValue: value) {
            self = .theme(theme)
        } else {
            throw DecodingError.dataCorruptedError(
                in: container,
                debugDescription: "Unknown terminal theme choice"
            )
        }
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(storageValue)
    }
}
