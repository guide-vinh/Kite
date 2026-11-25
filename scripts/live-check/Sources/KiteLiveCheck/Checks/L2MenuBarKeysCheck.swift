import Foundation
import LiveCheckCore

/// L2.ai.keys (FR-TERM-85, step 52 keyboard): with `L2SessionsSetup`'s sessions, the panel takes the keyboard when it
/// opens (AXPress on the status item; the copy stays the frontmost app throughout, so every key passes the guard).
/// Round 1: ↓ ×4 (from no focus: first, second, third, the end stays) and Return → the panel closes and the row's
/// project shows with its tab selected. Round 2: ↑ ×4 (last, up to the first, the end stays) and Return. Round 3:
/// Escape closes it and the shown project stays. The landing row is computed from the rows read before the keys
/// (`L2MenuBarPlan.focusedIndex`), so the landing proves the moves; the focused element's label is evidence only.
struct L2MenuBarKeysCheck: Check {
    let id = "L2.ai.keys"
    static let presses = 4

    func run(_ context: CheckContext) async throws -> CheckOutcome {
        let setup = L2SessionsSetup(context: context)
        let menuBar = L2MenuBarDriver(context: context)
        return try await setup.t43.terminal.session(cleanup: {
            await menuBar.closePanelIfShown()
            await setup.tearDown()
        }, { verdict in
            try await setup.setUp()
            _ = try await menuBar.waitForStatus(sessions: 3, needing: 1)
            var readout: [String] = []
            try await round(.down, setup, menuBar, &verdict, &readout)
            try await round(.up, setup, menuBar, &verdict, &readout)
            try await escapeRound(setup, menuBar, &verdict, &readout)
            verdict.note("readout \(L2Evidence(context: context).readout(readout))")
        })
    }

    @MainActor
    private func round(
        _ move: L2MenuBarPlan.Move, _ setup: L2SessionsSetup, _ menuBar: L2MenuBarDriver,
        _ verdict: inout TerminalVerdict, _ readout: inout [String]
    ) async throws {
        let rows = try await openWithRows(menuBar)
        readout.append("\(move.rawValue) round rows: " + rows.map(\.name).joined(separator: ", "))
        let landing = Self.landing(move, rows)
        if landing == nil {
            verdict.require(false, "\(move.rawValue) ×\(Self.presses): rows to move over", seen: "\(rows.count) rows")
        }
        guard let landing else { return }
        let focused = try await press(move, menuBar)
        readout += focused
        let crop = await L2Evidence(context: setup.t43.context)
            .capture(windowHolding: menuBar.panel.flatMap(TerminalAX.frame(of:)))
        try await menuBar.send(.returnKey)
        try await judgeLanding(move, landing, setup, menuBar, &verdict)
        verdict.note("\(move.rawValue) round: panel crop before Return \(crop)")
    }

    /// Opens the panel and returns its rows once all sessions show (or the last reading).
    @MainActor
    private func openWithRows(_ menuBar: L2MenuBarDriver) async throws -> [L2MenuBarRow] {
        try await menuBar.openPanel()
        var rows: [L2MenuBarRow] = []
        _ = try await Waiter.until(timeout: Timing.menuBarSessionsWait) {
            rows = menuBar.rows().map(\.row)
            return rows.count == L2SessionsSetup.sessions.count
        }
        return rows
    }

    /// The row the presses end on and where it should land, or `nil` without rows.
    static func landing(_ move: L2MenuBarPlan.Move, _ rows: [L2MenuBarRow]) -> Landing? {
        let moves = Array(repeating: move, count: presses)
        guard let index = L2MenuBarPlan.focusedIndex(after: moves, count: rows.count),
              let target = L2SessionsSetup.target(of: rows[index].name)
        else { return nil }
        return Landing(row: rows[index], project: target.project, tab: target.tab)
    }

    /// The presses, each followed by the focused element's label (evidence).
    @MainActor
    private func press(_ move: L2MenuBarPlan.Move, _ menuBar: L2MenuBarDriver) async throws -> [String] {
        let key: KeyCode = move == .down ? .downArrow : .upArrow
        var lines: [String] = []
        for press in 1 ... Self.presses {
            try await menuBar.send(key)
            lines.append("after \(move.rawValue) \(press): focused \(menuBar.focusedLabel)")
        }
        return lines
    }

    struct Landing {
        let row: L2MenuBarRow
        let project: String
        let tab: Int
    }

    @MainActor
    private func judgeLanding(
        _ move: L2MenuBarPlan.Move, _ target: Landing, _ setup: L2SessionsSetup, _ menuBar: L2MenuBarDriver,
        _ verdict: inout TerminalVerdict
    ) async throws {
        let closed = try await menuBar.waitForPanelClosed()
        let landed = try await Waiter.until(timeout: Timing.switchTimeout) {
            setup.t43.terminal.shows(target.project) && Self.selectedTab(setup.t43) == target.tab
        }
        let selected = Self.selectedTab(setup.t43)
        verdict.require(
            closed && landed,
            "\(move.rawValue) ×\(Self.presses) + Return: the panel closes, \(target.project) shows with "
                + "\(target.row.name)'s tab \(target.tab + 1) selected",
            seen: "panel \(closed ? "closed" : "still shown"), \(target.project) "
                + "\(setup.t43.terminal.shows(target.project) ? "shown" : "not shown"), selected tab "
                + (selected.map { String($0 + 1) } ?? "none")
        )
    }

    /// The selected pill's index, `nil` while no project window or pill is readable (not landed yet).
    @MainActor
    static func selectedTab(_ t43: T43Driver) -> Int? {
        do {
            return try t43.selectedIndex()
        } catch {
            return nil
        }
    }

    @MainActor
    private func escapeRound(
        _ setup: L2SessionsSetup, _ menuBar: L2MenuBarDriver, _ verdict: inout TerminalVerdict,
        _ readout: inout [String]
    ) async throws {
        let before = try setup.t43.terminal.window().title ?? ""
        try await menuBar.openPanel()
        try await menuBar.send(.escape)
        let closed = try await menuBar.waitForPanelClosed()
        let after = try setup.t43.terminal.window().title ?? ""
        verdict.require(
            closed && before == after,
            "Escape closes the panel and the shown project stays",
            seen: "panel \(closed ? "closed" : "still shown"), window \"\(before)\" → \"\(after)\""
        )
        readout.append("escape round: window \"\(before)\" → \"\(after)\"")
    }
}
