import Foundation
import LiveCheckCore

/// M: in-sync and ahead in one window. In in-sync `sleep 2; printf '\a'`, then the ahead tile at once: within the
/// bell wait the in-sync tile's value says "terminal bell rang" (the rail's bell badge). Pressing the in-sync tile:
/// the tile's bell and the in-sync pill's "Bell rang" mark are both gone. The badge's place (top-left corner of the
/// tile) is drawn, not an AX property: a screenshot is taken while it shows.
struct TerminalRailBellCheck: Check {
    let id = "M"

    func run(_ context: CheckContext) async throws -> CheckOutcome {
        let driver = TerminalDriver(context: context)
        let inSync = FixtureContents.inSyncRepo
        return try await driver.session { verdict in
            try await driver.openKite([inSync, FixtureContents.aheadRepo])
            try await driver.select(inSync)
            try await driver.type(TerminalBellCheck.delayedBell(Timing.terminalBellDelayArgument))
            try await driver.select(FixtureContents.aheadRepo)
            let window = try driver.window()
            let rang = try await Waiter.until(timeout: Timing.terminalBellWait) {
                driver.workspace.tileState(inSync, in: window)?.hasBellMark == true
            }
            verdict.require(
                rang,
                "the in-sync tile gets the bell badge",
                seen: driver.workspace.tile(inSync, in: window)?.valueText ?? "no tile"
            )
            _ = await context.screenshot()
            verdict.person("the badge sits in the tile's top-left corner: drawn, not an AX property (screenshot)")
            try await driver.select(inSync)
            let cleared = try await Waiter.until(timeout: Timing.terminalUIWait) {
                driver.workspace.tileState(inSync, in: window)?.hasBellMark == false
                    && !driver.pills(in: window).contains { TerminalText.pillHasBell(TerminalAX.ownTexts($0)) }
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
