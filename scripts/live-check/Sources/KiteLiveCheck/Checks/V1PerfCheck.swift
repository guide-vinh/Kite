import Foundation
import LiveCheckCore

/// V1.perf: (1) `Limits.v1LaunchRuns` relaunches of the copy with no project open, each measured by `V1LaunchProbe`
/// (launch request → first AX window of the new PID; plus the app's own logged number); every one must be under
/// `Timing.launchBound`. (2) p1…p8 open (the app's default engine) with `Limits.v1TerminalTabCount` terminal tabs in
/// all (8 first tabs + extra tabs from File > New Terminal Tab), then after `Timing.memorySettle` the copy's
/// phys_footprint (`footprint <pid>`, else `vmmap --summary`): reported, no bound. `make perf-launch-release` and
/// `make perf-memory` (bench build) are not run by this check.
struct V1PerfCheck: Check {
    let id = "V1.perf"

    func run(_ context: CheckContext) async throws -> CheckOutcome {
        let workspace = V1Workspace(context: context)
        let names = V1Workspace.projectNames(Limits.v1ProjectCount)
        do {
            try await workspace.closeAllProjects()
            var launches: [V1LaunchProbe.Result] = []
            for _ in 0 ..< Limits.v1LaunchRuns {
                try await launches.append(V1LaunchProbe(workspace: workspace).measure())
            }
            try await workspace.openProjects(names)
            let tabs = try await openTabs(workspace, names)
            try await Waiter.pause(Timing.memorySettle)
            let memory = try await measureMemory(context)
            await workspace.endSession(stopping: [])
            return decide(launches, tabs: tabs, memory: memory)
        } catch {
            await workspace.endSession(stopping: [])
            throw error
        }
    }

    private func decide(_ launches: [V1LaunchProbe.Result], tabs: Int, memory: String) -> CheckOutcome {
        let measured = V1LatencyStats(launches.compactMap(\.toFirstWindow))
        let logged = launches.map { $0.appLogged.map { "\($0) ms" } ?? "-" }.joined(separator: ", ")
        let detail = "launch → first AX window (warm relaunch, by PID): \(measured.summary); app log (process start → "
            + "first window): \(logged); memory with \(Limits.v1ProjectCount) projects and \(tabs) terminal tabs: "
            + memory
        var problems: [String] = []
        if measured.milliseconds.count != launches.count || !measured.allUnder(Timing.launchBound) {
            problems.append("launch not under \(Timing.launchBound) every time")
        }
        if tabs != Limits.v1TerminalTabCount {
            problems.append("\(tabs) terminal tabs open, not \(Limits.v1TerminalTabCount)")
        }
        return problems.isEmpty ? .pass(detail) : .fail(problems.joined(separator: "; ") + " | " + detail)
    }

    /// Adds tabs round-robin until the projects hold `Limits.v1TerminalTabCount` in all; returns the counted total.
    @MainActor
    private func openTabs(_ workspace: V1Workspace, _ names: [String]) async throws -> Int {
        var counts: [String: Int] = [:]
        for name in names {
            try await workspace.show(name)
            counts[name] = try await tabCount(workspace) { $0 > 0 }
        }
        var index = 0
        while counts.values.reduce(0, +) < Limits.v1TerminalTabCount {
            let name = names[index % names.count]
            index += 1
            try await workspace.show(name)
            let before = counts[name] ?? 0
            try workspace.context.gate.pressMenuItem(V1Labels.newTerminalTabMenu)
            counts[name] = try await tabCount(workspace) { $0 > before }
            guard counts[name] ?? 0 > before else {
                throw V1CheckError.timedOut("a new terminal tab in \(name) (\(before) before, \(counts[name] ?? 0) "
                    + "after File > New Terminal Tab); saw \(workspace.shownReadout())")
            }
        }
        return counts.values.reduce(0, +)
    }

    @MainActor
    private func tabCount(_ workspace: V1Workspace, _ test: @escaping (Int) -> Bool) async throws -> Int {
        var count = 0
        _ = try await Waiter.until(timeout: Timing.projectOpenTimeout) {
            count = workspace.frontWindow.map { workspace.terminalTabCount(in: $0) } ?? 0
            return test(count)
        }
        return count
    }

    @MainActor
    private func measureMemory(_ context: CheckContext) async throws -> String {
        let pid = String(context.pid)
        // try?: footprint may be absent on this system; vmmap is the fallback.
        if let tool = try? context.tools.tool("footprint") {
            let result = try await context.tools.shell.run(tool, [pid])
            if let bytes = V1Footprint.bytes(fromFootprint: result.output) {
                return "phys_footprint \(V1Footprint.text(bytes: bytes)) (footprint)"
            }
        }
        let result = try await context.tools.shell.run(context.tools.tool("vmmap"), ["--summary", pid])
        guard let bytes = V1Footprint.bytes(fromVmmap: result.output) else {
            throw V1CheckError.tool("neither footprint nor vmmap --summary gave a physical footprint for pid \(pid)")
        }
        return "physical footprint \(V1Footprint.text(bytes: bytes)) (vmmap --summary)"
    }
}
