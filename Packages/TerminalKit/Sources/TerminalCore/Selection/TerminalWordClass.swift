import Foundation

/// How a cell takes part in a double-click word (brief T11 A6).
enum TerminalWordClass: Sendable, Equatable {
    /// A Unicode letter or decimal digit (Vietnamese letters with diacritics included, precomposed or as base +
    /// marks), or one of `TerminalDefaults.wordCharacters`.
    case word
    /// White space (blank cells, wide tails read through their head).
    case blank
    /// Anything else (punctuation, symbols, emoji): selected one character at a time.
    case other

    /// The class of a cell holding `characters` (its first scalar decides).
    init(characters: [Unicode.Scalar]) {
        guard let scalar = characters.first else {
            self = .blank
            return
        }
        if scalar.properties.isWhitespace {
            self = .blank
        } else if Self.isWordScalar(scalar) {
            self = .word
        } else {
            self = .other
        }
    }

    private static func isWordScalar(_ scalar: Unicode.Scalar) -> Bool {
        switch scalar.properties.generalCategory {
        case .uppercaseLetter, .lowercaseLetter, .titlecaseLetter, .modifierLetter, .otherLetter, .decimalNumber:
            true
        default:
            TerminalDefaults.wordCharacters.unicodeScalars.contains(scalar)
        }
    }
}
