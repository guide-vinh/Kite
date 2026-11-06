/// The DEC private modes the replay comparison reads from both emulators (brief T16 B2). SwiftTerm is read through
/// its public API only, which exposes: application cursor keys (1), the mouse tracking mode (1000, 1002, 1003),
/// bracketed paste (2004) and synchronized output (2026). The alternate screen (1049) is compared as the screen
/// itself, cursor visibility (25) with the cursor.
enum ReplayModes {
    static let applicationCursorKeys = 1
    static let mouseNormal = 1000
    static let mouseButtonEvent = 1002
    static let mouseAnyEvent = 1003
    static let bracketedPaste = 2004
    static let synchronizedOutput = 2026

    static let compared = [
        applicationCursorKeys, mouseNormal, mouseButtonEvent, mouseAnyEvent, bracketedPaste, synchronizedOutput,
    ]

    /// Modes TerminalCore reports but SwiftTerm's public API does not expose: origin (6), autowrap (7), focus
    /// reporting (1004) and SGR mouse encoding (1006).
    static let notComparable = [6, 7, 1004, 1006]
}
