import ApplicationServices
import Foundation
import LiveCheckCore

/// TT.maxrestore's full-screen steps (MAXRESTORE): the copy's project window enters and leaves macOS full screen by
/// its `AXFullScreen` attribute (the green button's action), only while it lies on a screen other than the main one,
/// so the person's main display never changes Space. On a GitHub-hosted runner (one screen, nobody at it) the main
/// screen is allowed (`allowsMainScreen`).
@MainActor
struct TermTabFullScreenSteps {
    let driver: TermTabDriver

    /// A throwaway GitHub-hosted runner: its only screen is nobody's.
    static var allowsMainScreen: Bool {
        let environment = ProcessInfo.processInfo.environment
        return environment["RUNNER_ENVIRONMENT"] == "github-hosted" && environment["GITHUB_ACTIONS"] == "true"
    }

    /// Where the window is: "secondary display N" / "MAIN display N", and whether full screen may be used there (a
    /// secondary screen, or any on a hosted runner).
    func placement(of window: AXElement) -> (isAllowed: Bool, readout: String) {
        guard let frame = TerminalAX.frame(of: window), let found = ScreenReader.screen(holding: frame) else {
            return (false, "no frame or screen")
        }
        let isMain = found.screen.displayID == ScreenReader.mainID()
        let hosted = Self.allowsMainScreen ? " (hosted runner)" : ""
        let readout = "\(isMain ? "MAIN" : "secondary") display \(found.screen.displayID), \(found.all.count) "
            + "screens\(hosted)"
        return ((!isMain && found.all.count > 1) || Self.allowsMainScreen, readout)
    }

    /// Enters full screen when the window is on a secondary screen; `false` (with a verdict) otherwise.
    func enter(_ verdict: inout TerminalVerdict) async throws -> Bool {
        let window = try driver.terminal.window()
        let before = placement(of: window)
        verdict.require(
            before.isAllowed, "the copy's window is on a secondary screen (or the hosted runner's)",
            seen: before.readout
        )
        guard before.isAllowed else { return false } // Never full screen on the person's main display.
        try driver.context.gate.setAttribute("AXFullScreen", to: kCFBooleanTrue, on: window)
        let entered = try await Waiter.until(timeout: Timing.fullScreenWait) { TerminalAX.isFullScreen(window) }
        try await Waiter.pause(Timing.fullScreenSettle)
        let after = placement(of: window)
        verdict.require(
            entered && after.isAllowed, "the window enters full screen on that screen",
            seen: "\(entered ? "full screen" : "not full screen"), \(after.readout)"
        )
        return entered && after.isAllowed
    }

    /// After the relaunch: the restored window is in full screen again, on a secondary screen.
    func requireRestored(_ verdict: inout TerminalVerdict) async throws {
        let window = try driver.terminal.window()
        let back = try await Waiter.until(timeout: Timing.termTabRestoreWait) { TerminalAX.isFullScreen(window) }
        try await Waiter.pause(Timing.fullScreenSettle)
        let screenNow = placement(of: window)
        verdict.require(
            back && screenNow.isAllowed, "after the relaunch: still in full screen, on that screen",
            seen: "\(back ? "full screen" : "not full screen"), \(screenNow.readout)"
        )
    }

    /// Leaves full screen as a step (order 2: maximize first, then full screen); `true` once out of it.
    func leaveStep(_ verdict: inout TerminalVerdict) async throws -> Bool {
        let window = try driver.terminal.window()
        try driver.context.gate.setAttribute("AXFullScreen", to: kCFBooleanFalse, on: window)
        let left = try await Waiter.until(timeout: Timing.fullScreenWait) { !TerminalAX.isFullScreen(window) }
        try await Waiter.pause(Timing.fullScreenSettle)
        verdict.require(left, "the window leaves full screen", seen: left ? "left" : "still full screen")
        return left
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
