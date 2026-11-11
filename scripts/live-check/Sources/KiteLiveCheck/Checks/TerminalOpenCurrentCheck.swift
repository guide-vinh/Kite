import ApplicationServices
import Foundation
import LiveCheckCore

/// L: Settings > General > "Open projects in" shows "Current window" selected (fresh settings). ⌘O and the open
/// panel open in-sync, then ahead: one project window, rail tiles in-sync and ahead, ahead shown. In ahead `sleep
/// 1000` starts (seen in the process list under the copy) and README.md opens from the file tree (its editor tab).
/// Pressing the in-sync tile, then the ahead tile: the same sleep still runs and the README.md tab is still there.
/// ⌃C ends the sleep (gone from the process list).
struct TerminalOpenCurrentCheck: Check {
    let id = "L"

    func run(_ context: CheckContext) async throws -> CheckOutcome {
        let driver = TerminalDriver(context: context)
        let inSync = FixtureContents.inSyncRepo
        let ahead = FixtureContents.aheadRepo
        return try await driver.session { verdict in
            try await checkSetting(driver, &verdict)
            try await driver.workspace.useKiteEngine()
            try await driver.openWithPanel(inSync)
            try await driver.openWithPanel(ahead)
            let windows = driver.workspace.projectWindows.count
            let tiles = try driver.tileNames()
            verdict.require(
                windows == 1 && tiles == [inSync, ahead] && driver.shows(ahead),
                "one window, rail in-sync and ahead, ahead shown",
                seen: "\(windows) window(s), tiles \(tiles), ahead shown \(driver.shows(ahead))"
            )
            try await driver.type(TerminalDriver.sleepCommand)
            try await verdict.require(driver.waitForSleep(true), "sleep runs in ahead", seen: "process list")
            try await driver.openFromTree(FixtureContents.readmeFile)
            try await driver.select(inSync)
            try await driver.select(ahead)
            _ = await context.screenshot()
            let window = try driver.window()
            try await verdict.require(
                driver.sleepRuns(),
                "after in-sync and back, sleep still runs",
                seen: "process list"
            )
            verdict.require(
                driver.hasEditorTab(FixtureContents.readmeFile, in: window),
                "after in-sync and back, the README.md tab is still there",
                seen: "editor tab bar"
            )
            try await driver.interrupt()
            try await verdict.require(driver.waitForSleep(false), "⌃C stops sleep", seen: "process list")
        }
    }

    /// Settings > General > "Open projects in" has "Current window" selected.
    private func checkSetting(_ driver: TerminalDriver, _ verdict: inout TerminalVerdict) async throws {
        let settings = try await driver.openSettings()
        let current = try await driver.showTab(
            TerminalLabels.generalTab, in: settings,
            ready: AXQuery(role: kAXRadioButtonRole, title: TerminalLabels.currentWindow)
        )
        verdict.require(
            current.valueText == "1",
            "\"Open projects in\" is Current window",
            seen: "Current window value \(current.valueText ?? "none")"
        )
        try await driver.closeSettings()
    }
}
