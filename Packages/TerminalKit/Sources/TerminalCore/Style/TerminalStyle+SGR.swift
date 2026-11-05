import Foundation

/// SGR (`CSI … m`), TE-SEQ-22: the parameters apply left to right; an empty or missing parameter is 0 (reset);
/// a number not in the list is ignored and the rest still applies.
extension TerminalStyle {
    mutating func applySGR(_ parameters: [CSIParameter]) {
        guard !parameters.isEmpty else {
            self = .default
            return
        }
        var index = 0
        while index < parameters.count {
            let parameter = parameters[index]
            let code = parameter.value ?? SGRCode.reset
            switch code {
            case SGRCode.foregroundExtended, SGRCode.backgroundExtended, SGRCode.underlineColorExtended:
                index += applyExtendedColor(code: code, parameters, at: index)
            case SGRCode.underline:
                applyUnderline(parameter.subParameters)
            default:
                if !applyAttribute(code) {
                    applyBasicColor(code)
                }
            }
            index += 1
        }
    }

    /// 38, 48 or 58; returns the parameters taken after the code (semicolon form only).
    private mutating func applyExtendedColor(code: Int, _ parameters: [CSIParameter], at index: Int) -> Int {
        let color: TerminalColor?
        var taken = 0
        if parameters[index].subParameters.isEmpty {
            (color, taken) = SGRExtendedColor.semicolonForm(parameters, codeAt: index)
        } else {
            color = SGRExtendedColor.colonForm(parameters[index].subParameters)
        }
        guard let color else {
            return taken
        }
        switch code {
        case SGRCode.foregroundExtended: foreground = color
        case SGRCode.backgroundExtended: background = color
        default: underlineColor = color
        }
        return taken
    }

    /// `4` is a single underline; `4:n` with n 0–5 sets none/single/double/curly/dotted/dashed (an empty n is 0);
    /// any other n is ignored.
    private mutating func applyUnderline(_ subParameters: [Int?]) {
        guard let first = subParameters.first else {
            underline = .single
            return
        }
        let value = first ?? 0
        guard value >= 0, value <= Int(UInt8.max), let style = TerminalUnderlineStyle(rawValue: UInt8(value)) else {
            return
        }
        underline = style
    }

    /// Reset and the on/off attributes; false when `code` is none of them.
    private mutating func applyAttribute(_ code: Int) -> Bool {
        switch code {
        case SGRCode.reset: self = .default
        case SGRCode.bold: attributes.insert(.bold)
        case SGRCode.dim: attributes.insert(.dim)
        case SGRCode.italic: attributes.insert(.italic)
        case SGRCode.slowBlink, SGRCode.rapidBlink: attributes.insert(.blink)
        case SGRCode.inverse: attributes.insert(.inverse)
        case SGRCode.hidden: attributes.insert(.hidden)
        case SGRCode.strikethrough: attributes.insert(.strikethrough)
        case SGRCode.doubleUnderline: underline = .double
        case SGRCode.normalIntensity: attributes.subtract([.bold, .dim])
        case SGRCode.italicOff: attributes.remove(.italic)
        case SGRCode.underlineOff: underline = .none
        case SGRCode.blinkOff: attributes.remove(.blink)
        case SGRCode.inverseOff: attributes.remove(.inverse)
        case SGRCode.hiddenOff: attributes.remove(.hidden)
        case SGRCode.strikethroughOff: attributes.remove(.strikethrough)
        case SGRCode.overline: attributes.insert(.overline)
        case SGRCode.overlineOff: attributes.remove(.overline)
        case SGRCode.underlineColorDefault: underlineColor = .default
        default: return false
        }
        return true
    }

    /// 30–37, 39, 40–47, 49, 90–97, 100–107; anything else is ignored.
    private mutating func applyBasicColor(_ code: Int) {
        switch code {
        case SGRCode.foregroundFirst ... SGRCode.foregroundLast:
            foreground = .indexed(UInt8(code - SGRCode.foregroundFirst))
        case SGRCode.foregroundDefault:
            foreground = .default
        case SGRCode.backgroundFirst ... SGRCode.backgroundLast:
            background = .indexed(UInt8(code - SGRCode.backgroundFirst))
        case SGRCode.backgroundDefault:
            background = .default
        case SGRCode.brightForegroundFirst ... SGRCode.brightForegroundLast:
            foreground = .indexed(UInt8(code - SGRCode.brightForegroundFirst + SGRCode.brightIndexOffset))
        case SGRCode.brightBackgroundFirst ... SGRCode.brightBackgroundLast:
            background = .indexed(UInt8(code - SGRCode.brightBackgroundFirst + SGRCode.brightIndexOffset))
        default:
            break
        }
    }
}
