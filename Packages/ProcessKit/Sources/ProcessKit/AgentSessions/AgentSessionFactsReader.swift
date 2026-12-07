import CoreKit
import Foundation
import os

/// Reads an AI session's facts from the tool's own local files, read-only, off the main actor (step 52; DECISIONS
/// 2026-11-21 D1–D4; FR-TERM-89).
///
/// - Claude Code: `sessions/<pid>.json` (checked against the process start time) and the transcript, found by the
///   shared `ClaudeSessionLocator` (per-tab `CLAUDE_CONFIG_DIR` too), then the transcript's tail, then the model
///   catalog for the window (`+Claude`).
/// - Codex: the one rollout of the tab's folder started since the process, else nothing (`+Codex`).
///
/// Only the D1 fields are decoded (the decoders declare nothing else). Files are re-read only when their size or
/// modification date changes. Nothing is written; the log gets stage and error names and counts only.
public actor AgentSessionFactsReader: AgentSessionFactsReading {
    let configDirectories: @Sendable () async -> AgentConfigDirectories
    let claudeLocator: ClaudeSessionLocator
    let fileReader: any AgentSessionFileReading
    let log: any AgentSessionFactsLogging
    let calendar: Calendar
    let tailReader: JSONLinesTailReader

    /// Transcript summaries by path.
    var transcripts: [String: AgentStampedValue<ClaudeTranscriptSummary>] = [:]
    /// The newest model catalog read, by path.
    var catalog: (path: String, value: AgentStampedValue<ClaudeModelCatalog>)?
    /// Rollout summaries by path.
    var rolloutSummaries: [String: AgentStampedValue<CodexRolloutSummary>] = [:]
    /// Rollout `session_meta` by path (that first line never changes), with its folder already resolved.
    var rolloutMetas: [String: CodexSessionMeta] = [:]

    /// The account usage in each rollout's tail, by path (`+CodexUsage`).
    var rolloutUsages: [String: AgentStampedValue<AccountUsage>] = [:]

    /// `configDirectories` is asked on each read, so it follows the login-shell environment once resolved; its Codex
    /// folder is used here, Claude Code's folders come from `claudeLocator`.
    public init(
        configDirectories: @escaping @Sendable () async -> AgentConfigDirectories,
        claudeLocator: ClaudeSessionLocator,
        logger: Logger
    ) {
        self.init(
            configDirectories: configDirectories,
            claudeLocator: claudeLocator,
            fileReader: FileHandleAgentSessionFileReader(),
            log: OSLogAgentSessionFactsLog(logger: logger),
            calendar: .current
        )
    }

    init(
        configDirectories: @escaping @Sendable () async -> AgentConfigDirectories,
        claudeLocator: ClaudeSessionLocator,
        fileReader: any AgentSessionFileReading,
        log: any AgentSessionFactsLogging,
        calendar: Calendar
    ) {
        self.configDirectories = configDirectories
        self.claudeLocator = claudeLocator
        self.fileReader = fileReader
        self.log = log
        self.calendar = calendar
        tailReader = JSONLinesTailReader(fileReader: fileReader)
    }

    public func facts(for process: AgentProcessIdentity, workingDirectory: URL?) async -> AgentSessionFacts? {
        switch process.kind {
        case .claude:
            return await claudeFacts(for: process)
        case .codex:
            let codexHome = await configDirectories().codex
            return codexFacts(for: process, workingDirectory: workingDirectory, codexHome: codexHome)
        }
    }

    /// The tolerance of a recorded start against the process start, in seconds.
    static var startTolerance: TimeInterval {
        ProcessKitTiming.agentStartTimeTolerance / .seconds(1)
    }

    /// The value cached for `file` while its stamp is unchanged, else `read()`'s, cached. `nil` when the file or the
    /// read fails (logged under `stage`).
    func cached<Value: Sendable>(
        _ cache: inout [String: AgentStampedValue<Value>],
        file: URL,
        stage: AgentSessionFactsStage,
        read: () throws(AgentSessionFactsError) -> Value
    ) -> Value? {
        let key = file.path(percentEncoded: false)
        do throws(AgentSessionFactsError) {
            let stamp = try fileReader.stamp(of: file)
            if let hit = cache[key], hit.stamp == stamp {
                return hit.value
            }
            let value = try read()
            Self.makeRoom(in: &cache)
            cache[key] = AgentStampedValue(stamp: stamp, value: value)
            return value
        } catch {
            log.record(.failed(stage, error))
            return nil
        }
    }

    /// Empties `cache` when it holds `ProcessKitLimits.agentFactsCacheEntries` entries (sessions come and go).
    static func makeRoom(in cache: inout [some Hashable: some Any]) {
        if cache.count >= ProcessKitLimits.agentFactsCacheEntries {
            cache.removeAll()
        }
    }
}
