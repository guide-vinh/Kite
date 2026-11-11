import Foundation
import LiveCheckCore

/// V1.switch8: p1…p8 open in one window with Kite-engine terminals running tickers; every switch method measured
/// (`V1SwitchProbe`: posted event → first AX-observable state of the target, polled ≤ 5 ms) and each must be under
/// `Timing.switchBound`; the tickers keep running in the background; the bell mark shows on a background project; no
/// screenshot after a switch is one colour. Drawing and flicker between frames are not observable by AX (manual part).
struct V1Switch8Check: Check {
    let id = "V1.switch8"

    func run(_ context: CheckContext) async throws -> CheckOutcome {
        let workspace = V1Workspace(context: context)
        let names = V1Workspace.projectNames(Limits.v1ProjectCount)
        let state = V1Switch8Run(workspace: workspace, names: names)
        do {
            try await drive(state, workspace: workspace, names: names)
        } catch {
            await workspace.endSession(stopping: names)
            throw error
        }
        let logLines = await switchLogLines(context)
        await workspace.endSession(stopping: names)
        return decide(state, logLines: logLines)
    }

    @MainActor
    private func drive(_ state: V1Switch8Run, workspace: V1Workspace, names: [String]) async throws {
        try await workspace.openKiteProjects(names)
        let windows = workspace.projectWindows
        let tiles = windows.first.map { workspace.tiles(in: $0).compactMap(\.label) } ?? []
        state.record(
            windows.count == 1 && tiles == names,
            "project windows \(windows.count), rail tiles \(tiles.joined(separator: " "))"
        )
        try await state.startTickers()
        try await state.measureAll()
        try await state.checkBackgroundRun()
        try await state.checkAllAdvanced()
    }

    @MainActor
    private func decide(_ state: V1Switch8Run, logLines: String) -> CheckOutcome {
        var lines: [String] = []
        var slow: [String] = []
        for method in V1SwitchMethod.allCases {
            let results = state.results[method] ?? []
            let content = V1LatencyStats(results.compactMap(\.content))
            let title = V1LatencyStats(results.compactMap(\.title))
            let cost = V1LatencyStats(results.map(\.readCost))
            lines.append("\(method.rawValue): content \(content.summary); title \(title.summary); "
                + "last AX read max \(cost.maximum.map(V1LatencyStats.text) ?? "-") ms")
            if !content.allUnder(Timing.switchBound) || content.milliseconds.count != results.count {
                slow.append(method.rawValue)
            }
        }
        let scope = "measured from the posted event to the AX state (window title, tile \"current project\", "
            + "terminal text); includes the AX reads, excludes drawing (not observable by AX)"
        let detail = (lines + state.evidence + [scope, logLines]).joined(separator: "; ")
        if !slow.isEmpty || !state.findings.isEmpty {
            let reasons = slow.map { "\($0) not under \(Timing.switchBound)" } + state.findings
            return .fail(reasons.joined(separator: "; ") + " | " + detail)
        }
        if state.screenshotNotes.count == state.screenshotCount {
            return .needsPerson("empty-frame check: every screenshot unusable (\(state.screenshotNotes.first ?? "-"))"
                + " | the rest passed: " + detail)
        }
        if !state.screenshotNotes.isEmpty {
            return .fail("one-colour screenshot after a switch: " + state.screenshotNotes.joined(separator: "; "))
        }
        return .pass(detail)
    }

    /// The copy's own log lines for rail switches ("Project rail: switching project window", info level; absent when
    /// the system did not keep info messages).
    @MainActor
    private func switchLogLines(_ context: CheckContext) async -> String {
        do {
            let arguments = V1LaunchLog.arguments(
                subsystem: context.identity.bundleID, lastSeconds: Timing.switchLogLookbackSeconds
            ) + ["--info"]
            let result = try await context.tools.shell.run(context.tools.tool("log"), arguments)
            let count = result.output.components(separatedBy: "Project rail: switching project window").count - 1
            return "app log: \(count) \"Project rail: switching project window\" line(s) (info level)"
        } catch {
            return "app log not read: \(error.localizedDescription)"
        }
    }
}
