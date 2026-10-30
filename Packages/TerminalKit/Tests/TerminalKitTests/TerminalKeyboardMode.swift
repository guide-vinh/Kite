/// Keyboard protocol states the terminal can be in while the user types.
///
/// `kittyFive` is what Claude Code 2.1.308 pushes (`CSI > 5 u`, found in its binary: `nsi=el(">5u")`,
/// legacy variant `rsi=el(">1u")`). `kittyThirtyOne` enables every progressive enhancement, including
/// report-all-keys + report-text.
enum TerminalKeyboardMode: String, CaseIterable, Sendable, CustomStringConvertible {
    case legacy
    case kittyOne
    case kittyFive
    case kittyThirtyOne

    /// The modes where printable text without Ctrl/Alt goes out as plain UTF-8.
    static let plainTextModes: [TerminalKeyboardMode] = [.legacy, .kittyOne, .kittyFive]

    var pushSequence: String? {
        switch self {
        case .legacy: nil
        case .kittyOne: "\u{1B}[>1u"
        case .kittyFive: "\u{1B}[>5u"
        case .kittyThirtyOne: "\u{1B}[>31u"
        }
    }

    var description: String {
        rawValue
    }
}
