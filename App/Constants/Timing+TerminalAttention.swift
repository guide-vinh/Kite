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
