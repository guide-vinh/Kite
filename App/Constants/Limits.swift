/// Every count and size limit used by the app.
enum Limits {
    /// Number of entries kept in the recent projects list; the oldest is dropped beyond this.
    static let maxRecentProjects = 10
    /// Number of hex digits of a commit id shown for a detached HEAD (git's default abbreviation).
    static let shortObjectIDLength = 7
    /// Lines the Get Info file name may wrap to before it is tail-truncated.
    static let detailTitleMaxLines = 2
    /// Real file icons kept per workspace (`FileIconStore`). Regular files are cached by type, so a few dozen entries
    /// cover most projects; the rest of the room is for packages, which are cached by path.
    static let fileIconCacheSize = 256
    /// Smallest terminal font size Settings accept, in points (smaller values are clamped to it).
    static let minTerminalFontSize: Double = 8
    /// Largest terminal font size Settings accept, in points (larger values are clamped to it).
    static let maxTerminalFontSize: Double = 36
    /// Step of the terminal font size stepper in Settings, in points.
    static let terminalFontSizeStep: Double = 0.5
    /// Theme preview cards per row in the Settings window's theme grid.
    static let themeGridColumns = 3
    /// Most decimals shown for the terminal font size in Settings (the stepper moves in half points).
    static let terminalFontSizeFractionDigits = 1
}
