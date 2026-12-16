import CoreKit
import Foundation
import os

/// Finds a running Claude Code process's session files (CHATVIEW, design §2; ADR 2026-12-02
/// claude-config-folder-from-the-process-environment), read-only, off the main actor. Shared by the Chat view and the
/// session facts reader (`AgentSessionFactsReader`), so a per-tab `CLAUDE_CONFIG_DIR` works for both.
///
/// Candidate config folders, in order, each once: the Settings override, the process's own `CLAUDE_CONFIG_DIR`, Kite's
/// login-shell value, `~/.claude`. The first whose `sessions/<pid>.json` matches the process start wins (the record is
/// the proof, so probing several folders cannot pick another process's session); then the transcript lookup in that
/// folder. The process's own folder is read once per process (pid and start); the pid record is read again on every
/// call, so `/clear` or `/resume` switches the session id. The log gets stage and error names and counts only.
public actor ClaudeSessionLocator: ClaudeSessionLocating {
    let overrideFolder: @Sendable () async -> URL?
    let loginShellFolder: @Sendable () async -> URL
    let homeDirectory: URL
    let environmentReader: any ProcessEnvironmentReading
    let fileReader: any AgentSessionFileReading
    let log: any AgentSessionFactsLogging

    /// The process's own config folder (`nil`: none or unreadable), by process.
    var processFolders: [AgentProcessIdentity: URL?] = [:]
    /// Transcript files by session id, once found.
    var transcriptFiles: [String: URL] = [:]

    /// `overrideFolder` (the Settings override) and `loginShellFolder` (Kite's login-shell `CLAUDE_CONFIG_DIR`, else
    /// `~/.claude`) are asked on each call, so changes apply at once. `homeDirectory` comes from `FileManager`.
    public init(
        overrideFolder: @escaping @Sendable () async -> URL?,
        loginShellFolder: @escaping @Sendable () async -> URL,
        homeDirectory: URL,
        logger: Logger
    ) {
        let log = OSLogAgentSessionFactsLog(logger: logger)
        self.init(
            overrideFolder: overrideFolder, loginShellFolder: loginShellFolder, homeDirectory: homeDirectory,
            environmentReader: SysctlProcessEnvironmentReader(log: log),
            fileReader: FileHandleAgentSessionFileReader(), log: log
        )
    }

    init(
        overrideFolder: @escaping @Sendable () async -> URL?,
        loginShellFolder: @escaping @Sendable () async -> URL,
        homeDirectory: URL,
        environmentReader: any ProcessEnvironmentReading,
        fileReader: any AgentSessionFileReading,
        log: any AgentSessionFactsLogging
    ) {
        self.overrideFolder = overrideFolder
        self.loginShellFolder = loginShellFolder
        self.homeDirectory = homeDirectory
        self.environmentReader = environmentReader
        self.fileReader = fileReader
        self.log = log
    }

    public func locate(_ process: AgentProcessIdentity) async -> ClaudeSessionLocation {
        switch await outcome(for: process, findsTranscript: true) {
        case let .notFound(folders):
            return .notFound(foldersSearched: folders)
        case let .found(found):
            let match = ClaudeSessionMatch(
                configFolder: found.configFolder, sessionID: found.record.sessionId,
                workingDirectory: found.record.cwd
            )
            guard let transcript = found.transcript else {
                return .transcriptMissing(match)
            }
            return .located(match, transcript: transcript)
        }
    }

    /// RCRESUME2: Remote Control as the pid record matching `process` says, read again on each call (the PO turns it on
    /// inside a session). Only that one `sessions/<pid>.json` per candidate folder is read, no folder is listed; when
    /// none matches, `outcome` logs one failure by name and the answer is `nil` (the arguments are the fallback).
    public func sessionRemoteControl(of process: AgentProcessIdentity) async -> AgentSessionRemoteControl? {
        guard process.kind == .claude,
              case let .found(found) = await outcome(for: process, findsTranscript: false)
        else {
            return nil
        }
        return found.record.remoteControl
    }

    /// The first candidate folder whose pid record matches `process`, with the record and (when `findsTranscript`)
    /// the transcript file; else the folders looked in. One failure is logged: the first that is not `.missing`, else
    /// `.missing`.
    func outcome(for process: AgentProcessIdentity, findsTranscript: Bool) async -> ClaudeLocatorOutcome {
        let folders = await candidates(for: process)
        var failure: AgentSessionFactsError?
        for folder in folders {
            switch pidRecord(for: process, config: folder) {
            case let .success(record):
                let transcript = findsTranscript
                    ? transcriptFile(sessionID: record.sessionId, cwd: record.cwd, config: folder) : nil
                return .found(ClaudeLocatedRecord(configFolder: folder, record: record, transcript: transcript))
            case let .failure(error):
                if failure == nil || failure == .missing {
                    failure = error
                }
            }
        }
        log.record(.failed(.claudePidFile, failure ?? .missing))
        return .notFound(foldersSearched: folders)
    }

    /// The candidate config folders for `process`, in order, each once.
    func candidates(for process: AgentProcessIdentity) async -> [URL] {
        let override = await overrideFolder()
        let loginShell = await loginShellFolder()
        return ClaudeConfigFolderCandidates.ordered(
            override: override, processFolder: processFolder(of: process), loginShellFolder: loginShell,
            homeDirectory: homeDirectory
        )
    }

    /// The process's own `CLAUDE_CONFIG_DIR`, read once per process (its environment as started does not change).
    private func processFolder(of process: AgentProcessIdentity) -> URL? {
        if let cached = processFolders[process] {
            return cached
        }
        let folder = environmentReader.claudeConfigFolder(of: process)
        AgentSessionFactsReader.makeRoom(in: &processFolders)
        processFolders[process] = .some(folder)
        return folder
    }
}
