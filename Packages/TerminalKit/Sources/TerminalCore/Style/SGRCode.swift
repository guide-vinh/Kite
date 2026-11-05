import Foundation

/// SGR parameter values (ECMA-48 §8.3.117, xterm `ctlseqs` "SGR", ITU T.416 for 38/48/58), TE-SEQ-22.
enum SGRCode {
    static let reset = 0
    static let bold = 1
    static let dim = 2
    static let italic = 3
    static let underline = 4
    static let slowBlink = 5
    static let rapidBlink = 6
    static let inverse = 7
    static let hidden = 8
    static let strikethrough = 9
    static let doubleUnderline = 21
    static let normalIntensity = 22
    static let italicOff = 23
    static let underlineOff = 24
    static let blinkOff = 25
    static let inverseOff = 27
    static let hiddenOff = 28
    static let strikethroughOff = 29
    /// 30–37: foreground colours 0–7.
    static let foregroundFirst = 30
    static let foregroundLast = 37
    static let foregroundExtended = 38
    static let foregroundDefault = 39
    /// 40–47: background colours 0–7.
    static let backgroundFirst = 40
    static let backgroundLast = 47
    static let backgroundExtended = 48
    static let backgroundDefault = 49
    static let overline = 53
    static let overlineOff = 55
    static let underlineColorExtended = 58
    static let underlineColorDefault = 59
    /// 90–97: foreground colours 8–15.
    static let brightForegroundFirst = 90
    static let brightForegroundLast = 97
    /// 100–107: background colours 8–15.
    static let brightBackgroundFirst = 100
    static let brightBackgroundLast = 107
    /// Index added for the bright ranges (90–97 → 8–15).
    static let brightIndexOffset = 8

    /// Extended colour kind (second value of 38/48/58): 256-colour index.
    static let indexedKind = 5
    /// Extended colour kind: direct RGB.
    static let rgbKind = 2
    /// Values after kind 5: the index.
    static let indexedValueCount = 1
    /// Values after kind 2 in the semicolon form and the short colon form: red, green, blue.
    static let rgbValueCount = 3
    /// Values after kind 2 in the full colon form: colour-space id, red, green, blue.
    static let rgbWithColorSpaceValueCount = 4
    /// Largest valid colour index or channel value.
    static let maxColorValue = 255
}
