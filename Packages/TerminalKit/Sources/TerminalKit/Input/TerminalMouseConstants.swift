import CoreGraphics

/// Named values of mouse and wheel input (CLAUDE.md §4: no inline numbers; brief T11 B, TE-IN-07/08/09).
enum TerminalMouseConstants {
    /// Lines one step of a line-based wheel scrolls (a mouse wheel's deltas are in steps, not points).
    static let linesPerWheelNotch: CGFloat = 3
    /// Most wheel reports sent to a program for one wheel event, so one fast flick cannot flood the PTY.
    static let maxWheelReportsPerEvent = 16
    /// Selection auto-scroll: lines per tick are 1 plus one per cell height the pointer is past the edge, at most
    /// this many.
    static let maxAutoScrollLinesPerTick = 8
    /// AppKit's `buttonNumber` of the middle (third) button; other extra buttons are not reported.
    static let middleButtonNumber = 2
    /// Click counts of a word and a line selection (double- and triple-click).
    static let wordClickCount = 2
    static let lineClickCount = 3
}
