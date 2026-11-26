import Foundation
import LiveCheckCore

/// V1.restore: p1, p2, p3 open in one window, a second terminal tab in p3, p2 selected; quit the copy normally
/// (it saves its state; a Terminate question would be answered) and launch it again by path. Pass: one project
/// window, rail tiles p1 p2 p3 in that order, p2 shown (title and tile "current project"), and each project has the
/// same number of terminal tabs as before (pills with the "Close Tab" action).
struct V1RestoreCheck: Check {
    let id = "V1.restore"
    private static let selected = "p2"
    private static let extraTabProject = "p3"

    func run(_ context: CheckContext) async throws -> CheckOutcome {
        let workspace = V1Workspace(context: context)
        let names = V1Workspace.projectNames(Limits.v1RestoreProjectCount)
        do {
            try await workspace.openProjects(names)
            try await workspace.show(Self.extraTabProject)
            _ = try await waitForTabs(workspace) { $0 > 0 }
            try context.gate.pressMenuItem(V1Labels.newTerminalTabMenu)
            _ = try await waitForTabs(workspace) { $0 >= 2 }
            try await workspace.show(Self.selected)
            let before = try await snapshot(workspace, names)
            try await workspace.quitCleanly()
            try await context.relaunch()
            let shown = try await Waiter
                .until(timeout: Timing.projectOpenTimeout) { workspace.isShowing(Self.selected) }
            _ = await context.screenshot()
            let after = try await snapshot(workspace, names)
            await workspace.endSession(stopping: [])
            return decide(before: before, after: after, selectedShown: shown)
        } catch {
            await workspace.endSession(stopping: [])
            throw error
        }
    }

    private func decide(before: String, after: String, selectedShown: Bool) -> CheckOutcome {
        let detail = "before quit: \(before); after relaunch: \(after)"
        guard selectedShown else {
            return .fail("\(Self.selected) was not the shown project after the relaunch | \(detail)")
        }
        return before == after ? .pass(detail) : .fail("the relaunch did not restore the same state | \(detail)")
    }

    /// "windows 1, tiles p1 p2 p3, tabs p1 1 p2 1 p3 2, shown p2", read by showing each project in turn (by its tile)
    /// and ending on the selected one. Read before the snapshot: which project is shown.
    @MainActor
    private func snapshot(_ workspace: V1Workspace, _ names: [String]) async throws -> String {
        let shownFirst = names.first(where: workspace.isShowing) ?? "none"
        let windows = workspace.projectWindows.count
        let tiles = workspace.frontWindow.map { workspace.tiles(in: $0).compactMap(\.label) } ?? []
        var tabs: [String] = []
        for name in tiles where names.contains(name) {
            try await workspace.show(name)
            let count = try await waitForTabs(workspace) { $0 > 0 }
            tabs.append("\(name) \(count)")
        }
        if names.contains(Self.selected) {
            try await workspace.show(Self.selected)
        }
        return "windows \(windows), tiles \(tiles.joined(separator: " ")), tabs \(tabs.joined(separator: " ")), "
            + "shown \(shownFirst)"
    }

    /// The shown project's terminal tab count once `test` holds (or the count at the timeout).
    @MainActor
    private func waitForTabs(_ workspace: V1Workspace, _ test: @escaping (Int) -> Bool) async throws -> Int {
        var count = 0
        _ = try await Waiter.until(timeout: Timing.projectOpenTimeout) {
            count = workspace.frontWindow.map { workspace.terminalTabCount(in: $0) } ?? 0
            return test(count)
        }
        return count
    }
}
