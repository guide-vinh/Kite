import Foundation
import LiveCheckCore

/// LF.cycle (CMDBACKTICK): p1, p2 and p3 open in one project window; ⌘` (command channel, key code 50) shows the next
/// project in rail order and ⇧⌘` the previous one, wrapping around at both ends. The shown project is read by AX
/// (window title and the tile's "current project"); each step's window is captured. IW.cycle (IDLEWIN) is the same
/// check with real key events (`realKeys`), refused "needs idle" in background mode.
struct LiveFreeCycleCheck: Check {
    let id: String
    let realKeys: Bool

    init(id: String = "LF.cycle", realKeys: Bool = false) {
        self.id = id
        self.realKeys = realKeys
    }

    func run(_ context: CheckContext) async throws -> CheckOutcome {
        let workspace = V1Workspace(context: context)
        let names = LiveFreeLabels.railProjects
        do {
            try await workspace.openKiteProjects(names)
            let outcome = try await drive(context, workspace, names: names)
            await workspace.endSession(stopping: [])
            return outcome
        } catch {
            await workspace.endSession(stopping: [])
            throw error
        }
    }

    @MainActor
    private func drive(_ context: CheckContext, _ workspace: V1Workspace, names: [String]) async throws
        -> CheckOutcome
    {
        var verdict = TerminalVerdict()
        _ = try await Waiter.until(timeout: Timing.projectOpenTimeout) { tileNames(workspace) == names }
        verdict.require(
            tileNames(workspace) == names,
            "the rail lists p1, p2, p3",
            seen: tileNames(workspace)
                .joined(separator: ", ")
        )
        guard var shown = shownIndex(workspace, names) else {
            verdict.require(false, "one project shows", seen: "none")
            return verdict.outcome
        }
        verdict.note("shown at start: \(names[shown])")
        context.resultScreenshot = await context.screenshot(windowTitle: workspace.frontWindow?.title)
        // Three ⌘` go once around (one of them wraps from p3 to p1), then three ⇧⌘` go back around.
        for (stroke, step) in Array(repeating: (KeyStroke(.grave, [.command]), 1), count: names.count)
            + Array(repeating: (KeyStroke(.grave, [.shift, .command]), names.count - 1), count: names.count)
        {
            let expected = (shown + step) % names.count
            if realKeys {
                try await context.gate.sendReal(stroke, what: "\(stroke)")
            } else {
                try await context.gate.send(stroke)
            }
            let moved = try await Waiter.until(timeout: Timing.projectOpenTimeout) {
                workspace.isShowing(names[expected])
            }
            verdict.require(
                moved,
                "\(stroke) from \(names[shown]) shows \(names[expected])",
                seen: shownIndex(workspace, names).map { names[$0] } ?? "none"
            )
            _ = await context.screenshot(windowTitle: workspace.frontWindow?.title)
            shown = expected
        }
        return verdict.outcome
    }

    @MainActor
    private func shownIndex(_ workspace: V1Workspace, _ names: [String]) -> Int? {
        names.firstIndex { workspace.isShowing($0) }
    }

    @MainActor
    private func tileNames(_ workspace: V1Workspace) -> [String] {
        workspace.frontWindow.map { workspace.tiles(in: $0).compactMap(\.label) } ?? []
    }
}
