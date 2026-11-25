import CoreKit
import Foundation

/// Codex: the one rollout in the date folders around the process start whose `session_meta` names the tab's folder
/// and started at or after the process (D3). None or several: no facts. Codex records no waiting state, so `status`
/// stays `nil`.
extension AgentSessionFactsReader {
    func codexFacts(for process: AgentProcessIdentity, workingDirectory: URL?, codexHome: URL) -> AgentSessionFacts? {
        guard let workingDirectory else {
            return nil
        }
        let candidates = codexCandidates(
            for: process,
            folder: Self.resolvedPath(workingDirectory),
            codexHome: codexHome
        )
        log.record(.codexCandidates(candidates.count))
        guard candidates.count == 1, let file = candidates.first else {
            log.record(.failed(.codexRollouts, .noSingleMatch))
            return nil
        }
        guard let summary = rolloutSummary(file) else {
            return nil
        }
        var facts = AgentSessionFacts(
            model: summary.model, lastActivity: summary.lastActivity, sessionID: rolloutMeta(file)?.id
        )
        if let used = summary.contextTokens {
            facts.context = AgentContextUsage(usedTokens: used, windowTokens: summary.windowTokens)
        }
        return facts
    }

    /// The path with symlinks resolved (a tab's folder and a recorded one may differ only by `/private`).
    static func resolvedPath(_ url: URL) -> String {
        let path = url.resolvingSymlinksInPath().standardizedFileURL.path(percentEncoded: false)
        return path.count > 1 && path.hasSuffix("/") ? String(path.dropLast()) : path
    }

    private func codexCandidates(for process: AgentProcessIdentity, folder: String, codexHome: URL) -> [URL] {
        let earliest = process.startedAt.addingTimeInterval(-Self.startTolerance)
        let days = CodexDayFolders.folders(codexHome: codexHome, around: process.startedAt, calendar: calendar)
        var candidates: [URL] = []
        for day in days {
            for file in rollouts(in: day) {
                if let meta = rolloutMeta(file), meta.cwd == folder, meta.startedAt >= earliest {
                    candidates.append(file)
                }
            }
        }
        return candidates
    }

    /// The rollout files of one date folder; a missing folder has none.
    private func rollouts(in day: URL) -> [URL] {
        do throws(AgentSessionFactsError) {
            return try fileReader.contents(ofDirectory: day, limit: ProcessKitLimits.codexRolloutsPerDayFolder)
                .filter(CodexDayFolders.isRollout)
        } catch {
            if error != .missing {
                log.record(.failed(.codexRollouts, error))
            }
            return []
        }
    }

    /// The rollout's `session_meta`, folder resolved; cached once read (the first line never changes).
    private func rolloutMeta(_ file: URL) -> CodexSessionMeta? {
        let key = file.path(percentEncoded: false)
        if let meta = rolloutMetas[key] {
            return meta
        }
        do throws(AgentSessionFactsError) {
            let head = try fileReader.head(of: file, maxBytes: ProcessKitLimits.codexSessionMetaMaxBytes)
            guard let meta = CodexSessionMeta(head: head) else {
                return nil // not written yet, or not a session_meta first line: looked at again next time
            }
            let resolved = CodexSessionMeta(
                cwd: Self.resolvedPath(URL(filePath: meta.cwd, directoryHint: .isDirectory)), startedAt: meta.startedAt,
                id: meta.id
            )
            Self.makeRoom(in: &rolloutMetas)
            rolloutMetas[key] = resolved
            return resolved
        } catch {
            log.record(.failed(.codexRollouts, error))
            return nil
        }
    }

    private func rolloutSummary(_ file: URL) -> CodexRolloutSummary? {
        cached(&rolloutSummaries, file: file, stage: .codexRolloutTail) { () throws(AgentSessionFactsError) in
            let result = try tailReader.read(file, as: CodexRolloutLine.self) { lines in
                CodexRolloutSummary(lines: lines).hasTokenCount
            }
            log.record(.tailRead(
                .codexRolloutTail, decoded: result.decoding.entries.count, skipped: result.decoding.skipped,
                bytes: result.bytesRead
            ))
            return CodexRolloutSummary(lines: result.decoding.entries)
        }
    }
}
