import Foundation

/// Reads the colour of SGR 38, 48 and 58 (xterm `ctlseqs` "SGR", ITU T.416), TE-SEQ-22.
///
/// - Semicolon form: `38;5;n` and `38;2;r;g;b` take the next parameters.
/// - Colon form: `38:5:n`, `38:2:r:g:b` (exactly three values after `2`), and `38:2:cs:r:g:b` / `38:2::r:g:b`
///   (four or more values: a colour-space id, ignored, then r, g, b; further values are ignored).
/// - An empty value is 0. A value above 255, an unknown kind or too few values gives no colour (the attribute is
///   ignored).
enum SGRExtendedColor {
    /// The colour of the semicolon form whose code is at `index`, and how many parameters after the code it takes:
    /// - no kind (the code is last): nothing taken;
    /// - kind 5 or 2: the kind and its 1 or 3 values; when fewer follow, the kind and all that follow;
    /// - another kind: the kind only.
    ///
    /// The parameters taken are taken even when the colour is invalid.
    static func semicolonForm(_ parameters: [CSIParameter], codeAt index: Int) -> (color: TerminalColor?, taken: Int) {
        let kindIndex = index + 1
        guard kindIndex < parameters.count else {
            return (nil, 0)
        }
        let valueCount: Int
        switch parameters[kindIndex].value ?? 0 {
        case SGRCode.indexedKind: valueCount = SGRCode.indexedValueCount
        case SGRCode.rgbKind: valueCount = SGRCode.rgbValueCount
        default: return (nil, 1)
        }
        let available = parameters.count - kindIndex - 1
        guard available >= valueCount else {
            return (nil, 1 + available)
        }
        // Read in place (no array of values per colour: this runs for every truecolor SGR).
        let first = kindIndex + 1
        let value = { (offset: Int) in parameters[first + offset].value ?? 0 }
        let color: TerminalColor? = if valueCount == SGRCode.indexedValueCount {
            channel(value(0)).map { .indexed($0) }
        } else {
            rgb(value(0), value(1), value(2))
        }
        return (color, 1 + valueCount)
    }

    /// The colour of the colon form: `subParameters` are the values after the code (kind first).
    static func colonForm(_ subParameters: [Int?]) -> TerminalColor? {
        guard let kind = subParameters.first else {
            return nil
        }
        var values = subParameters.dropFirst().map { $0 ?? 0 }
        if kind == SGRCode.rgbKind, values.count >= SGRCode.rgbWithColorSpaceValueCount {
            values = Array(values[1 ... SGRCode.rgbValueCount])
        }
        return color(kind: kind ?? 0, values: values)
    }

    /// `values` start with the colour's own values; extra values after them are ignored.
    private static func color(kind: Int, values: [Int]) -> TerminalColor? {
        switch kind {
        case SGRCode.indexedKind:
            guard let index = values.first.flatMap(channel) else {
                return nil
            }
            return .indexed(index)
        case SGRCode.rgbKind:
            guard values.count >= SGRCode.rgbValueCount else {
                return nil
            }
            return rgb(values[0], values[1], values[2])
        default:
            return nil
        }
    }

    /// The truecolor of three channel values, `nil` when one is above 255.
    private static func rgb(_ red: Int, _ green: Int, _ blue: Int) -> TerminalColor? {
        guard let red = channel(red), let green = channel(green), let blue = channel(blue) else {
            return nil
        }
        return .rgb(red: red, green: green, blue: blue)
    }

    /// `value` as a colour index or channel, `nil` when above 255.
    private static func channel(_ value: Int) -> UInt8? {
        value >= 0 && value <= SGRCode.maxColorValue ? UInt8(value) : nil
    }
}
