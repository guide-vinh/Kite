import ApplicationServices
import Foundation
import LiveCheckCore

/// O: in-sync and ahead in one window. In ahead `sleep 5; printf '\a'`, then in-sync at once (its tile) and the
/// Maximize Terminal button. Since 854a239f (MAX-rail) a maximized window keeps its rail, collapsed, and the bell of
/// another project shows on that project's tile, not as a header button (`TerminalBellJump.shown`: "two marks for
/// one bell would compete"). So, with the rail: within the bell wait ahead's tile says "a terminal needs you" while
/// the terminal stays maximized, no "Terminal bell in ahead" button shows, and pressing ahead's tile (AXPress) shows
/// ahead (window title). In a window without a rail: the old path, a "Terminal bell in ahead" button that starts at
/// or after the Maximize / Restore button's trailing edge, and pressing it shows ahead. Then in-sync is shown again
/// and restored, so no maximized project is left in the copy's settings for the next check.
struct TerminalMaximizedBellCheck: Check {
    let id = "O"

    func run(_ context: CheckContext) async throws -> CheckOutcome {
        let driver = TerminalDriver(context: context)
        let inSync = FixtureContents.inSyncRepo
        let ahead = FixtureContents.aheadRepo
        return try await driver.session(cleanup: {
            await driver.logging("restoring in-sync's layout") { try await restore(driver) }
        }, { verdict in
            try await driver.openKite([inSync, ahead])
            try await driver.select(ahead)
            try await driver.type(TerminalBellCheck.delayedBell(Timing.terminalLongBellDelayArgument))
            try await driver.select(inSync)
            let window = try driver.window()
            try await driver.pressMaximize(in: window, expecting: true)
            if driver.workspace.rail(in: window) != nil {
                try await bellOnTile(driver, window, &verdict)
            } else {
                try await bellButton(driver, window, &verdict)
            }
        })
    }

    /// The rail kept collapsed: ahead's tile gets "a terminal needs you" while maximized, no header bell button,
    /// and the tile shows ahead.
    private func bellOnTile(
        _ driver: TerminalDriver,
        _ window: AXElement,
        _ verdict: inout TerminalVerdict
    ) async throws {
        let ahead = FixtureContents.aheadRepo
        let rang = try await Waiter.until(timeout: Timing.terminalBellWait) {
            driver.workspace.tileState(ahead, in: window)?.attention == .needsYou
        }
        verdict.require(
            rang && driver.isMaximized(window),
            "while maximized, ahead's tile on the collapsed rail says \"\(V1Labels.needsYou)\"",
            seen: "tile \(driver.workspace.tile(ahead, in: window)?.valueText ?? "none"); "
                + driver.describeMaximized(window)
        )
        _ = await driver.context.screenshot()
        let button = TerminalAX.button(TerminalLabels.bellJump(project: ahead), under: window)
        verdict.require(
            button == nil,
            "no \"\(TerminalLabels.bellJump(project: ahead))\" header button beside the rail's mark",
            seen: button.map { "button \(TerminalAX.describe($0))" } ?? "none"
        )
        guard let tile = driver.workspace.tile(ahead, in: window) else {
            verdict.require(false, "ahead's rail tile while maximized", seen: "none")
            return
        }
        try driver.context.gate.press(tile)
        let shown = try await Waiter.until(timeout: Timing.switchTimeout) {
            ProjectWindowTitle.shows(window.title, project: ahead)
        }
        verdict.require(shown, "pressing ahead's tile shows ahead", seen: "window title \(window.title ?? "none")")
    }

    /// No rail: the header's "Terminal bell in ahead" button after Restore, and pressing it shows ahead.
    private func bellButton(
        _ driver: TerminalDriver,
        _ window: AXElement,
        _ verdict: inout TerminalVerdict
    ) async throws {
        let ahead = FixtureContents.aheadRepo
        var bell: AXElement?
        _ = try await Waiter.until(timeout: Timing.terminalBellWait) {
            bell = TerminalAX.button(TerminalLabels.bellJump(project: ahead), under: window)
            return bell != nil
        }
        guard let bell else {
            verdict.require(false, "a bell button for ahead in the maximized header", seen: "none")
            return
        }
        _ = await driver.context.screenshot()
        let restore = try driver.maximizeButton(in: window)
        let order = TerminalAX.frame(of: bell).flatMap { bellFrame in
            TerminalAX.frame(of: restore).map { TerminalGeometry.isAfter(bellFrame, $0) }
        }
        verdict.require(
            order == true,
            "the bell button comes after the Restore button",
            seen: "bell \(TerminalAX.describe(bell)), restore \(TerminalAX.describe(restore))"
        )
        try driver.context.gate.press(bell)
        let shown = try await Waiter.until(timeout: Timing.switchTimeout) {
            ProjectWindowTitle.shows(window.title, project: ahead)
        }
        verdict.require(shown, "pressing it shows ahead", seen: "window title \(window.title ?? "none")")
    }

    /// Shows in-sync and, if its terminal is maximized, presses Restore.
    private func restore(_ driver: TerminalDriver) async throws {
        let window = try driver.window()
        if !ProjectWindowTitle.shows(window.title, project: FixtureContents.inSyncRepo) {
            if let tile = driver.workspace.tile(FixtureContents.inSyncRepo, in: window) {
                try driver.context.gate.press(tile)
            }
            _ = try await Waiter.until(timeout: Timing.switchTimeout) {
                ProjectWindowTitle.shows(window.title, project: FixtureContents.inSyncRepo)
            }
        }
        if driver.isMaximized(window) {
            try await driver.pressMaximize(in: window, expecting: false)
        }
    }
}
