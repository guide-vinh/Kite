import CoreText
import TerminalCore

/// The four faces of the terminal font (TE-REN-02), each carrying the `TerminalKitDefaults.fallbackFontNames`
/// cascade. Made by `TerminalFontResolver.fontSet(name:size:logger:)`.
struct TerminalFontSet {
    let regular: CTFont
    let bold: CTFont
    let italic: CTFont
    let boldItalic: CTFont

    /// The face for a style: bold uses the bold face (never a brighter colour), italic the italic one.
    func face(for attributes: TerminalStyleAttributes) -> TerminalFontFace {
        switch (attributes.contains(.bold), attributes.contains(.italic)) {
        case (false, false): .regular
        case (true, false): .bold
        case (false, true): .italic
        case (true, true): .boldItalic
        }
    }

    func font(for face: TerminalFontFace) -> CTFont {
        switch face {
        case .regular: regular
        case .bold: bold
        case .italic: italic
        case .boldItalic: boldItalic
        }
    }
}
