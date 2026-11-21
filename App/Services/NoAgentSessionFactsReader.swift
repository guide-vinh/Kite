import CoreKit
import Foundation

/// The reader the app runs with until ProcessKit's `AgentSessionFactsReader` is wired in (step 52 integration): it
/// knows nothing and says so (`nil` for every session). Not fake data: the rows then fall back to what Kite itself sees
/// (the title glyph, OSC 9;4, output, the bell).
struct NoAgentSessionFactsReader: AgentSessionFactsReading {
    func facts(for _: AgentProcessIdentity, workingDirectory _: URL?) async -> AgentSessionFacts? {
        nil
    }
}
