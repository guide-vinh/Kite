import CoreKit
import Foundation

/// Claude Code: `sessions/<pid>.json` → `projects/<encoded cwd>/<sessionId>.jsonl` (both found by `claudeLocator`) →
/// the transcript's tail → model catalog.
extension AgentSessionFactsReader {
    static let catalogFolder = ["cache", "model-catalog"]
    static let catalogExtension = "json"

    func claudeFacts(for process: AgentProcessIdentity) async -> AgentSessionFacts? {
        guard case let .found(found) = await claudeLocator.outcome(for: process, findsTranscript: true) else {
            return nil
        }
        let record = found.record
        let config = found.configFolder
        var facts = AgentSessionFacts(
            status: ClaudeStatusMapping.status(record.status, waitingFor: record.waitingFor),
            statusSince: record.statusUpdatedAt?.date,
            sessionID: record.sessionId // Checked by `ClaudeProjectFolder.isSafeSessionID` with the record.
        )
        guard let file = found.transcript,
              let summary = transcriptSummary(file)
        else {
            return facts
        }
        facts.status = ClaudeStatusMapping.status(facts.status, transcriptFailed: summary.failed)
        facts.model = summary.model
        facts.currentTool = summary.currentTool
        facts.lastActivity = summary.lastActivity
        if let used = summary.contextTokens {
            let window = summary.model.flatMap { modelWindow($0, config: config) }
            facts.context = AgentContextUsage(usedTokens: used, windowTokens: window)
        }
        return facts
    }

    /// When `process`'s session last got an API response, from its transcript; `nil` when its files are not found.
    func claudeLastResponse(of process: AgentProcessIdentity) async -> Date? {
        guard case let .found(found) = await claudeLocator.outcome(for: process, findsTranscript: true),
              let file = found.transcript
        else {
            return nil
        }
        return transcriptSummary(file)?.lastResponse
    }

    /// The transcript's summary: the cached one while the file is unchanged, else a fresh tail read that grows until
    /// it holds an assistant usage line (or reaches the cap).
    private func transcriptSummary(_ file: URL) -> ClaudeTranscriptSummary? {
        cached(&transcripts, file: file, stage: .claudeTranscript) { () throws(AgentSessionFactsError) in
            let result = try tailReader.read(file, as: ClaudeTranscriptEntry.self) { entries in
                ClaudeTranscriptSummarizer.summary(of: entries).hasUsage
            }
            log.record(.tailRead(
                .claudeTranscript, decoded: result.decoding.entries.count, skipped: result.decoding.skipped,
                bytes: result.bytesRead
            ))
            return ClaudeTranscriptSummarizer.summary(of: result.decoding.entries)
        }
    }
}
