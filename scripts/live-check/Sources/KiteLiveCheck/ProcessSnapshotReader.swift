import AppKit
import LiveCheckCore

/// Snapshot of running processes: `ps -axo pid=,comm=` (all processes, executable paths) plus each one's bundle id
/// from `NSRunningApplication(processIdentifier:)`. Read-only.
@MainActor
struct ProcessSnapshotReader {
    let tools: ToolBox

    func snapshot() async throws -> [RunningProcess] {
        let ps = try tools.tool("ps")
        let result = try await tools.shell.checked(ps, ["-axo", "pid=,comm="])
        return ProcessListParser.parse(result.output).map { process in
            RunningProcess(
                pid: process.pid,
                executablePath: process.executablePath,
                bundleID: NSRunningApplication(processIdentifier: process.pid)?.bundleIdentifier
            )
        }
    }

    /// Throws `HarnessError.processConflicts` when `ProcessConflictCheck` finds any.
    func requireNoConflicts(paths: AgentPaths, expectedPID: pid_t?) async throws {
        let check = ProcessConflictCheck(identity: paths.identity)
        let conflicts = try await check.conflicts(
            in: snapshot(), expectedPID: expectedPID, expectedExecutablePath: paths.copyExecutable.path
        )
        guard conflicts.isEmpty else {
            throw HarnessError.processConflicts(conflicts.map { $0.errorDescription ?? "\($0)" })
        }
    }
}
