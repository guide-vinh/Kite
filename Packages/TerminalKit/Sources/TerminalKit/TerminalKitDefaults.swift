import CoreGraphics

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
    /// a font that is not installed is skipped. STIX Two Math draws only `cellFittedScalars` (`⎾ ⎿`), scaled to the
    /// cell (`TerminalCellFittedFallback`). Menlo, a monospaced font, draws the dingbats and shapes Claude Code
    /// prints (`✻ ✳ ✶ ✢ ✽ ●`) inside one cell in every face (FR-TERM-51; Zapf Dingbats' and Apple Symbols' are 1–2
    /// points wider than the cell). Apple Symbols draws the other technical symbols, Zapf Dingbats the rest.
    static let fallbackFontNames = [cellFittedFontName, monospacedSymbolFontName, "AppleSymbols", "ZapfDingbatsITC"]
    /// The monospaced fallback for symbols (FR-TERM-51).
    static let monospacedSymbolFontName = "Menlo-Regular"
    /// The fallback font restricted to `cellFittedScalars` and scaled so they reach the top of the cell: its `⎿` is
    /// a full-height corner, where Apple Symbols' stops at the cap height (TE-REN-02, step 43).
    static let cellFittedFontName = "STIXTwoMath-Regular"
    /// `⎾` (U+23BE) and `⎿` (U+23BF, Claude Code's tool-result marker), drawn by `cellFittedFontName`.
    static let cellFittedScalars = "\u{23BE}\u{23BF}"
    /// The glyph whose advance is the cell width in SwiftTerm (`computeFontDimensions`).
    static let cellWidthGlyphName = "W"
    /// Points by which SwiftTerm's cell width may differ from the width snapped to the window's scale before the
    /// view re-measures it (`KiteTerminalView.fitCellsToBackingScale`); only absorbs floating-point division error.
    static let cellWidthTolerance: CGFloat = 0.001
}
