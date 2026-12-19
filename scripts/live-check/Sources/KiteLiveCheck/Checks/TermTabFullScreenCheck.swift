import ApplicationServices
import Foundation
import LiveCheckCore

/// TT.fullscreen (FSBAND): the tab strips in full screen. in-sync in full screen (⌃⌘F, or `AXFullScreen` as N does):
/// the panel header's pill and Maximize Terminal button; maximized, the maximized header's pill and button; in Tabs
/// mode (⌃⌘T), the editor strip's terminal tab. Each must lie inside the window, take an Accessibility hit test at
/// its centre and have no other window of the copy over it (`FullScreenStrip`); a screenshot each. Then back to
/// Split mode and out of full screen.
struct TermTabFullScreenCheck: Check {
    let id = "TT.fullscreen"

    func run(_ context: CheckContext) async throws -> CheckOutcome {
        let driver = TermTabDriver(context: context)
        return try await driver.terminal.session(cleanup: {
            await driver.terminal.leaveFullScreenAndMaximize()
            await driver.l2.t43.deletePref(TermTabLabels.layoutModePref)
            await driver.l2.t43.finishClean()
        }, { verdict in
            await driver.l2.t43.deletePref(TermTabLabels.layoutModePref) // Start in Split mode.
            try await driver.terminal.openKite([FixtureContents.inSyncRepo])
            let window = try driver.terminal.window()
            try await driver.terminal.toggleFullScreen(window, to: true)
            try await panelHeader(driver, window, "full screen", &verdict)
            try await driver.terminal.pressMaximize(in: window, expecting: true)
            try await panelHeader(driver, window, "full screen, terminal maximized", &verdict)
            try await driver.terminal.pressMaximize(in: window, expecting: false)
            try await tabsMode(driver, window, &verdict)
            try await driver.terminal.toggleFullScreen(window, to: false)
        })
    }

    @MainActor
    private func panelHeader(
        _ driver: TermTabDriver,
        _ window: AXElement,
        _ state: String,
        _ verdict: inout TerminalVerdict
    ) async throws {
        let reader = FullScreenStripReader(pid: driver.context.pid)
        let pill = reader.read("panel pill", driver.panelPills().first, in: window)
        let button = reader.read(
            "Maximize Terminal button",
            TerminalAX.button(TerminalLabels.maximizeButton, under: window),
            in: window
        )
        for strip in [pill, button] {
            verdict.require(strip.isClear, "\(state): the \(strip.name) is visible and clickable", seen: strip.readout)
        }
        _ = await driver.context.screenshot()
    }

    @MainActor
    private func tabsMode(_ driver: TermTabDriver, _ window: AXElement, _ verdict: inout TerminalVerdict) async throws {
        try await driver.pressMove()
        let up = try await driver.waitForPlacement(top: 1, panel: 0)
        verdict.require(up, "full screen, ⌃⌘T: the terminal is a tab in the editor strip", seen: driver.placement())
        let reader = FullScreenStripReader(pid: driver.context.pid)
        let tab = reader.read("editor terminal tab", driver.editorTerminalTabs().first, in: window)
        verdict.require(
            tab.isClear,
            "full screen, Tabs mode: the \(tab.name) is visible and clickable",
            seen: tab.readout
        )
        _ = await driver.context.screenshot()
        try await driver.pressMove()
        let back = try await driver.waitForPlacement(top: 0, panel: 1)
        verdict.require(back, "⌃⌘T again: the terminal is back in the panel", seen: driver.placement())
    }
}
