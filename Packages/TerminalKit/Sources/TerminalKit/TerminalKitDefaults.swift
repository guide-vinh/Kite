/// Named values TerminalKit puts into the child environment and argv (CLAUDE.md §4: no inline literals).
enum TerminalKitDefaults {
    /// `TERM` advertised to programs in the terminal.
    static let termName = "xterm-256color"
    /// `COLORTERM` advertised to programs in the terminal (24-bit colour support).
    static let colorTerm = "truecolor"
    /// argv[0] prefix that makes a shell act as a login shell (the `login(1)` convention).
    static let loginShellArgv0Prefix = "-"
    /// Separator in SwiftTerm's `["KEY=value"]` environment format.
    static let environmentAssignment = "="
    /// The byte the Return key sends, which ends a line typed at the shell's prompt.
    static let returnKeyByte: UInt8 = 0x0D
    /// PostScript names of the fonts tried, in order, for characters the terminal font lacks. Looked up at runtime;
    /// a font that is not installed is skipped. Apple Symbols draws `⎿` (U+23BF), Zapf Dingbats `✻` (U+273B).
    static let fallbackFontNames = ["AppleSymbols", "ZapfDingbatsITC"]
}
