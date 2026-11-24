import Foundation

/// DEC private mode numbers added in T7 (xterm `ctlseqs` "DECSET", DEC VT510 manual). The T4 screen modes stay in
/// `ScreenByte`.
enum TerminalModeNumber {
    /// DECCKM: application cursor keys.
    static let applicationCursorKeys = 1
    /// DECSCNM: reverse video.
    static let reverseVideo = 5
    /// att610: blinking cursor.
    static let cursorBlink = 12
    /// X11 mouse: presses and releases.
    static let mouseNormal = 1000
    /// Button-event mouse tracking.
    static let mouseButtonEvent = 1002
    /// Any-event mouse tracking.
    static let mouseAnyEvent = 1003
    /// Focus in/out events.
    static let focusReporting = 1004
    /// SGR mouse encoding.
    static let mouseSGREncoding = 1006
    /// Alternate scroll.
    static let alternateScroll = 1007
    /// Bracketed paste.
    static let bracketedPaste = 2004
    /// Synchronized output.
    static let synchronizedOutput = 2026
    /// Colour-scheme change reports (Contour's dark/light mode protocol, also in Ghostty and kitty).
    static let colorSchemeReporting = 2031
    /// X10 mouse (9), UTF-8 (1005) and urxvt (1015) mouse encodings: recognised and ignored (ADR 0031 D5, TE-SEQ-38).
    static let ignoredDECModes: Set<Int> = [9, 1005, 1015]
}
