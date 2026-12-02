import Foundation

/// Terminal cell width of a Unicode scalar (ADR 0031 D4): 0 for nonspacing/enclosing marks and format characters,
/// 2 for East Asian Wide/Fullwidth and default-emoji-presentation characters, 1 for everything else (ambiguous
/// included). Data: `UnicodeWidthTable`, generated from Unicode 15.0.0 by `scripts/generate-unicode-width.py`.
/// A text-default emoji followed by VS16 takes 2 cells (`isNarrowEmoji`, applied by the print path, FR-TERM-50).
public enum UnicodeWidth {
    /// Width of a combining mark, ZWJ, variation selector or other format character.
    public static let zero = 0
    /// Width of most characters.
    public static let narrow = 1
    /// Width of a wide character (two cells).
    public static let wide = 2

    private static let asciiPrintableFirst: UInt32 = 0x20
    private static let asciiPrintableLast: UInt32 = 0x7E
    /// Table entries per range (first, last).
    private static let pairStride = 2

    /// 0, 1 or 2.
    public static func width(of scalar: Unicode.Scalar) -> Int {
        let value = scalar.value
        if isPrintableASCII(value) {
            return narrow
        }
        if value < UnicodeWidthBlocks.planeEnd {
            let blockWidth = UnicodeWidthBlocks.widths[Int(value >> UnicodeWidthBlocks.blockShift)]
            if blockWidth != UnicodeWidthBlocks.mixed {
                return Int(blockWidth)
            }
        }
        return tableWidth(of: value)
    }

    /// The width of `value` from the tables alone (`width(of:)` without the block summary).
    static func tableWidth(of value: UInt32) -> Int {
        if contains(value, in: UnicodeWidthTable.zeroWidth) {
            return zero
        }
        if contains(value, in: UnicodeWidthTable.doubleWidth) {
            return wide
        }
        return narrow
    }

    /// U+FE0F VARIATION SELECTOR-16 (emoji presentation).
    public static let emojiPresentationSelector: Unicode.Scalar = "\u{FE0F}"

    /// True for a one-cell scalar with the Emoji property (text presentation by default, such as `☑` U+2611,
    /// `⚠` U+26A0, `⏺` U+23FA): VS16 after it asks for emoji presentation, 2 cells wide (FR-TERM-50).
    public static func isNarrowEmoji(_ scalar: Unicode.Scalar) -> Bool {
        contains(scalar.value, in: UnicodeWidthTable.narrowEmoji)
    }

    /// True for an emoji modifier (skin tone, U+1F3FB–U+1F3FF, `Emoji_Modifier`).
    public static func isEmojiModifier(_ scalar: Unicode.Scalar) -> Bool {
        contains(scalar.value, in: UnicodeWidthTable.emojiModifier)
    }

    /// True for an emoji a skin tone joins (`Emoji_Modifier_Base`, such as `👍` U+1F44D or `☝` U+261D).
    public static func isEmojiModifierBase(_ scalar: Unicode.Scalar) -> Bool {
        contains(scalar.value, in: UnicodeWidthTable.emojiModifierBase)
    }

    /// The regional indicator symbols U+1F1E6–U+1F1FF; two in a row make a flag.
    private static let regionalIndicators: ClosedRange<UInt32> = 0x1F1E6 ... 0x1F1FF

    /// No scalar below this is a skin tone or a regional indicator, so none can join an emoji cluster
    /// (`TerminalScreen.printScalar` skips both lookups for it, RESTOREPERF).
    static let emojiClusterFloor: UInt32 = min(
        regionalIndicators.lowerBound, UnicodeWidthTable.emojiModifier.first ?? regionalIndicators.lowerBound
    )

    /// True for a regional indicator symbol (U+1F1E6–U+1F1FF).
    public static func isRegionalIndicator(_ scalar: Unicode.Scalar) -> Bool {
        // Plain comparisons: `ClosedRange.contains` is a generic call in debug builds, paid per non-ASCII scalar.
        let value = scalar.value
        return value >= regionalIndicators.lowerBound && value <= regionalIndicators.upperBound
    }

    /// True for U+0020–U+007E, which are always one column wide.
    static func isPrintableASCII(_ value: UInt32) -> Bool {
        value >= asciiPrintableFirst && value <= asciiPrintableLast
    }

    /// Binary search over first/last pairs (`[first0, last0, first1, last1, …]`, sorted, non-overlapping).
    /// Searches an unsafe buffer with the stride in a local: in debug builds every array subscript and static
    /// constant access is a call, and this runs for every non-ASCII scalar.
    static func contains(_ value: UInt32, in pairs: ContiguousArray<UInt32>) -> Bool {
        pairs.withUnsafeBufferPointer { buffer in
            let stride = pairStride
            // Outside the first and last range: no search (the skin tones and most other small tables).
            guard let lowest = buffer.first, let highest = buffer.last, value >= lowest, value <= highest else {
                return false
            }
            var low = 0
            var high = buffer.count / stride - 1
            while low <= high {
                let middle = (low + high) / 2
                let first = middle * stride
                if value < buffer[first] {
                    high = middle - 1
                } else if value > buffer[first + 1] {
                    low = middle + 1
                } else {
                    return true
                }
            }
            return false
        }
    }
}
