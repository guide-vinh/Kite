import Foundation
import LiveCheckCore

/// TT.restore (TERMTAB): in-sync, two tabs, the first moved to the editor area with ⌃⌘T. Quit and relaunch: one
/// terminal tab in the editor area's strip and one pill in the panel again, and the editor area shows that terminal
/// (its empty state "No file open" is gone, LIVE018).
struct TermTabRestoreCheck: Check {
    let id = "TT.restore"

    func run(_ context: CheckContext) async throws -> CheckOutcome {
        let driver = TermTabDriver(context: context)
        return try await driver.terminal.session(cleanup: {
            await driver.l2.t43.finishClean()
        }, { verdict in
            try await driver.terminal.openKite([FixtureContents.inSyncRepo])
            while driver.panelPills().count < Limits.termTabRestoreTabs {
                try await driver.terminal.newTab()
            }
            try await driver.l2.t43.select(0)
            try await driver.pressMove()
            let moved = try await driver.waitForPlacement(top: 1, panel: Limits.termTabRestoreTabs - 1)
            verdict.require(moved, "⌃⌘T moves the first tab to the editor area", seen: driver.placement())
            guard moved else { return }
            try await driver.workspace.quitCleanly()
            try await context.relaunch()
            try await driver.terminal.waitUntilShown(FixtureContents.inSyncRepo, what: "after the relaunch")
            let restored = try await driver.waitForPlacement(
                top: 1, panel: Limits.termTabRestoreTabs - 1, timeout: Timing.termTabRestoreWait
            )
            verdict.require(
                restored, "after the relaunch: one terminal in the editor area, one in the panel",
                seen: driver.placement()
            )
            let shown = try await driver.waitForEditorAreaContent()
            verdict.require(
                shown, "the editor area shows the restored terminal (not \"\(TermTabLabels.editorEmptyTitle)\")",
                seen: shown ? "the terminal" : "\"\(TermTabLabels.editorEmptyTitle)\""
            )
            await driver.terminal.captureProjectWindow()
        })
    }
}
