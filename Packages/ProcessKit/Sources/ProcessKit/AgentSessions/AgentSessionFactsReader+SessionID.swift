import CoreKit
import Foundation

/// The session id alone (G4, Resume after quit), for agent tabs while the facts are not wanted: Claude Code's pid file
/// (checked against the process start, as for the facts), or the `session_meta` of the one matching Codex rollout
/// (only first lines, cached once read). No transcript, rollout tail or model catalog is read.
public extension AgentSessionFactsReader {
    func sessionID(for process: AgentProcessIdentity, workingDirectory: URL?) async -> String? {
        switch process.kind {
        case .claude:
            guard case let .found(found) = await claudeLocator.outcome(for: process, findsTranscript: false) else {
                return nil
            }
            return found.record.sessionId
        case .codex:
            guard let workingDirectory else {
                return nil
            }
            let codexHome = await configDirectories().codex
            let candidates = codexCandidates(
                for: process, folder: Self.resolvedPath(workingDirectory), codexHome: codexHome
            )
            guard candidates.count == 1, let file = candidates.first else {
                log.record(.failed(.codexRollouts, .noSingleMatch))
                return nil
            }
            return rolloutMeta(file)?.id
        }
    }
}
