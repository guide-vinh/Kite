import Foundation

/// OSC command numbers (xterm `ctlseqs` "Operating System Commands", Egmont Koblinger's OSC 8 spec, ADR 0031 D5).
enum OSCNumber {
    /// Icon name and window title; the icon name is not used.
    static let iconAndTitle = 0
    /// Icon name only: ignored (TE-SEQ-29).
    static let iconName = 1
    static let title = 2
    /// Working directory as a `file://` URI (TE-SEQ-30).
    static let workingDirectory = 7
    static let hyperlink = 8
    /// Dynamic colours 10 (foreground), 11 (background), 12 (cursor): queries answered, sets ignored (TE-SEQ-32).
    static let foreground = 10
    static let cursorColor = 12
    /// Clipboard (TE-SEQ-34).
    static let clipboard = 52
    /// Palette and dynamic-colour resets: handled with no effect, since no colour can be set (TE-SEQ-33).
    static let resets: Set<Int> = [104, 110, 111, 112]
    /// Recognised and ignored (TE-SEQ-38): the other xterm colour commands (4 palette, 5/6 special colours, 13–19
    /// other dynamic colours, 105/106 and 113–119 their resets), 133 (shell integration marks) and 1337 (iTerm2).
    static let ignored: Set<Int> = Set([4, 5, 6, 105, 106, 133, 1337] + Array(13 ... 19) + Array(113 ... 119))
}
