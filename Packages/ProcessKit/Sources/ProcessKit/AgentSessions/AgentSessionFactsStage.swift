/// The step of the session facts reader an event belongs to (step 52), for the log.
enum AgentSessionFactsStage: String, Sendable, Equatable {
    case claudePidFile
    case claudeTranscript
    case claudeModelCatalog
    case codexRollouts
    case codexRolloutTail
    case codexUsage
}
