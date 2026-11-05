import Foundation

/// The SGR parameters that recreate a style, for DECRQSS `m` (TE-SEQ-35). It starts with `0` and lists every
/// attribute that is on, so `CSI <report> m` after anything gives this style back:
/// - attributes 1 2 3 5 7 8 9 53; underline `4` (single) or `4:n` (double, curly, dotted, dashed);
/// - colours: indices 0–7 as 30–37 / 40–47, 8–15 as 90–97 / 100–107, others `38;5;n` / `48;5;n`, RGB `38;2;r;g;b`
///   / `48;2;r;g;b`; the underline colour `58;5;n` / `58;2;r;g;b`. Default colours add nothing.
extension TerminalStyle {
    var sgrReport: [UInt8] {
        var codes = [String(SGRCode.reset)]
        let attributeCodes: [(TerminalStyleAttributes, Int)] = [
            (.bold, SGRCode.bold), (.dim, SGRCode.dim), (.italic, SGRCode.italic), (.blink, SGRCode.slowBlink),
            (.inverse, SGRCode.inverse), (.hidden, SGRCode.hidden), (.strikethrough, SGRCode.strikethrough),
            (.overline, SGRCode.overline),
        ]
        for (attribute, code) in attributeCodes where attributes.contains(attribute) {
            codes.append(String(code))
        }
        switch underline {
        case .none: break
        case .single: codes.append(String(SGRCode.underline))
        default: codes.append("\(SGRCode.underline):\(underline.rawValue)")
        }
        codes += Self.colorCodes(
            foreground,
            basic: SGRCode.foregroundFirst,
            bright: SGRCode.brightForegroundFirst,
            extended: SGRCode.foregroundExtended
        )
        codes += Self.colorCodes(
            background,
            basic: SGRCode.backgroundFirst,
            bright: SGRCode.brightBackgroundFirst,
            extended: SGRCode.backgroundExtended
        )
        codes += Self.colorCodes(underlineColor, basic: nil, bright: nil, extended: SGRCode.underlineColorExtended)
        return Array(codes.joined(separator: ";").utf8)
    }

    /// The codes of one colour; `basic` / `bright` are the first codes of the 8-colour ranges (`nil`: extended only).
    private static func colorCodes(_ color: TerminalColor, basic: Int?, bright: Int?, extended: Int) -> [String] {
        let basicCount = SGRCode.foregroundLast - SGRCode.foregroundFirst + 1
        switch color {
        case .default:
            return []
        case let .indexed(index):
            let index = Int(index)
            if let basic, index < basicCount {
                return [String(basic + index)]
            }
            if let bright, index < SGRCode.brightIndexOffset + basicCount {
                return [String(bright + index - SGRCode.brightIndexOffset)]
            }
            return [String(extended), String(SGRCode.indexedKind), String(index)]
        case let .rgb(red, green, blue):
            return [String(extended), String(SGRCode.rgbKind), String(red), String(green), String(blue)]
        }
    }
}
