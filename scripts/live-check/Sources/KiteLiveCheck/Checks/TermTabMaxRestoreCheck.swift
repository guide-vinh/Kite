import Foundation
import LiveCheckCore

/// TT.maxrestore (MAXRESTORE): in-sync, one terminal tab, ⌃⌘T shows it as an editor tab and the editor strip's
/// Maximize hides the sidebar (the editor area alone). The update relaunch through the copy's hook (as AR.relaunch:
/// the quit answered, the build bumped as an installed update, launched again): the terminal tab is back in the editor
/// strip and the editor area is still maximized (no sidebar) without any click; the same button then restores the
/// layout. Full screen (the PO's word): once maximized, the window enters macOS full screen on the secondary screen
/// (`TermTabFullScreenSteps`, never on the main one), and after the relaunch it must be in full screen there again.
/// The cleanup leaves full screen, restores the build and drops the Tabs mode and the remembered maximize.
struct TermTabMaxRestoreCheck: Check {
    let id = "TT.maxrestore"

    func run(_ context: CheckContext) async throws -> CheckOutcome {
        let driver = TermTabDriver(context: context)
        let update = UpdateRelaunchDriver(context: context)
        var originalBuild: String?
        return try await driver.terminal.session(cleanup: {
            await cleanup(driver, update, originalBuild: originalBuild)
        }, { verdict in
            await driver.l2.t43.deletePref(TermTabLabels.layoutModePref) // Start in Split mode.
            await driver.l2.t43.deletePref(TermTabLabels.editorMaximizedPref)
            try await driver.terminal.openKite([FixtureContents.inSyncRepo])
            // Tabs mode and Maximize first: in full screen the hook's ⌃⌘T did nothing (MAXFS run 1).
            let maximized = try await maximizeAsTab(driver, &verdict)
            guard maximized, try await TermTabFullScreenSteps(driver: driver).enter(&verdict) else { return }
            let build = try await update.build()
            originalBuild = build
            try await relaunch(update, from: build, &verdict)
            try await TermTabFullScreenSteps(driver: driver).requireRestored(&verdict)
            try await afterRelaunch(driver, &verdict)
        })
    }

    /// ⌃⌘T up, then the editor strip's Maximize; `true` once the sidebar is gone (the record is required too).
    @MainActor
    private func maximizeAsTab(_ driver: TermTabDriver, _ verdict: inout TerminalVerdict) async throws -> Bool {
        try await driver.pressMove()
        let up = try await driver.waitForPlacement(top: 1, panel: 0)
        verdict.require(up, "⌃⌘T shows the terminal as an editor tab", seen: driver.placement())
        let pressed = up ? try driver.pressButton(TermTabLabels.maximizeButton, inEditorStrip: true) : false
        verdict.require(pressed, "the editor strip shows Maximize for its terminal", seen: "\(pressed)")
        guard pressed else { return false }
        let alone = try await Waiter.until(timeout: Timing.termTabMoveWait) { !driver.showsSidebar() }
        verdict.require(alone, "Maximize hides the sidebar (the editor area alone)", seen: alone ? "hidden" : "shown")
        var stored = ""
        let remembered = try await Waiter.until(timeout: Timing.termTabMoveWait) {
            stored = try await driver.terminal.prefs().values[TermTabLabels.editorMaximizedPref] ?? ""
            return stored.contains(FixtureContents.inSyncRepo)
        }
        verdict.require(remembered, "the maximize is remembered for the project", seen: stored.isEmpty ? "-" : stored)
        _ = await driver.context.screenshot()
        return alone // A missing record still relaunches: the check then shows what a relaunch brings back.
    }

    /// The update relaunch through the hook, the quit answered, the build bumped and the copy launched again.
    @MainActor
    private func relaunch(
        _ update: UpdateRelaunchDriver, from build: String, _ verdict: inout TerminalVerdict
    ) async throws {
        let reply = try await update.sendUpdateRelaunch()
        verdict.note("hook: \(reply.detail)")
        let quit = try await update.waitForQuit(timeout: Timing.updateRelaunchQuitWait)
        verdict.require(quit, "the copy quits for the update relaunch", seen: quit ? "quit" : "runs")
        guard quit, let next = UpdateRelaunchFixture.nextBuild(after: build) else {
            throw V1CheckError.notFound("a quit copy with a numeric CFBundleVersion (\(build))")
        }
        try await update.setBuild(next)
        try await update.context.relaunch()
        try await update.t43.terminal.waitUntilShown(FixtureContents.inSyncRepo, what: "after the update relaunch")
        verdict.note("relaunched as build \(next) (was \(build))")
    }

    /// The tab is back in the editor strip, the editor area still maximized; the button restores the layout.
    @MainActor
    private func afterRelaunch(_ driver: TermTabDriver, _ verdict: inout TerminalVerdict) async throws {
        let restored = try await driver.waitForPlacement(top: 1, panel: 0, timeout: Timing.termTabRestoreWait)
        verdict.require(restored, "after the relaunch: the terminal is an editor tab again", seen: driver.placement())
        let shown = try await driver.waitForEditorAreaContent()
        verdict.require(shown, "the editor area shows the restored terminal", seen: shown ? "the terminal" : "empty")
        try await Waiter.pause(EditorTiming.drawSettle)
        let alone = try await Waiter.until(timeout: Timing.termTabRestoreWait) { !driver.showsSidebar() }
        verdict.require(
            alone, "still maximized after the update relaunch (no sidebar, no click)",
            seen: alone ? "maximized" : "sidebar shown"
        )
        await driver.terminal.captureProjectWindow()
        guard alone else { return }
        let pressed = try driver.pressButton(TermTabLabels.maximizeButton, inEditorStrip: true)
        let back = pressed ? try await Waiter.until(timeout: Timing.termTabMoveWait) { driver.showsSidebar() } : false
        verdict.require(back, "the same button restores the layout", seen: back ? "sidebar back" : "still hidden")
    }

    @MainActor
    private func cleanup(_ driver: TermTabDriver, _ update: UpdateRelaunchDriver, originalBuild: String?) async {
        if driver.context.copyIsAlive {
            await TermTabFullScreenSteps(driver: driver).leave()
        }
        await driver.l2.t43.finishClean()
        await driver.terminal.logging("quit, restore the build and relaunch in Split mode") {
            if driver.context.copyIsAlive {
                try await driver.context.quitCopy()
            }
            await driver.l2.t43.deletePref(TermTabLabels.layoutModePref)
            await driver.l2.t43.deletePref(TermTabLabels.editorMaximizedPref)
            if let originalBuild {
                try await update.setBuild(originalBuild)
            }
            try await driver.context.relaunch()
        }
    }
}
