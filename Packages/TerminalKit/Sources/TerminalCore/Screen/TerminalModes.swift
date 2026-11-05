import Foundation

/// The ANSI and DEC modes the screen model implements, with their power-on values (xterm `ctlseqs`).
public struct TerminalModes: Sendable, Equatable {
    /// DECAWM (DEC private mode 7): autowrap at the last column.
    public var autowrap = true
    /// DECOM (DEC private mode 6): cursor addressing relative to and clamped to the scroll region.
    public var originMode = false
    /// DECTCEM (DEC private mode 25): the cursor is shown.
    public var cursorVisible = true
    /// IRM (ANSI mode 4): printing inserts instead of overwriting.
    public var insert = false
    /// LNM (ANSI mode 20): LF, VT and FF also return to column 1.
    public var lineFeedNewLine = false

    public init() {}
}
