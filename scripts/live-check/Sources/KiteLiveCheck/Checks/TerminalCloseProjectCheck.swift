import ApplicationServices
import Foundation
import LiveCheckCore

/// 42.8: in-sync and ahead in one window; `sleep 1000` runs in ahead (process list). The ahead tile's context menu
/// (AXShowMenu, the right-click menu) > "Close Project…" (AXPress; if the menu item cannot be read, the tile's named
/// action "Close Project", which runs the same command, and the route is said). Pass: the question's text says
/// "this project"; after Terminate (AXPress) the window shows in-sync, the ahead tile is gone and the sleep ended.
struct TerminalCloseProjectCheck: Check {
    let id = "42.8"

    func run(_ context: CheckContext) async throws -> CheckOutcome {
        let driver = TerminalDriver(context: context)
        let ahead = FixtureContents.aheadRepo
        return try await driver.session { verdict in
            try await driver.openKite([FixtureContents.inSyncRepo, ahead])
            try await driver.type(TerminalDriver.sleepCommand)
            try await verdict.require(driver.waitForSleep(true), "sleep runs in ahead", seen: "process list")
            let window = try driver.window()
            guard let tile = driver.workspace.tile(ahead, in: window) else {
                throw V1CheckError.notFound("rail tile \(ahead)")
            }
            try await verdict.note("closed by \(closeProject(tile, driver))")
            var question = ""
            let asked = try await Waiter.until(timeout: Timing.terminalUIWait) {
                question = driver.app.windows.flatMap(TerminalAX.texts(under:))
                    .first { $0.contains(TerminalLabels.thisProject) } ?? ""
                return !question.isEmpty
            }
            verdict.require(asked, "the question says \"this project\"", seen: asked ? question : "no such question")
            _ = await context.screenshot()
            guard try driver.workspace.answerTerminateIfAsked() else {
                verdict.require(false, "a Terminate button", seen: "none")
                return
            }
            let closed = try await Waiter.until(timeout: Timing.projectOpenTimeout) {
                driver.shows(FixtureContents.inSyncRepo) && driver.workspace.tile(ahead, in: window) == nil
            }
            verdict.require(
                closed,
                "Terminate: the window shows in-sync",
                seen: "title \(window.title ?? "?"), tiles \((try? driver.tileNames()) ?? [])"
            )
            try await verdict.require(driver.waitForSleep(false), "the sleep ended", seen: "process list")
        }
    }

    /// Context menu > Close Project…, or the tile's named action when the menu item is not readable.
    private func closeProject(_ tile: AXElement, _ driver: TerminalDriver) async throws -> String {
        try driver.context.gate.showMenu(tile)
        var item: AXElement?
        _ = try await Waiter.until(timeout: Timing.terminalUIWait) {
            item = AXSearch.first(
                AXQuery(role: kAXMenuItemRole, title: TerminalLabels.closeProjectMenuItem),
                under: tile
            )
                ?? AXSearch.first(
                    AXQuery(role: kAXMenuItemRole, title: TerminalLabels.closeProjectMenuItem),
                    under: driver.app,
                    maxDepth: Limits.menuDumpMaxDepth
                )
            return item != nil
        }
        if let item {
            try driver.context.gate.press(item)
            return "the context menu's \"\(TerminalLabels.closeProjectMenuItem)\""
        }
        try await driver.context.gate.send(KeyStroke(.escape))
        guard let action = tile.actionNames.first(where: { V1ActionName.matches($0, V1Labels.closeProjectAction) })
        else { throw V1CheckError.notFound("the context menu item or the tile's \"Close Project\" action") }
        try driver.context.gate.perform(action, on: tile)
        return "the tile's named action (the context menu item was not readable)"
    }
}
