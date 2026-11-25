import CoreKit
import Foundation

/// Claude Code: `sessions/<pid>.json` → `projects/<encoded cwd>/<sessionId>.jsonl` (tail) → model catalog.
extension AgentSessionFactsReader {
    static let pidFolder = "sessions"
    static let pidFileExtension = "json"
    static let projectsFolder = "projects"
    static let transcriptExtension = "jsonl"
    static let catalogFolder = ["cache", "model-catalog"]
    static let catalogExtension = "json"

    func claudeFacts(for process: AgentProcessIdentity, config: URL) -> AgentSessionFacts? {
        guard let record = pidRecord(for: process, config: config) else {
            return nil
        }
        var facts = AgentSessionFacts(
            status: ClaudeStatusMapping.status(record.status, waitingFor: record.waitingFor),
            statusSince: record.statusUpdatedAt?.date,
            sessionID: record.sessionId // Checked by `ClaudeProjectFolder.isSafeSessionID` with the record.
        )
        guard let file = transcriptFile(sessionID: record.sessionId, cwd: record.cwd, config: config),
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

    /// The pid file of `process`, when its `startedAt` matches the process start (a reused pid does not, D4).
    private func pidRecord(for process: AgentProcessIdentity, config: URL) -> ClaudePidRecord? {
        let file = config.appending(path: Self.pidFolder, directoryHint: .isDirectory)
            .appending(path: "\(process.pid)").appendingPathExtension(Self.pidFileExtension)
        do throws(AgentSessionFactsError) {
            let data = try fileReader.contents(of: file, maxBytes: ProcessKitLimits.agentPidFileMaxBytes)
            // `try?`: a pid file that does not decode is malformed (it may be half written); logged below.
            guard let record = try? JSONDecoder().decode(ClaudePidRecord.self, from: data),
                  ClaudeProjectFolder.isSafeSessionID(record.sessionId)
            else {
                throw .malformed
            }
            guard let started = record.startedAt.date,
                  abs(started.timeIntervalSince(process.startedAt)) <= Self.startTolerance
            else {
                throw .startTimeMismatch
            }
            return record
        } catch {
            log.record(.failed(.claudePidFile, error))
            return nil
        }
    }

    /// `projects/<encoded cwd>/<sessionId>.jsonl`; when that name is too long or the file is not there, the one
    /// `<sessionId>.jsonl` directly inside any project folder (subagent files lie deeper and are never read).
    private func transcriptFile(sessionID: String, cwd: String, config: URL) -> URL? {
        let fileName = sessionID + "." + Self.transcriptExtension
        if let known = transcriptFiles[sessionID], exists(known) {
            return known
        }
        let projects = config.appending(path: Self.projectsFolder, directoryHint: .isDirectory)
        var found: URL?
        if let folder = ClaudeProjectFolder.name(forWorkingDirectory: cwd) {
            let file = projects.appending(path: folder, directoryHint: .isDirectory).appending(path: fileName)
            found = exists(file) ? file : nil
        }
        if found == nil {
            found = searchTranscript(named: fileName, in: projects)
        }
        guard let found else {
            log.record(.failed(.claudeTranscript, .missing))
            return nil
        }
        Self.makeRoom(in: &transcriptFiles)
        transcriptFiles[sessionID] = found
        return found
    }

    private func searchTranscript(named fileName: String, in projects: URL) -> URL? {
        do throws(AgentSessionFactsError) {
            let folders = try fileReader.contents(
                ofDirectory: projects, limit: ProcessKitLimits.claudeProjectFoldersSearched
            )
            return folders.lazy.map { $0.appending(path: fileName) }.first { exists($0) }
        } catch {
            log.record(.failed(.claudeTranscript, error))
            return nil
        }
    }

    private func exists(_ file: URL) -> Bool {
        do throws(AgentSessionFactsError) {
            _ = try fileReader.stamp(of: file)
            return true
        } catch {
            return false
        }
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
