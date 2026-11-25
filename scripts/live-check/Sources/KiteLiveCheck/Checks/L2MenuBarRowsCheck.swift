import Foundation
import LiveCheckCore

/// L2.ai.rows (FR-TERM-84): with `L2SessionsSetup`'s three stubs and a plain shell, the status item's label counts
/// "3 AI sessions, 1 needs you"; the panel (AXPress on the item) lists exactly the three agent tabs in FR-TERM-84's
/// order (`L2MenuBarPlan.expectedOrder`: beta first, it needs the user; then alpha and gamma in tab order), each with
/// its agent, project, state (from the bell, the title glyph and output recency: the facts of FR-TERM-89 are
/// L2.ai.facts), a time and "branch main"; both group headers show. The panel is opened again (at most
/// `Limits.menuBarPanelOpens` times) while the states are not there yet: each open recomputes the rows.
struct L2MenuBarRowsCheck: Check {
    let id = "L2.ai.rows"

    func run(_ context: CheckContext) async throws -> CheckOutcome {
        let setup = L2SessionsSetup(context: context)
        let menuBar = L2MenuBarDriver(context: context)
        return try await setup.t43.terminal.session(cleanup: {
            await menuBar.closePanelIfShown()
            await setup.tearDown()
        }, { verdict in
            try await setup.setUp()
            let counted = try await menuBar.waitForStatus(sessions: 3, needing: 1)
            verdict.require(
                counted, "the status item's label counts the sessions",
                seen: menuBar.statusLabel ?? "no status item"
            )
            let rows = try await rowsWithStates(menuBar)
            try await judge(rows, menuBar, context, &verdict)
        })
    }

    /// The rows once every expected state shows (or the last reading after the allowed opens).
    @MainActor
    private func rowsWithStates(_ menuBar: L2MenuBarDriver) async throws -> [L2MenuBarRow] {
        var rows: [L2MenuBarRow] = []
        for open in 1 ... Limits.menuBarPanelOpens {
            try await menuBar.openPanel()
            _ = try await Waiter.until(timeout: Timing.menuBarSessionsWait) {
                rows = menuBar.rows().map(\.row)
                return Self.statesMatch(rows)
            }
            if Self.statesMatch(rows) || open == Limits.menuBarPanelOpens {
                return rows
            }
            await menuBar.closePanelIfShown()
            try await Waiter.pause(Timing.menuBarOutputQuiet)
        }
        return rows
    }

    static func statesMatch(_ rows: [L2MenuBarRow]) -> Bool {
        rows.count == L2SessionsSetup.sessions.count
            && rows.allSatisfy { L2SessionsSetup.states[$0.name] == $0.state }
    }

    @MainActor
    private func judge(
        _ rows: [L2MenuBarRow], _ menuBar: L2MenuBarDriver, _ context: CheckContext, _ verdict: inout TerminalVerdict
    ) async throws {
        let expected = L2MenuBarPlan.expectedOrder(L2SessionsSetup.sessions, rail: L2SessionsSetup.rail)
        verdict.require(
            rows.map(\.name) == expected,
            "rows: only the agent tabs, Needs-you first, then tab order",
            seen: rows.map(\.name).joined(separator: ", ")
        )
        for session in L2SessionsSetup.sessions {
            let row = rows.first { $0.name == session.name }
            let state = L2SessionsSetup.states[session.name] ?? "?"
            let holds = row?.agent == session.kind.menuBarName && row?.project == session.project
                && row?.state == state && row?.time != nil && row?.branch == FixtureContents.branch
            verdict.require(
                holds,
                "\(session.name): \(session.kind.menuBarName) in \(session.project), \(state), "
                    + "a time, branch \(FixtureContents.branch)",
                seen: row?.summary ?? "no row"
            )
        }
        let texts = menuBar.panelTexts()
        let headers = L2SessionsSetup.rail.filter { texts.contains($0) }
        verdict.require(
            headers.count == L2SessionsSetup.rail.count,
            "both group headers show",
            seen: headers.joined(separator: ", ")
        )
        try await record(menuBar, context, &verdict)
    }

    @MainActor
    private func record(
        _ menuBar: L2MenuBarDriver,
        _ context: CheckContext,
        _ verdict: inout TerminalVerdict
    ) async throws {
        let evidence = L2Evidence(context: context)
        let crop = await evidence.capture(windowHolding: menuBar.panel.flatMap(TerminalAX.frame(of:)))
        let item = await evidence.capture(windowHolding: menuBar.statusItem.flatMap(TerminalAX.frame(of:)))
        let readout = evidence.readout(
            ["status item: \(menuBar.statusLabel ?? "none")"]
                + menuBar.rows().map { "row: \($0.element.label ?? "")" }
                + menuBar.panelTexts().map { "panel text: \($0)" }
        )
        verdict.note("panel crop \(crop), status item crop \(item), readout \(readout)")
        let network = await NetworkProbe(tools: context.tools).sample(pid: context.pid)
        verdict.require(
            !network.hasSockets && !network.isUnreadable, "no internet socket in the copy's tree while three stubs run",
            seen: network.summary
        )
    }
}
