/// One installed monospaced font family: its name as shown, and the font name stored in `terminal.fontName` (its
/// regular face).
struct TerminalFontFamily: Hashable, Sendable {
    /// The family name, e.g. "Menlo" (the font's own name, not translated).
    let familyName: String
    /// The PostScript name of the family's regular face, e.g. "Menlo-Regular".
    let fontName: String
}
