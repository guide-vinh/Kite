import CoreKit
import Foundation

/// The Claude session locator under tests and renders (`AppEnvironment.agentSessionReaders`), in place of ProcessKit's
/// `ClaudeSessionLocator`, so no test reads the developer's own Claude Code files (CLAUDE.md §8): it looks nowhere and
/// says so (`notFound` with no folders searched).
struct NoClaudeSessionLocator: ClaudeSessionLocating {
    func locate(_: AgentProcessIdentity) async -> ClaudeSessionLocation {
        .notFound(foldersSearched: [])
    }
}
