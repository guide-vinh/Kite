/// Durations of Send to Coordinator… (G9).
extension Timing {
    /// The longest the handoff waits, after opening the coordinator, for Claude Code to run in the coordinator's tab
    /// before it types the pointer line. A fresh hub tab first starts its shell, then types `claude`, which takes a few
    /// seconds; past this the file stays saved and the banner says the line was not typed.
    static let hubHandoffAgentWait: Duration = .seconds(30)
    /// Between two looks at the coordinator's tab while waiting for Claude Code there.
    static let hubHandoffAgentPoll: Duration = .milliseconds(250)
}
