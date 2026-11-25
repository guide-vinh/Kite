import CoreKit
import Foundation

/// The reader under tests and renders (`AppEnvironment.agentSessionFactsReader`), in place of ProcessKit's
/// `AgentSessionFactsReader`, so no test reads the developer's own AI tool files (CLAUDE.md §8): it knows nothing and
/// says so (`nil` for every session). Not fake data: the rows then fall back to what Kite itself sees (the title glyph,
/// OSC 9;4, output, the bell).
struct NoAgentSessionFactsReader: AgentSessionFactsReading {
    func facts(for _: AgentProcessIdentity, workingDirectory _: URL?) async -> AgentSessionFacts? {
        nil
    }

    func sessionID(for _: AgentProcessIdentity, workingDirectory _: URL?) async -> String? {
        nil
    }
}
