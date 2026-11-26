import Foundation

/// Every location the harness writes. The agent folder `<agent base>/agent/` (copy, fixtures, stubs, PID file, explore
/// lock and dumps) lies outside the main checkout, in the system temp folder by default (`defaultAgentBase`), because
/// the checkout may sit in a privacy-protected folder such as Documents (LC6: every copy there asked for access and
/// hung). Evidence (`build/evidence/<round>/`) and the heavy lock stay in the checkout; the copy never reads them.
/// Nothing under the checkout's `build/live-check/` is ever written (the user's own files live there).
public struct AgentPaths: Sendable, Equatable {
    public let root: URL
    public let identity: CopyIdentity
    /// The folder that holds `agent/`; must not be in a `ProtectedFolders` folder.
    public let agentBase: URL

    public init(root: URL, identity: CopyIdentity, agentBase: URL) {
        self.root = root.standardizedFileURL
        self.identity = identity
        self.agentBase = agentBase.standardizedFileURL
    }

    /// `<system temp folder>/<copy bundle id>/`, resolved at run time (the user's own temp folder, not protected).
    public static func defaultAgentBase(identity: CopyIdentity, fileManager: FileManager = .default) -> URL {
        fileManager.temporaryDirectory.appendingPathComponent(identity.bundleID, isDirectory: true)
    }

    public var buildFolder: URL {
        root.appendingPathComponent("build", isDirectory: true)
    }

    public var agentFolder: URL {
        agentBase.appendingPathComponent("agent", isDirectory: true)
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
