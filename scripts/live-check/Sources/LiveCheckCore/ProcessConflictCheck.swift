import Foundation

/// Checks a running-process snapshot before the copy is addressed. Without an expected PID (before launch) any
/// process with the copy's executable name or bundle id is a conflict. With one (after launch) that PID must run the
/// copy's executable with the copy's bundle id, and no other process may carry either; the user's id is always
/// refused.
public struct ProcessConflictCheck: Sendable {
    public let identity: CopyIdentity

    public init(identity: CopyIdentity) {
        self.identity = identity
    }

    public func conflicts(
        in snapshot: [RunningProcess],
        expectedPID: Int32?,
        expectedExecutablePath: String
    ) -> [ProcessConflict] {
        var found: [ProcessConflict] = []
        if let expectedPID {
            found += addressedConflicts(snapshot, pid: expectedPID, path: expectedExecutablePath)
        }
        for process in snapshot where process.pid != expectedPID {
            if process.executableName == identity.executableName {
                found.append(.otherProcessWithExecutableName(pid: process.pid, path: process.executablePath))
            } else if process.bundleID == identity.bundleID {
                found.append(.otherProcessWithBundleID(pid: process.pid, path: process.executablePath))
            }
        }
        return found
    }

    private func addressedConflicts(_ snapshot: [RunningProcess], pid: Int32, path: String) -> [ProcessConflict] {
        guard let process = snapshot.first(where: { $0.pid == pid }) else {
            return [.addressedPIDNotRunning(pid: pid)]
        }
        if process.bundleID == identity.protectedBundleID {
            return [.addressedPIDIsProtected(pid: pid)]
        }
        var found: [ProcessConflict] = []
        if process.bundleID != identity.bundleID {
            found.append(.addressedPIDWrongBundleID(pid: pid, found: process.bundleID))
        }
        if standardized(process.executablePath) != standardized(path) {
            found.append(.addressedPIDWrongPath(pid: pid, found: process.executablePath))
        }
        return found
    }

    private func standardized(_ path: String) -> String {
        URL(fileURLWithPath: path).standardizedFileURL.resolvingSymlinksInPath().path
    }
}
