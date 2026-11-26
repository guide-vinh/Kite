import Foundation

/// Every location the harness writes, derived from the main checkout's root: the agent folder
/// `build/live-check/agent/` (copy, fixtures, PID file), evidence under `build/evidence/<round>/`, and the heavy lock.
/// Nothing else under `build/live-check/` is ever written (the user's own files live there).
public struct AgentPaths: Sendable, Equatable {
    public let root: URL
    public let identity: CopyIdentity

    public init(root: URL, identity: CopyIdentity) {
        self.root = root.standardizedFileURL
        self.identity = identity
    }

    public var buildFolder: URL {
        root.appendingPathComponent("build", isDirectory: true)
    }

    public var agentFolder: URL {
        buildFolder.appendingPathComponent("live-check", isDirectory: true)
            .appendingPathComponent("agent", isDirectory: true)
    }

    public var copyApp: URL {
        agentFolder.appendingPathComponent(identity.appFolderName, isDirectory: true)
    }

    public var copyInfoPlist: URL {
        copyApp.appendingPathComponent("Contents/Info.plist", isDirectory: false)
    }

    public var copyExecutable: URL {
        copyApp.appendingPathComponent("Contents/MacOS", isDirectory: true)
            .appendingPathComponent(identity.executableName, isDirectory: false)
    }

    public var fixtures: URL {
        agentFolder.appendingPathComponent("fixtures", isDirectory: true)
    }

    public var pidFile: URL {
        agentFolder.appendingPathComponent("copy.pid", isDirectory: false)
    }

    /// `explore`'s lock folder (taken with `mkdir`), holding an `owner` file.
    public var exploreLock: URL {
        agentFolder.appendingPathComponent("explore.lock", isDirectory: true)
    }

    public var exploreLockOwner: URL {
        exploreLock.appendingPathComponent("owner", isDirectory: false)
    }

    /// The current round's evidence folder (`EvidenceRound.current`).
    public var evidenceRoot: URL {
        evidenceRoot(round: EvidenceRound.current)
    }

    /// `build/evidence/<round>/` (a round name checked by `EvidenceRound.validated`).
    public func evidenceRoot(round: String) -> URL {
        buildFolder.appendingPathComponent("evidence", isDirectory: true)
            .appendingPathComponent(round, isDirectory: true)
    }

    public var heavyLockOwner: URL {
        buildFolder.appendingPathComponent("heavy.lock", isDirectory: true)
            .appendingPathComponent("owner", isDirectory: false)
    }

    /// `true` only for a strict descendant of the agent folder (never the folder itself, never `..` tricks).
    public func isInsideAgentFolder(_ url: URL) -> Bool {
        let base = agentFolder.standardizedFileURL.pathComponents
        let candidate = url.standardizedFileURL.pathComponents
        return candidate.count > base.count && Array(candidate.prefix(base.count)) == base
    }
}
