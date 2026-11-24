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
    /// Desktop notification text, or `9;4` progress (ConEmu, Windows Terminal): queued for the host (step 50 A3).
    static let notification = 9
    /// `777 ; notify ; title ; body` desktop notification (rxvt-unicode): queued for the host (step 50 A3).
    static let notify = 777
    /// Dynamic colours 10 (foreground), 11 (background), 12 (cursor): queries answered, sets ignored (TE-SEQ-32).
    static let foreground = 10
    static let cursorColor = 12
    /// Clipboard (TE-SEQ-34).
    static let clipboard = 52
    /// Palette and dynamic-colour resets: handled with no effect, since no colour can be set (TE-SEQ-33).
    static let resets: Set<Int> = [104, 110, 111, 112]
    /// Semantic prompt marks: `A`, `C`, `D` mark rows (TE-SEQ-38, brief 49 Peer 1).
    static let semanticPrompt = ShellIntegrationDecoder.semanticPromptNumber
    /// VS Code's shell integration marks, which Kite's zsh script sends: queued for the host (TE-SEQ-38).
    static let shellIntegration = ShellIntegrationDecoder.shellIntegrationNumber
    /// Recognised and ignored (TE-SEQ-38): the other xterm colour commands (4 palette, 5/6 special colours, 13–19
    /// other dynamic colours, 105/106 and 113–119 their resets) and 1337 (iTerm2).
    static let ignored: Set<Int> = Set([4, 5, 6, 105, 106, 1337] + Array(13 ... 19) + Array(113 ... 119))
}
