import os

/// Writes the session facts reader's events to `os.Logger` (the ProcessKit category): stage and error names and
/// counts only (`AgentSessionFactsEvent` carries no string read from a file).
struct OSLogAgentSessionFactsLog: AgentSessionFactsLogging {
    let logger: Logger

    func record(_ event: AgentSessionFactsEvent) {
        switch event {
        case let .failed(stage, error):
            logger.debug("Agent facts: \(stage.rawValue, privacy: .public) \(error.logLabel, privacy: .public)")
        case let .tailRead(stage, decoded, skipped, bytes):
            logger.debug(
                "Agent facts: \(stage.rawValue, privacy: .public) \(decoded) lines, \(skipped) skipped, \(bytes) B"
            )
        case let .codexCandidates(count):
            logger.debug("Agent facts: \(count) Codex rollouts match")
        case let .processEnvironmentUnread(failure, errno):
            logger.debug("Agent facts: process environment \(failure.rawValue, privacy: .public) errno \(errno)")
        case let .processArgumentsUnread(failure, errno):
            logger.debug("Agent facts: process arguments \(failure.rawValue, privacy: .public) errno \(errno)")
        }
    }
}
