import Foundation
import LiveCheckCore

/// TT.restore (TERMTAB, terminal layout mode): in-sync, two tabs, the panel header's "Show Terminals as Tabs" button
/// moves both to the editor strip (the panel hidden). Quit and relaunch: both terminal tabs in the editor strip again,
/// no panel pill, and the editor area shows a terminal (its empty state "No file open" is gone, LIVE018). The
/// cleanup puts the project back in Split mode, so later checks start from it.
struct TermTabRestoreCheck: Check {
    let id = "TT.restore"

    func run(_ context: CheckContext) async throws -> CheckOutcome {
        let driver = TermTabDriver(context: context)
        return try await driver.terminal.session(cleanup: {
            await driver.l2.t43.finishClean()
            await driver.l2.t43.deletePref(TermTabLabels.layoutModePref) // Back to Split mode for the next check.
        }, { verdict in
            try await driver.terminal.openKite([FixtureContents.inSyncRepo])
            while driver.panelPills().count < Limits.termTabRestoreTabs {
                try await driver.terminal.newTab()
            }
            try await driver.l2.t43.select(0)
            let pressed = try driver.pressButton(TermTabLabels.showAsTabsButton)
            verdict.require(pressed, "the panel header shows \"\(TermTabLabels.showAsTabsButton)\"", seen: "\(pressed)")
            let moved = try await driver.waitForPlacement(top: Limits.termTabRestoreTabs, panel: 0)
            verdict.require(moved, "the button moves every tab to the editor strip", seen: driver.placement())
            _ = await driver.context.screenshot()
            guard moved else { return }
            try await driver.workspace.quitCleanly()
            try await context.relaunch()
            try await driver.terminal.waitUntilShown(FixtureContents.inSyncRepo, what: "after the relaunch")
            let restored = try await driver.waitForPlacement(
                top: Limits.termTabRestoreTabs, panel: 0, timeout: Timing.termTabRestoreWait
            )
            verdict.require(
                restored, "after the relaunch: both terminals in the editor strip, none in the panel",
                seen: driver.placement()
            )
            let shown = try await driver.waitForEditorAreaContent()
            verdict.require(
                shown, "the editor area shows the restored terminal (not \"\(TermTabLabels.editorEmptyTitle)\")",
                seen: shown ? "the terminal" : "\"\(TermTabLabels.editorEmptyTitle)\""
            )
            // live0110: the saved output, the "Restored" line, then the new shell's prompt (read from the AX text, which
            // is current while the covered window's grid may not be drawn).
            _ = try await driver.workspace.waitForText { TermTabReading.promptAfterRestoreMarker(in: $0) == .below }
            let text = driver.workspace.terminalText
            let prompt = TermTabReading.promptAfterRestoreMarker(in: text)
            let lines = text.components(separatedBy: "\n").filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
            verdict.require(
                prompt == .below, "the new prompt comes under the \"Restored\" line",
                seen: (prompt.map { "\($0)" } ?? "no Restored line") + "; text: "
                    + lines.prefix(Limits.termTabRestoreShownLines).joined(separator: " ⏎ ")
            )
            await driver.terminal.captureProjectWindow()
        })
    }
}
