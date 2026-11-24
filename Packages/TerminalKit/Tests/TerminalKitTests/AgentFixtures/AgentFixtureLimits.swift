/// Budgets the agent fixture suite holds today's code to (step 50 X1b, A9). Test-only for now (plan §7.2 A9): the
/// numbers behind them are in `docs/slp/reports/50-peer-x1b.md`.
enum AgentFixtureLimits {
    /// Most time, in milliseconds, the 95th percentile of one streaming frame may take on the main thread: the
    /// output fed through the engine's real path plus the view drawn (SwiftTerm: the whole view; Kite: what it
    /// invalidated), for a Claude-style spinner frame or a Codex-style history insertion. Half of a 60 Hz frame
    /// (16.7 ms), so drawing never takes the whole frame.
    static let maxStreamingFrameMilliseconds = 8.0
    /// Timed runs per measurement, each on a fresh engine; frames before `warmUpFrames` are not timed.
    static let streamingRuns = 5
    static let warmUpFrames = 4
}
