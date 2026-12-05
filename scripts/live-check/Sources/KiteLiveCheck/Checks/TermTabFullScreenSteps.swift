import ApplicationServices
import Foundation
import LiveCheckCore

/// TT.maxrestore's full-screen steps (MAXRESTORE): the copy's project window enters and leaves macOS full screen by
/// its `AXFullScreen` attribute (the green button's action; allowed in background mode), only while it lies on a
/// screen other than the main one, so the person's main display never changes Space.
@MainActor
struct TermTabFullScreenSteps {
    let driver: TermTabDriver

    /// Where the window is: "secondary display N" / "MAIN display N", and whether it is a secondary one.
    func placement(of window: AXElement) -> (isSecondary: Bool, readout: String) {
        guard let frame = TerminalAX.frame(of: window), let found = ScreenReader.screen(holding: frame) else {
            return (false, "no frame or screen")
        }
        let isMain = found.screen.displayID == ScreenReader.mainID()
        let readout = "\(isMain ? "MAIN" : "secondary") display \(found.screen.displayID), \(found.all.count) screens"
        return (!isMain && found.all.count > 1, readout)
    }

    /// Enters full screen when the window is on a secondary screen; `false` (with a verdict) otherwise.
    func enter(_ verdict: inout TerminalVerdict) async throws -> Bool {
        let window = try driver.terminal.window()
        let before = placement(of: window)
        verdict.require(before.isSecondary, "the copy's window is on a secondary screen", seen: before.readout)
        guard before.isSecondary else { return false } // Never full screen on the person's main display.
        try driver.context.gate.setAttribute("AXFullScreen", to: kCFBooleanTrue, on: window)
        let entered = try await Waiter.until(timeout: Timing.fullScreenWait) { TerminalAX.isFullScreen(window) }
        try await Waiter.pause(Timing.fullScreenSettle)
        let after = placement(of: window)
        verdict.require(
            entered && after.isSecondary, "the window enters full screen on the secondary screen",
            seen: "\(entered ? "full screen" : "not full screen"), \(after.readout)"
        )
        return entered && after.isSecondary
    }

    /// After the relaunch: the restored window is in full screen again, on a secondary screen.
    func requireRestored(_ verdict: inout TerminalVerdict) async throws {
        let window = try driver.terminal.window()
        let back = try await Waiter.until(timeout: Timing.termTabRestoreWait) { TerminalAX.isFullScreen(window) }
        try await Waiter.pause(Timing.fullScreenSettle)
        let screenNow = placement(of: window)
        verdict.require(
            back && screenNow.isSecondary, "after the relaunch: still in full screen, on the secondary screen",
            seen: "\(back ? "full screen" : "not full screen"), \(screenNow.readout)"
        )
    }

    /// Cleanup: leaves full screen when the front window is in it (so the copy's record no longer asks for it).
    func leave() async {
        await driver.terminal.logging("leaving full screen") {
            let window = try driver.terminal.window()
            guard TerminalAX.isFullScreen(window) else { return }
            driver.context.log("cleanup: leaving full screen (AXFullScreen off)")
            try driver.context.gate.setAttribute("AXFullScreen", to: kCFBooleanFalse, on: window)
            guard try await Waiter.until(timeout: Timing.fullScreenWait, { !TerminalAX.isFullScreen(window) }) else {
                throw V1CheckError.timedOut("full screen left by AXFullScreen")
            }
            try await Waiter.pause(Timing.fullScreenSettle)
        }
    }
}
