import Foundation

/// The T7 header tokens of `TerminalScreenSnapshot` (format in its doc comment). Each appears only when not at its
/// default, so every T4–T6 golden stays byte-identical.
extension TerminalScreenSnapshot {
    static func inputModeTokens(of screen: TerminalScreen) -> [String] {
        let modes = screen.modes
        var tokens: [String] = []
        let keys = [("DECCKM", modes.applicationCursorKeys), ("DECKPAM", modes.applicationKeypad)]
        if let list = setNames(keys) {
            tokens.append("keys=" + list)
        }
        if let mouse = mouseText(modes) {
            tokens.append("mouse=" + mouse)
        }
        let reports = [
            ("1004", modes.focusReporting), ("2004", modes.bracketedPaste), ("2026", modes.synchronizedOutput),
            ("2031", modes.colorSchemeReporting),
            ("no-1007", !modes.alternateScroll), ("DECSCNM", modes.reverseVideo),
        ]
        if let list = setNames(reports) {
            tokens.append("report=" + list)
        }
        if screen.cursorStyle != screen.configuration.defaultCursorStyle {
            tokens.append("cursor-style=" + cursorStyleText(screen.cursorStyle))
        }
        return tokens
    }

    /// The names whose flag is set, comma-separated; `nil` when none is.
    private static func setNames(_ named: [(String, Bool)]) -> String? {
        let set = named.filter(\.1).map(\.0)
        return set.isEmpty ? nil : set.joined(separator: ",")
    }

    private static func mouseText(_ modes: TerminalModes) -> String? {
        var parts: [String] = []
        switch modes.mouseTracking {
        case .off: break
        case .normal: parts.append(String(TerminalModeNumber.mouseNormal))
        case .buttonEvent: parts.append(String(TerminalModeNumber.mouseButtonEvent))
        case .anyEvent: parts.append(String(TerminalModeNumber.mouseAnyEvent))
        }
        if modes.mouseEncoding == .sgr {
            parts.append("sgr")
        }
        return parts.isEmpty ? nil : parts.joined(separator: ",")
    }

    private static func cursorStyleText(_ style: ScreenCursorStyle) -> String {
        let shape = switch style.shape {
        case .block: "block"
        case .underline: "underline"
        case .bar: "bar"
        }
        return shape + "-" + (style.blinking ? "blink" : "steady")
    }
}
