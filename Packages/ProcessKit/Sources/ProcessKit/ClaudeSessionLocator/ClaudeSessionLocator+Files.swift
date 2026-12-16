import CoreKit
import Foundation

/// `sessions/<pid>.json` (checked against the process start) and `projects/<encoded cwd>/<sessionId>.jsonl`.
extension ClaudeSessionLocator {
    static let pidFolder = "sessions"
    static let pidFileExtension = "json"
    static let projectsFolder = "projects"
    static let transcriptExtension = "jsonl"

    /// The pid file of `process` in `config`, when its `startedAt` matches the process start (a reused pid does not,
    /// D4). Not logged here: `outcome(for:findsTranscript:)` logs once for all folders.
    func pidRecord(
        for process: AgentProcessIdentity, config: URL
    ) -> Result<ClaudePidRecord, AgentSessionFactsError> {
        let file = config.appending(path: Self.pidFolder, directoryHint: .isDirectory)
            .appending(path: "\(process.pid)").appendingPathExtension(Self.pidFileExtension)
        do throws(AgentSessionFactsError) {
            let data = try fileReader.contents(of: file, maxBytes: ProcessKitLimits.agentPidFileMaxBytes)
            // `try?`: a pid file that does not decode is malformed (it may be half written); reported as `.malformed`.
            guard var record = try? JSONDecoder().decode(ClaudePidRecord.self, from: data),
                  ClaudeProjectFolder.isSafeSessionID(record.sessionId)
            else {
                throw .malformed
            }
            record.remoteControl = ClaudeSessionRemoteControlParser.remoteControl(in: data)
            guard let started = record.startedAt.date,
                  abs(started.timeIntervalSince(process.startedAt)) <= AgentSessionFactsReader.startTolerance
            else {
                throw .startTimeMismatch
            }
            return .success(record)
        } catch {
            return .failure(error)
        }
    }

    /// `projects/<encoded cwd>/<sessionId>.jsonl`; when that name is too long or the file is not there, the one
    /// `<sessionId>.jsonl` directly inside any project folder (subagent files lie deeper and are never read). A file
    /// that a symbolic link (the file, its project folder or `projects`) takes out of `config` is not used.
    func transcriptFile(sessionID: String, cwd: String, config: URL) -> URL? {
        let fileName = sessionID + "." + Self.transcriptExtension
        let projects = config.appending(path: Self.projectsFolder, directoryHint: .isDirectory)
        if let known = transcriptFiles[sessionID],
           known.path(percentEncoded: false).hasPrefix(projects.path(percentEncoded: false)), exists(known),
           Self.staysInside(config, known)
        {
            return known
        }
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
        guard Self.staysInside(config, found) else {
            log.record(.failed(.claudeTranscript, .outsideConfigFolder))
            return nil
        }
        AgentSessionFactsReader.makeRoom(in: &transcriptFiles)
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

    /// Whether `file`, every symbolic link in its path resolved, still lies inside `config` (resolved the same way, so
    /// a config folder that is itself a link, such as one kept with the user's dotfiles, is fine). A link out of the
    /// config folder could point the Chat view at any file this user can read; it is never followed there.
    static func staysInside(_ config: URL, _ file: URL) -> Bool {
        let root = config.resolvingSymlinksInPath().standardizedFileURL.path(percentEncoded: false)
        let path = file.resolvingSymlinksInPath().standardizedFileURL.path(percentEncoded: false)
        return path.hasPrefix(root.hasSuffix("/") ? root : root + "/")
    }

    private func exists(_ file: URL) -> Bool {
        do throws(AgentSessionFactsError) {
            _ = try fileReader.stamp(of: file)
            return true
        } catch {
            return false
        }
    }
}
