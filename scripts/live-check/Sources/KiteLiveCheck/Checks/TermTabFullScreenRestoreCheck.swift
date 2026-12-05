import Foundation
import LiveCheckCore

/// TT.fsrestore (MAXRESTORE, idle window / hosted runner: full screen activates the copy): in-sync on a secondary
/// screen (the hosted runner's only one). Order 1: full screen first, then, in full screen, ⌃⌘T as a real key shows the
/// terminal as an editor tab (`TermTabKeyProbe` also records the copy's hook route and the menu item's state, MAXFS
/// run 1), and the strip's Maximize toggles on, off and on. Quit and relaunch: full screen and the maximize are back.
/// Order 2: Maximize off, full screen left, Maximize on, full screen entered: still maximized; quit and relaunch: both
/// back again. The cleanup leaves full screen and drops the Tabs mode and the remembered maximize.
struct TermTabFullScreenRestoreCheck: Check {
    let id = "TT.fsrestore"

    func run(_ context: CheckContext) async throws -> CheckOutcome {
        let driver = TermTabDriver(context: context)
        let fullScreen = TermTabFullScreenSteps(driver: driver)
        return try await driver.terminal.session(cleanup: {
            if driver.context.copyIsAlive {
                await fullScreen.leave()
            }
            await driver.l2.t43.finishClean()
            await driver.l2.t43.deletePref(TermTabLabels.layoutModePref)
            await driver.l2.t43.deletePref(TermTabLabels.editorMaximizedPref)
        }, { verdict in
            await driver.l2.t43.deletePref(TermTabLabels.layoutModePref) // Start in Split mode.
            await driver.l2.t43.deletePref(TermTabLabels.editorMaximizedPref)
            try await driver.terminal.openKite([FixtureContents.inSyncRepo])
            guard try await fullScreen.enter(&verdict) else { return }
            let up = try await TermTabKeyProbe(driver: driver).moveUpInFullScreen(&verdict)
            guard up, try await toggleMaximize(driver, on: [true, false, true], "in full screen", &verdict) else {
                return
            }
            try await relaunch(driver, fullScreen, "order 1 (full screen, then Maximize)", &verdict)
            guard try await toggleMaximize(driver, on: [false], "order 2", &verdict),
                  try await fullScreen.leaveStep(&verdict),
                  try await toggleMaximize(driver, on: [true], "order 2, out of full screen", &verdict),
                  try await fullScreen.enter(&verdict)
            else { return }
            let still = try await Waiter.until(timeout: Timing.termTabMoveWait) { !driver.showsSidebar() }
            verdict.require(still, "order 2: still maximized in full screen", seen: still ? "maximized" : "sidebar")
            try await relaunch(driver, fullScreen, "order 2 (Maximize, then full screen)", &verdict)
        })
    }

    /// Presses the strip's Maximize once per entry of `states`, each time requiring that state (no sidebar = on).
    @MainActor
    private func toggleMaximize(
        _ driver: TermTabDriver, on states: [Bool], _ when: String, _ verdict: inout TerminalVerdict
    ) async throws -> Bool {
        for maximized in states {
            let pressed = try driver.pressButton(TermTabLabels.maximizeButton, inEditorStrip: true)
            let reached = pressed ? try await Waiter.until(timeout: Timing.termTabMoveWait) {
                driver.showsSidebar() != maximized
            } : false
            verdict.require(
                reached, "\(when): the strip's Maximize turns the maximize \(maximized ? "on" : "off")",
                seen: pressed ? (reached ? "done" : "sidebar \(driver.showsSidebar() ? "shown" : "hidden")") : "no button"
            )
            guard reached else { return false }
        }
        _ = await driver.context.screenshot()
        return true
    }

    /// Quits (Terminate answered if asked), relaunches and requires full screen, the editor tab and the maximize back.
    @MainActor
    private func relaunch(
        _ driver: TermTabDriver, _ fullScreen: TermTabFullScreenSteps, _ label: String,
        _ verdict: inout TerminalVerdict
    ) async throws {
        try await driver.workspace.quitCleanly()
        try await driver.context.relaunch()
        try await driver.terminal.waitUntilShown(FixtureContents.inSyncRepo, what: "after the relaunch (\(label))")
        try await fullScreen.requireRestored(&verdict)
        let tab = try await driver.waitForPlacement(top: 1, panel: 0, timeout: Timing.termTabRestoreWait)
        verdict.require(tab, "\(label), relaunched: the terminal is an editor tab", seen: driver.placement())
        let alone = try await Waiter.until(timeout: Timing.termTabRestoreWait) { !driver.showsSidebar() }
        verdict.require(alone, "\(label), relaunched: still maximized", seen: alone ? "maximized" : "sidebar shown")
        await driver.terminal.captureProjectWindow()
    }
}
