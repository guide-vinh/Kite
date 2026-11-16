import Foundation

/// Durations of the terminal agent state and background notifications (step 50 A3, W4).
extension Timing {
    /// At most one notification per terminal tab per this interval; triggers inside it are folded into one posted when
    /// it ends (brief 50-peer-5 item 3).
    static let terminalNotificationInterval: Duration = .seconds(10)
    /// A tab's "working" state ends after this long without output or OSC 9;4 (an agent that died without sending
    /// 9;4;0). Claude Code redraws its spinner several times a second while it works, so 30 s of silence means it
    /// stopped.
    static let terminalAgentWorkingStale: Duration = .seconds(30)
}

/// The pills' "working" mark (step 50 A3).
extension Timing {
    /// One turn of an indeterminate "working" ring: slow, so it reads as quiet (still with Reduce Motion).
    static let terminalWorkingRingTurn: TimeInterval = 1.6
    /// The ring redraws at most this often while it turns (a quiet mark does not need the display's rate).
    static let terminalWorkingRingFrameInterval: TimeInterval = 1.0 / 30
}

/// The pills' widths (step 50 W5).
extension Timing {
    /// A pill takes a new width (its title or mark changed) at most once per this interval; changes inside it are
    /// folded into one applied when it ends, so a title that changes while a program runs (Claude Code sets its task
    /// as the title) does not make the strip jitter.
    static let terminalPillWidthInterval: Duration = .seconds(2)
}
