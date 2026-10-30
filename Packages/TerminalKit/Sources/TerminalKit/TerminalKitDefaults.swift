/// Named values TerminalKit puts into the child environment and argv (CLAUDE.md §4: no inline literals).
enum TerminalKitDefaults {
    /// `TERM` advertised to programs in the terminal.
    static let termName = "xterm-256color"
    /// `COLORTERM` advertised to programs in the terminal (24-bit colour support).
    static let colorTerm = "truecolor"
    /// Appended to `ll_RR` when `LANG` is derived from the locale.
    static let localeEncodingSuffix = ".UTF-8"
    /// `LC_CTYPE` used when the locale has no region and neither `LANG` nor `LC_CTYPE` is set.
    static let fallbackCharacterType = "UTF-8"
    /// Separator between language and region in a POSIX locale name (`ll_RR`).
    static let localeSeparator = "_"
    /// Length of an ISO 3166-1 alpha-2 country code, the only region form used in `LANG`.
    static let countryCodeLength = 2
    /// argv[0] prefix that makes a shell act as a login shell (the `login(1)` convention).
    static let loginShellArgv0Prefix = "-"
    /// Separator in SwiftTerm's `["KEY=value"]` environment format.
    static let environmentAssignment = "="
    /// PostScript names of the fonts tried, in order, for characters the terminal font lacks. Looked up at runtime;
    /// a font that is not installed is skipped. Apple Symbols draws `⎿` (U+23BF), Zapf Dingbats `✻` (U+273B).
    static let fallbackFontNames = ["AppleSymbols", "ZapfDingbatsITC"]
}
