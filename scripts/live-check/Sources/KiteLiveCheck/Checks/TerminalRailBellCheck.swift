import Foundation
import LiveCheckCore

/// M: in-sync and ahead in one window. In in-sync `sleep 2; printf '\a'`, then the ahead tile at once: within the
/// bell wait the in-sync tile's value says "a terminal needs you" (the rail's badge; step 50 A3,
/// `projectRail.accessibility.needsYou`, before "terminal bell rang"). Pressing the in-sync tile: the tile's mark and
/// the in-sync pill's mark ("Needs you" or "Bell rang") are all gone. The badge's place (top-left corner of the
/// tile) is drawn, not an AX property: a screenshot is taken while it shows.
struct TerminalRailBellCheck: Check {
    let id = "M"

    func run(_ context: CheckContext) async throws -> CheckOutcome {
        let driver = TerminalDriver(context: context)
        let inSync = FixtureContents.inSyncRepo
        return try await driver.session { verdict in
            try await driver.openKite([inSync, FixtureContents.aheadRepo])
            try await driver.select(inSync)
            try context.gate.requireActiveCopy("clearing a bell's mark by showing the project")
            try await driver.type(TerminalBellCheck.delayedBell(Timing.terminalBellDelayArgument))
            // The keys are posted to the copy's event queue, the tile press is an Accessibility action the copy may
            // serve first: pressed at once, the ahead tile hid in-sync's terminal before its Return arrived, and the
            // Return went nowhere (hosted run 47397990396: the command sat at the prompt). The press waits for the
            // command to run, as a person's click comes after their Return.
            let started = try await Waiter.until(timeout: Timing.terminalOutputTimeout) {
                try await bellSleepRuns(driver)
            }
            let tail = driver.workspace.terminalText.suffix(Self.shownTail)
            verdict.require(
                started,
                "the typed sleep runs in in-sync before ahead is pressed",
                seen: started ? "running" : "not running; terminal: \(tail)"
            )
            guard started else { return }
            try await driver.select(FixtureContents.aheadRepo)
            let window = try driver.window()
            let rang = try await Waiter.until(timeout: Timing.terminalBellWait) {
                driver.workspace.tileState(inSync, in: window)?.attention == .needsYou
            }
            verdict.require(
                rang,
                "the in-sync tile gets the badge \"\(V1Labels.needsYou)\"",
                seen: driver.workspace.tile(inSync, in: window)?.valueText ?? "no tile"
            )
            _ = await context.screenshot()
            try await driver.select(inSync)
            let cleared = try await Waiter.until(timeout: Timing.terminalUIWait) {
                driver.workspace.tileState(inSync, in: window)?.hasAttentionMark == false
                    && !driver.pills(in: window).contains { TerminalText.pillHasMark(TerminalAX.ownTexts($0)) }
            }
            let pills = driver.pills(in: window)
                .map { TerminalAX.ownTexts($0).compactMap(\.self).joined(separator: " ") }
            verdict.require(
                cleared,
                "pressing in-sync clears the badge and the tab's mark",
                seen: "tile \(driver.workspace.tile(inSync, in: window)?.valueText ?? "?"), pills \(pills)"
            )
        }
    }

    /// How much of the terminal's text a failed start shows.
    private static let shownTail = 160

    /// Whether the bell command's `sleep` runs under the copy (read-only `ps`).
    private func bellSleepRuns(_ driver: TerminalDriver) async throws -> Bool {
        let command = "sleep \(Timing.terminalBellDelayArgument)"
        return try await driver.workspace.processTree().descendants(of: driver.context.pid)
            .contains { $0.arguments == command }
    }
}
