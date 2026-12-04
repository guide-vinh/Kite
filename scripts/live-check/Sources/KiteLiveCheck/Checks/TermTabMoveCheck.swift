import Foundation
import LiveCheckCore

/// TT.move (TERMTAB, terminal layout mode): in-sync on the Kite engine, one tab. The shell prints its PID, then a loop
/// prints numbered lines; while it prints, ⌃⌘T shows the terminals as tabs (output keeps arriving in the editor area,
/// the panel hidden), the editor strip's Maximize button fills the window with the editor area and restores it, and
/// the strip's "Show Terminals in Panel" button moves it back.
/// The loop ends, the shell prints the same PID (still a descendant of the copy), and ⌘Home shows the loop's line 1
/// with the prompt above it (scrollback intact).
struct TermTabMoveCheck: Check {
    let id = "TT.move"

    private static let prefix = TermTabLabels.loopPrefix

    func run(_ context: CheckContext) async throws -> CheckOutcome {
        let driver = TermTabDriver(context: context)
        return try await driver.terminal.session(cleanup: {
            await driver.l2.t43.finishClean()
        }, { verdict in
            try await driver.terminal.openKite([FixtureContents.inSyncRepo])
            let before = try await driver.shellPID()
            verdict.require(before != nil, "the shell prints its PID", seen: before.map(String.init) ?? "none")
            guard let before else { return }
            try await driver.workspace.run(
                TermTabReading.loopCommand(count: Limits.termTabLoopLines, pause: Timing.termTabLoopPauseArgument)
            )
            let started = try await driver.l2.waitForView(Self.prefix, timeout: Timing.l2OutputWait) {
                ($0.shownNumbers.last ?? 0) >= Limits.termTabMoveAfterLine
            }
            verdict.note("before the move: \(started.summary)")
            try await moveUpAndBack(driver, from: started, &verdict)
            try await checkSession(driver, pid: before, &verdict)
        })
    }

    /// ⌃⌘T up (output keeps arriving in the editor area), Maximize and back, then the strip's button to the panel.
    @MainActor
    private func moveUpAndBack(
        _ driver: TermTabDriver, from started: L2ScrollView, _ verdict: inout TerminalVerdict
    ) async throws {
        try await driver.pressMove()
        let up = try await driver.waitForPlacement(top: 1, panel: 0)
        verdict.require(up, "⌃⌘T moves the tab into the editor area's strip", seen: driver.placement())
        guard up else { return }
        let last = started.shownNumbers.last ?? 0
        let flowing = try await driver.l2.waitForView(Self.prefix, timeout: Timing.l2OutputWait) {
            ($0.shownNumbers.last ?? 0) > last
        }
        verdict.require(
            (flowing.shownNumbers.last ?? 0) > last, "the output keeps arriving in the editor area",
            seen: flowing.summary
        )
        _ = await driver.context.screenshot()
        try await maximizeAndRestore(driver, &verdict)
        let pressed = try driver.pressButton(TermTabLabels.moveToPanelAction, inEditorStrip: true)
        verdict.require(pressed, "the editor strip shows \"\(TermTabLabels.moveToPanelAction)\"", seen: "\(pressed)")
        let back = try await driver.waitForPlacement(top: 0, panel: 1)
        verdict.require(back, "the strip's button moves it back to the panel", seen: driver.placement())
        _ = await driver.context.screenshot()
    }

    /// The editor strip's Maximize button: the editor area alone (the sidebar's Files segment gone), then the same
    /// button restores the layout (Files back).
    @MainActor
    private func maximizeAndRestore(_ driver: TermTabDriver, _ verdict: inout TerminalVerdict) async throws {
        let pressed = try driver.pressButton(TermTabLabels.maximizeButton, inEditorStrip: true)
        verdict.require(pressed, "the editor strip shows Maximize for its terminal", seen: "\(pressed)")
        guard pressed else { return }
        let alone = try await Waiter.until(timeout: Timing.termTabMoveWait) { !driver.showsSidebar() }
        verdict.require(alone, "Maximize hides the sidebar (the editor area alone)", seen: alone ? "hidden" : "shown")
        _ = await driver.context.screenshot()
        _ = try driver.pressButton(TermTabLabels.maximizeButton, inEditorStrip: true)
        let restored = try await Waiter.until(timeout: Timing.termTabMoveWait) { driver.showsSidebar() }
        verdict.require(restored, "the same button restores the layout", seen: restored ? "sidebar back" : "hidden")
    }

    /// The loop ended, the PID is the same and descends from the copy, and the scrollback still has line 1.
    @MainActor
    private func checkSession(_ driver: TermTabDriver, pid: Int32, _ verdict: inout TerminalVerdict) async throws {
        let end = try await driver.l2.waitForView(Self.prefix, timeout: Timing.termTabLoopWait) {
            $0.shows(Limits.termTabLoopLines)
        }
        verdict.require(end.shows(Limits.termTabLoopLines), "the loop prints its last line", seen: end.summary)
        let after = try await driver.shellPID()
        verdict.require(
            after == pid, "the shell's PID is unchanged",
            seen: "before \(pid), after \(after.map(String.init) ?? "none")"
        )
        let alive = try await driver.descendsFromCopy(pid)
        verdict.require(alive, "the shell still descends from the copy", seen: alive ? "yes" : "not in its tree")
        try await driver.l2.press(.top)
        let top = try await driver.l2.waitForView(Self.prefix) { $0.isAtTop(first: 1) }
        verdict.require(top.isAtTop(first: 1), "⌘Home shows the loop's line 1 (scrollback intact)", seen: top.summary)
        try await driver.l2.press(.bottom)
        await driver.terminal.captureProjectWindow()
    }
}
