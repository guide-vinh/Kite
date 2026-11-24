import Foundation
import LiveCheckCore

/// Read-only network sample of the copy's whole process tree (brief LC2-p1 item 6): the copy's PID and every process
/// below it (tab shells, stubs, what a tab starts) from `ps`, then `lsof -nP -a -p <pid,…> -i` (internet sockets of
/// those processes only), parsed by `LsofNetworkParser`. Sends nothing to the copy and needs no focus.
struct NetworkProbe {
    let tools: ToolBox

    func sample(pid: pid_t) async -> NetworkReading {
        do {
            let targets = try await targets(of: pid)
            let result = try await tools.shell.run(tools.tool("lsof"), NetworkTargets.lsofArguments(pids: targets))
            return NetworkReading.from(status: result.status, output: result.output, errorOutput: result.errorOutput)
        } catch {
            return .unreadable(error.localizedDescription)
        }
    }

    /// The PIDs sampled for `pid`: itself first, then its descendants (`ps -axo pid=,ppid=,args=`, read-only).
    func targets(of pid: pid_t) async throws -> [pid_t] {
        let listing = try await tools.shell.run(tools.tool("ps"), ["-axo", "pid=,ppid=,args="])
        return NetworkTargets.pids(root: pid, psOutput: listing.output)
    }
}
