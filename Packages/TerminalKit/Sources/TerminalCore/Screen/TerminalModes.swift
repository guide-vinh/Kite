import Foundation

/// The ANSI and DEC modes the screen model implements, with their power-on values (xterm `ctlseqs`).
///
/// RIS sets every mode back to these values. DECSTR (soft reset, VT510 table) resets DECTCEM, IRM, DECOM, DECAWM,
/// DECCKM and the keypad; it leaves LNM, DECSCNM and the xterm extension modes (mouse 1000–1006, 1004, 1007, 2004,
/// 2026, 2031) unchanged.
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
    /// DECCKM (DEC private mode 1): cursor keys send application sequences (`ESC O A`).
    public var applicationCursorKeys = false
    /// DECKPAM `ESC =` / DECKPNM `ESC >`: the keypad sends application sequences.
    public var applicationKeypad = false
    /// DECSCNM (DEC private mode 5): the whole screen is drawn in reverse video.
    public var reverseVideo = false
    /// Mouse tracking selected by DEC private modes 1000, 1002 and 1003.
    public var mouseTracking = MouseTrackingMode.off
    /// Mouse report encoding: SGR with DEC private mode 1006, else the legacy encoding.
    public var mouseEncoding = MouseReportEncoding.legacy
    /// DEC private mode 1004: focus in/out is reported (`CSI I` / `CSI O`).
    public var focusReporting = false
    /// DEC private mode 1007: on the alternate screen, the wheel sends cursor keys.
    public var alternateScroll = true
    /// DEC private mode 2004: pasted text is bracketed (`CSI 200 ~` … `CSI 201 ~`).
    public var bracketedPaste = false
    /// DEC private mode 2026: the program is drawing a frame; the renderer may hold it until reset.
    public var synchronizedOutput = false
    /// DEC private mode 2031: a flip of the colour scheme (dark ↔ light) is reported (`CSI ? 997 ; 1|2 n`).
    public var colorSchemeReporting = false

    public init() {}
}
