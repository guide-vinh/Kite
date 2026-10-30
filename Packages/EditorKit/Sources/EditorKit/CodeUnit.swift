/// Named UTF-16 code units and character classes used by the tokenizers.
///
/// Every unit ≥ 0x80 (accented letters, CJK, emoji halves, combining marks) counts as an identifier character,
/// so non-ASCII text never splits a token in the middle of a surrogate pair.
enum CodeUnit {
    static let tab = unit("\t")
    static let space = unit(" ")
    static let carriageReturn = unit("\r")
    static let lineFeed = unit("\n")
    static let quote = unit("\"")
    static let apostrophe = unit("'")
    static let backtick = unit("`")
    static let backslash = unit("\\")
    static let hash = unit("#")
    static let at = unit("@")
    static let dollar = unit("$")
    static let underscore = unit("_")
    static let dot = unit(".")
    static let colon = unit(":")
    static let comma = unit(",")
    static let minus = unit("-")
    static let plus = unit("+")
    static let star = unit("*")
    static let tilde = unit("~")
    static let greaterThan = unit(">")
    static let lessThan = unit("<")
    static let exclamation = unit("!")
    static let openParen = unit("(")
    static let closeParen = unit(")")
    static let openBracket = unit("[")
    static let closeBracket = unit("]")
    static let openBrace = unit("{")
    static let closeBrace = unit("}")
    static let digitZero = unit("0")
    static let digitNine = unit("9")
    static let lowerA = unit("a")
    static let lowerF = unit("f")
    static let lowerZ = unit("z")
    static let upperA = unit("A")
    static let upperF = unit("F")
    static let upperZ = unit("Z")
    static let lowerB = unit("b")
    static let lowerE = unit("e")
    static let lowerO = unit("o")
    static let lowerX = unit("x")
    static let upperE = unit("E")
    /// First code unit outside ASCII.
    static let firstNonASCII: UInt16 = 0x80

    /// Operators and brackets highlighted as punctuation.
    static let punctuation: Set<UInt16> = Set("{}[]()<>.,;:+-*/%=!&|^~?".utf16)

    static func unit(_ scalar: Unicode.Scalar) -> UInt16 {
        UInt16(UInt8(ascii: scalar))
    }

    static func isDigit(_ unit: UInt16) -> Bool {
        unit >= digitZero && unit <= digitNine
    }

    static func isHexDigit(_ unit: UInt16) -> Bool {
        isDigit(unit) || (unit >= lowerA && unit <= lowerF) || (unit >= upperA && unit <= upperF)
    }

    static func isUppercase(_ unit: UInt16) -> Bool {
        unit >= upperA && unit <= upperZ
    }

    static func isLetter(_ unit: UInt16) -> Bool {
        isUppercase(unit) || (unit >= lowerA && unit <= lowerZ)
    }

    static func isWhitespace(_ unit: UInt16) -> Bool {
        unit == space || unit == tab || unit == carriageReturn || unit == lineFeed
    }

    static func isIdentifierStart(_ unit: UInt16) -> Bool {
        isLetter(unit) || unit == underscore || unit >= firstNonASCII
    }

    static func isIdentifierPart(_ unit: UInt16) -> Bool {
        isIdentifierStart(unit) || isDigit(unit)
    }
}
