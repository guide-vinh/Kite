import ApplicationServices
import Foundation
import LiveCheckCore

/// O: in-sync and ahead in one window. In ahead `sleep 5; printf '\a'`, then in-sync at once (its tile) and the
/// Maximize Terminal button: within the bell wait a button labelled "Terminal bell in ahead" appears, starting at or
/// after the Maximize / Restore button's trailing edge. Pressing it (AXPress) shows ahead (window title). Then in-sync
/// is shown again and restored, so no maximized project is left in the copy's settings for the next check.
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
            var bell: AXElement?
            _ = try await Waiter.until(timeout: Timing.terminalBellWait) {
                bell = TerminalAX.button(TerminalLabels.bellJump(project: ahead), under: window)
                return bell != nil
            }
            guard let bell else {
                verdict.require(false, "a bell button for ahead in the maximized header", seen: "none")
                return
            }
            _ = await context.screenshot()
            let restore = try driver.maximizeButton(in: window)
            let order = TerminalAX.frame(of: bell).flatMap { bellFrame in
                TerminalAX.frame(of: restore).map { TerminalGeometry.isAfter(bellFrame, $0) }
            }
            verdict.require(
                order == true,
                "the bell button comes after the Restore button",
                seen: "bell \(TerminalAX.describe(bell)), restore \(TerminalAX.describe(restore))"
            )
            try context.gate.press(bell)
            let shown = try await Waiter.until(timeout: Timing.switchTimeout) {
                ProjectWindowTitle.shows(window.title, project: ahead)
            }
            verdict.require(shown, "pressing it shows ahead", seen: "window title \(window.title ?? "none")")
        })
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
