/// One entry of the Settings terminal font picker: the system monospaced font (`fontName == nil`) or a family.
struct TerminalFontOption: Hashable, Sendable, Identifiable {
    /// The value stored in `terminal.fontName`; `nil` is the system monospaced font.
    let fontName: String?
    /// The family name shown in the picker; `nil` for the system monospaced font (its label is localized).
    let familyName: String?

    var id: String? {
        fontName
    }

    /// The system monospaced font (stored as `nil`).
    static let systemMonospaced = TerminalFontOption(fontName: nil, familyName: nil)

    /// The options the picker lists: the system monospaced font first, then `families`. A stored font that is not in
    /// `families` (uninstalled, or not monospaced) is kept as its own entry, so the picker always shows the selection.
    static func options(families: [TerminalFontFamily], storedFontName: String?) -> [TerminalFontOption] {
        var options = [systemMonospaced] + families.map {
            TerminalFontOption(fontName: $0.fontName, familyName: $0.familyName)
        }
        if let storedFontName, !options.contains(where: { $0.fontName == storedFontName }) {
            options.append(TerminalFontOption(fontName: storedFontName, familyName: storedFontName))
        }
        return options
    }
}
