import Foundation
import LiveCheckCore

/// Read-only network sample of one PID: `lsof -nP -a -p <pid> -i` (internet sockets of that process only), parsed by
/// `LsofNetworkParser`. Sends nothing to the copy and needs no focus.
struct NetworkProbe {
    let tools: ToolBox

    func sample(pid: pid_t) async -> NetworkReading {
        do {
            let result = try await tools.shell.run(tools.tool("lsof"), ["-nP", "-a", "-p", String(pid), "-i"])
            return NetworkReading.from(status: result.status, output: result.output, errorOutput: result.errorOutput)
        } catch {
            return .unreadable(error.localizedDescription)
        }
    }
}
