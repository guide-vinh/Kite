import CoreGraphics
import Foundation
import LiveCheckCore

/// N: in-sync (Kite engine). The header's Maximize Terminal button (AXPress): the rail is gone and the terminal
/// covers most of the window; pressed again, every layout frame (window, rail, terminal, every split pane) is back
/// within rounding. Then ⌃⌘F (full screen), ⇧⌘' (the default JetBrains key; Kite classic's ⇧⌘↩ is not pressed) to
/// maximize and again to restore, ⌃⌘F to leave; and maximize first, then ⌃⌘F: maximized in full screen; ⌃⌘F, then
/// restore. Both ways only the terminal shows (rail gone, terminal covering the full-screen window). Full screen
/// is read from the window's `AXFullScreen`.
struct TerminalMaximizeCheck: Check {
    let id = "N"
    /// The default JetBrains keymap's Maximize Terminal key.
    static let toggleKey = KeyStroke(.quote, [.command, .shift])

    func run(_ context: CheckContext) async throws -> CheckOutcome {
        let driver = TerminalDriver(context: context)
        return try await driver.session(cleanup: { await driver.leaveFullScreenAndMaximize() }, { verdict in
            try await driver.openKite([FixtureContents.inSyncRepo])
            let window = try driver.window()
            let before = driver.layout(of: window)
            try await driver.pressMaximize(in: window, expecting: true)
            let terminal = TerminalAX.describe(driver.workspace.terminal(in: window))
            verdict.note("maximized by the button: rail gone, terminal \(terminal)")
            _ = await context.screenshot()
            try await driver.pressMaximize(in: window, expecting: false)
            let changed = TerminalDriver.changed(before, driver.layout(of: window))
            verdict.require(
                changed.isEmpty,
                "pressed again, the layout is exactly as before",
                seen: changed.isEmpty ? "\(before.count) frames equal" : "changed: \(changed)"
            )
            try await fullScreenThenKey(driver, window, &verdict)
            try await driver.toggleFullScreen(window, to: false)
            try await maximizeThenFullScreen(driver, window, &verdict)
            let final = TerminalDriver.changed(before, driver.layout(of: window))
            verdict.require(
                final.isEmpty,
                "after both ways, the layout is as at the start",
                seen: final.isEmpty ? "frames equal" : "changed: \(final)"
            )
        })
    }

    /// ⌃⌘F, then ⇧⌘' maximizes and ⇧⌘' again restores, in full screen.
    private func fullScreenThenKey(
        _ driver: TerminalDriver,
        _ window: AXElement,
        _ verdict: inout TerminalVerdict
    ) async throws {
        let toggleKey = Self.toggleKey
        try await driver.toggleFullScreen(window, to: true)
        try await driver.context.gate.send(toggleKey)
        let keyMaximized = try await Waiter.until(timeout: Timing.terminalUIWait) { driver.isMaximized(window) }
        verdict.require(
            keyMaximized,
            "full screen, then ⇧⌘': only the terminal shows",
            seen: describe(driver, window)
        )
        _ = await driver.context.screenshot()
        try await driver.context.gate.send(toggleKey)
        let keyRestored = try await Waiter.until(timeout: Timing.terminalUIWait) { !driver.isMaximized(window) }
        verdict.require(keyRestored, "⇧⌘' again restores in full screen", seen: describe(driver, window))
    }

    private func maximizeThenFullScreen(
        _ driver: TerminalDriver,
        _ window: AXElement,
        _ verdict: inout TerminalVerdict
    ) async throws {
        try await driver.pressMaximize(in: window, expecting: true)
        try await driver.toggleFullScreen(window, to: true)
        verdict.require(
            driver.isMaximized(window) && TerminalAX.isFullScreen(window),
            "maximize first, then ⌃⌘F: only the terminal shows in full screen",
            seen: describe(driver, window)
        )
        _ = await driver.context.screenshot()
        try await driver.toggleFullScreen(window, to: false)
        try await driver.pressMaximize(in: window, expecting: false)
    }

    private func describe(_ driver: TerminalDriver, _ window: AXElement) -> String {
        let rail = driver.workspace.rail(in: window) == nil ? "no rail" : "rail shown"
        let terminal = TerminalAX.describe(driver.workspace.terminal(in: window))
        let screen = TerminalAX.isFullScreen(window) ? "full screen" : "not full screen"
        return "\(rail), terminal \(terminal) in window \(TerminalAX.describe(window)), \(screen)"
    }
}
