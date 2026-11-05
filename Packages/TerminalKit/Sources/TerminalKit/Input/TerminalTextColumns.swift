import Foundation
import TerminalCore

/// How many grid cells text takes when drawn inline (IME marked text, TE-REN-10): a wide character takes two cells,
/// every other character (grapheme cluster) one.
enum TerminalTextColumns {
    static func columns(of character: Character) -> Int {
        guard let first = character.unicodeScalars.first else {
            return UnicodeWidth.narrow
        }
        return UnicodeWidth.width(of: first) == UnicodeWidth.wide ? UnicodeWidth.wide : UnicodeWidth.narrow
    }

    static func columns(of text: some StringProtocol) -> Int {
        text.reduce(0) { $0 + columns(of: $1) }
    }
}
