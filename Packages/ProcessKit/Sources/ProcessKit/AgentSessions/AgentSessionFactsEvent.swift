/// What the session facts reader logs (step 52). Only stages, error kinds and counts: no case carries a string, so
/// no path, model, tool name or any other value read from the tool's files can reach the log (D1).
enum AgentSessionFactsEvent: Sendable, Equatable {
    /// A step found nothing.
    case failed(AgentSessionFactsStage, AgentSessionFactsError)
    /// A tail was read: lines decoded, lines skipped (malformed, truncated or partial) and bytes read.
    case tailRead(AgentSessionFactsStage, decoded: Int, skipped: Int, bytes: Int)
    /// Codex rollouts that matched the tab's folder and start time.
    case codexCandidates(Int)
}
