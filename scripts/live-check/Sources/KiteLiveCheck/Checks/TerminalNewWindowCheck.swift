import ApplicationServices
import Foundation
import LiveCheckCore

/// R: in-sync and ahead in one window (opened by path). Settings > General > "Open projects in" = "New window"
/// (radio, checked in `projects.openTarget`). ⌘O + open panel: third opens in a second window; ⌘O in-sync again:
/// the first window comes forward with in-sync shown (still two windows). "Current window" chosen again. Quit
/// (Terminate answered) and launch the copy by path: the same windows come back (per window: its tiles and its
/// shown project), no Welcome window. Quit again and launch it with fixtures/open-later/one (as `open -a <copy>
/// <folder>` does): still two windows, and "one" joins the first window (the one with in-sync and ahead). The Dock
/// drop is the catalog's manual part.
struct TerminalNewWindowCheck: Check {
    let id = "R"

    func run(_ context: CheckContext) async throws -> CheckOutcome {
        let driver = TerminalDriver(context: context)
        let inSync = FixtureContents.inSyncRepo
        return try await driver.session(cleanup: {
            await driver.logging("Open projects in: Current window") { try await setTarget(.currentWindow, driver) }
        }, { verdict in
            try await driver.open(inSync)
            try await driver.open(FixtureContents.aheadRepo)
            try await setTarget(.newWindow, driver)
            try await driver.openWithPanel(FixtureContents.third)
            verdict.require(
                driver.workspace.projectWindows.count == 2,
                "⌘O third opens a new window",
                seen: windows(driver).joined(separator: " + ")
            )
            try await driver.openWithPanel(inSync)
            let first = (try? driver.tileNames()) ?? []
            // try?: no front window is reported by the requirement below.
            verdict.require(
                driver.workspace.projectWindows.count == 2 && first.contains(FixtureContents.aheadRepo),
                "⌘O in-sync again brings the first window forward with in-sync shown",
                seen: "front tiles \(first); \(windows(driver).joined(separator: " + "))"
            )
            try await setTarget(.currentWindow, driver)
            try await relaunchRestores(driver, &verdict)
            try await openLater(driver, &verdict)
        })
    }

    /// Per project window: "tiles | shown", sorted (window order is not part of the expectation).
    private func windows(_ driver: TerminalDriver) -> [String] {
        driver.workspace.projectWindows.map { window in
            let tiles = driver.workspace.tiles(in: window).compactMap(\.label)
            return "\(tiles.joined(separator: ",")) | \(window.title ?? "?")"
        }.sorted()
    }

    private func relaunchRestores(_ driver: TerminalDriver, _ verdict: inout TerminalVerdict) async throws {
        let before = windows(driver)
        try await driver.workspace.quitCleanly()
        try await driver.context.relaunch()
        _ = try await Waiter.until(timeout: Timing.projectOpenTimeout) { windows(driver) == before }
        _ = await driver.context.screenshot()
        let after = windows(driver)
        let welcome = driver.app.windows.contains { $0.identifier == V1Labels.welcomeIdentifier }
        verdict.require(
            after == before && !welcome,
            "after quit and launch the windows come back, no Welcome",
            seen: "before \(before), after \(after), Welcome \(welcome ? "still shown" : "closed")"
        )
    }

    private func openLater(_ driver: TerminalDriver, _ verdict: inout TerminalVerdict) async throws {
        let one = "\(FixtureContents.openLater)/\(FixtureContents.openLaterFolders[0])"
        let name = TerminalDriver.name(of: one)
        try await driver.workspace.quitCleanly()
        try await driver.context.relaunch(opening: [driver.context.fixture(one)])
        let holder: () -> AXElement? = {
            driver.workspace.projectWindows.first { driver.workspace.tile(name, in: $0) != nil }
        }
        _ = try await Waiter.until(timeout: Timing.projectOpenTimeout) { holder() != nil }
        let tiles = holder().map { driver.workspace.tiles(in: $0).compactMap(\.label) } ?? []
        verdict.require(
            driver.workspace.projectWindows.count == 2 && tiles.contains(FixtureContents.inSyncRepo)
                && tiles.contains(FixtureContents.aheadRepo),
            "launched with open-later/one: it restores and \(name) joins the first window",
            seen: windows(driver).joined(separator: " + ")
        )
    }

    private enum Target {
        case currentWindow, newWindow
    }

    /// Chooses "Open projects in" in Settings > General and checks the stored value.
    private func setTarget(_ target: Target, _ driver: TerminalDriver) async throws {
        let title = target == .newWindow ? TerminalLabels.newWindow : TerminalLabels.currentWindow
        let window = try await driver.openSettings()
        _ = try await driver.showTab(
            TerminalLabels.generalTab,
            in: window,
            ready: AXQuery(role: kAXRadioButtonRole, title: title)
        )
        try await driver.choose(title, in: window)
        let stored = target == .newWindow ? "newWindow" : "currentWindow"
        let prefs = try await driver.waitForPrefs { $0.string(TerminalLabels.openTargetKey) == stored }
        driver.context.log("projects.openTarget = \(prefs.string(TerminalLabels.openTargetKey) ?? "unset")")
        try await driver.closeSettings()
    }
}
