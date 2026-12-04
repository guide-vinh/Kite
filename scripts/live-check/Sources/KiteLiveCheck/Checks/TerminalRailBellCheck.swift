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
}
