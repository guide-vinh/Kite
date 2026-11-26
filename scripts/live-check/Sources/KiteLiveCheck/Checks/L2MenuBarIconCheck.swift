import ApplicationServices
import Foundation
import LiveCheckCore

/// L2.ai.icon (FR-TERM-83, FR-TERM-86): in in-sync (Kite engine), the copy's status item exists with the setting at
/// its default (on) and reads "<app>: no AI sessions"; the panel then says "No AI sessions running" (closed with
/// Escape). The claude stub solo starts: "1 AI session". A new tab is selected and solo rings its bell (wait cue) in
/// the tab not seen: "1 AI session, 1 needs you". Settings > General's "Show AI sessions in the menu bar" off: the
/// item is gone; on again: it is back with the same label. Each state's status item crop is the evidence for the
/// drawn icon (the catalog's manual part).
struct L2MenuBarIconCheck: Check {
    let id = "L2.ai.icon"

    func run(_ context: CheckContext) async throws -> CheckOutcome {
        let t43 = T43Driver(context: context)
        let stubs = L2StubDriver(context: context, terminal: t43.terminal)
        let menuBar = L2MenuBarDriver(context: context)
        var lines: [String] = []
        return try await t43.terminal.session(cleanup: {
            await menuBar.closePanelIfShown()
            await t43.terminal.logging("menu bar setting back on") { try await setShown(true, t43.terminal) }
            await stubs.quitAll([(.claude, "solo")])
            await t43.finishClean()
        }, { verdict in
            try await t43.terminal.openKite([FixtureContents.inSyncRepo])
            try await expect(menuBar, sessions: 0, needing: 0, "no session", &verdict, &lines)
            try await emptyPanel(menuBar, &verdict)
            try await stubs.start(.claude, name: "solo")
            try await expect(menuBar, sessions: 1, needing: 0, "solo runs", &verdict, &lines)
            try await t43.terminal.newTab()
            try stubs.cue(.wait, "solo")
            try await expect(menuBar, sessions: 1, needing: 1, "solo rang in a tab not seen", &verdict, &lines)
            try await toggle(menuBar, t43.terminal, &verdict, &lines)
            verdict.note("readout \(L2Evidence(context: context).readout(lines))")
        })
    }

    @MainActor
    private func expect(
        _ menuBar: L2MenuBarDriver, sessions: Int, needing: Int, _ moment: String,
        _ verdict: inout TerminalVerdict, _ lines: inout [String]
    ) async throws {
        let matches = try await menuBar.waitForStatus(sessions: sessions, needing: needing)
        let tail = L2MenuBarLabels.iconTail(sessions: sessions, needing: needing)
        let crop = await L2Evidence(context: menuBar.context)
            .capture(windowHolding: menuBar.statusItem.flatMap(TerminalAX.frame(of:)))
        verdict.require(
            matches,
            "\(moment): the status item reads \"<app>: \(tail)\"",
            seen: menuBar.statusLabel ?? "no status item"
        )
        lines.append("\(moment): status item \"\(menuBar.statusLabel ?? "none")\", crop \(crop)")
    }

    @MainActor
    private func emptyPanel(_ menuBar: L2MenuBarDriver, _ verdict: inout TerminalVerdict) async throws {
        try await menuBar.openPanel()
        let empty = try await Waiter.until(timeout: Timing.menuBarPanelWait) {
            menuBar.panelTexts().contains(L2MenuBarLabels.empty)
        }
        let crop = await L2Evidence(context: menuBar.context)
            .capture(windowHolding: menuBar.panel.flatMap(TerminalAX.frame(of:)))
        verdict.require(
            empty,
            "the panel says \"\(L2MenuBarLabels.empty)\"",
            seen: menuBar.panelTexts().prefix(Limits.t43SeenTexts)
                .joined(separator: " | ") + "; crop \(crop)"
        )
        try await menuBar.send(.escape)
        try await verdict.require(menuBar.waitForPanelClosed(), "Escape closes the empty panel", seen: "closed")
    }

    @MainActor
    private func toggle(
        _ menuBar: L2MenuBarDriver, _ terminal: TerminalDriver, _ verdict: inout TerminalVerdict,
        _ lines: inout [String]
    ) async throws {
        try await setShown(false, terminal)
        let gone = try await Waiter.until(timeout: Timing.menuBarPanelWait) { menuBar.statusItem == nil }
        verdict.require(gone, "setting off: the status item is gone", seen: menuBar.statusLabel ?? "no status item")
        try await setShown(true, terminal)
        let back = try await menuBar.waitForStatus(sessions: 1, needing: 1)
        verdict.require(
            back,
            "setting on: the status item is back with its label",
            seen: menuBar.statusLabel ?? "no status item"
        )
        lines.append("setting off: item \(gone ? "gone" : "still there"); on: \"\(menuBar.statusLabel ?? "none")\"")
    }

    /// Settings > General > "Show AI sessions in the menu bar" to `on`, then Settings closed.
    @MainActor
    private func setShown(_ on: Bool, _ terminal: TerminalDriver) async throws {
        let window = try await terminal.openSettings()
        let query = AXQuery(role: kAXCheckBoxRole, label: L2MenuBarLabels.showInMenuBarSwitch)
        _ = try await terminal.showTab(TerminalLabels.generalTab, in: window, ready: query)
        try await terminal.setSwitch(L2MenuBarLabels.showInMenuBarSwitch, on: on, in: window)
        try await terminal.closeSettings()
    }
}
