import ApplicationServices
import Foundation
import LiveCheckCore

/// L2.term.pill (FR-TERM-87, KX-05), in-sync on the Kite engine (the only engine with AX text; SwiftTerm has no pill).
/// (1) At the bottom, 50 numbered lines arrive: no "New output" button. (2) 200 lines, `sleep 8`, 40 more: after the
/// first burst ⌘PgUp (posted to the PID) moves the view up; when the second burst arrives the pill (AX button
/// "New output", help "Scroll to the bottom…") shows inside the terminal's bottom half, centred, and the view stays
/// put. (3) AXPress on the pill (its accessibility press = the click's action): the newest line is in view, the pill
/// is gone and the keyboard is still in the terminal. Evidence: a window crop and an AX readout at each step.
struct L2PillCheck: Check {
    let id = "L2.term.pill"

    static let bottomPrefix = "L2R-"
    static let firstPrefix = "L2P-"
    static let secondPrefix = "L2Q-"

    static var burstsCommand: String {
        L2TermDriver.numbered(firstPrefix, Limits.l2PillFirstBurst) + "; sleep \(Timing.l2PillPauseArgument); "
            + L2TermDriver.numbered(secondPrefix, Limits.l2PillSecondBurst)
    }

    func run(_ context: CheckContext) async throws -> CheckOutcome {
        let driver = L2TermDriver(context: context)
        let evidence = L2TermEvidence(context: context)
        return try await driver.terminal.session(cleanup: { await driver.t43.finishClean() }, { verdict in
            try await driver.terminal.openKite([FixtureContents.inSyncRepo])
            try await noPillAtTheBottom(driver, evidence, &verdict)
            try await driver.workspace.run(Self.burstsCommand)
            let first = try await driver.waitForView(Self.firstPrefix, timeout: Timing.l2OutputWait) {
                $0.shows(Limits.l2PillFirstBurst)
            }
            verdict.require(first.shows(Limits.l2PillFirstBurst), "the first burst shows", seen: first.summary)
            try await driver.press(.pageUp)
            let up = try await driver.waitForView(Self.firstPrefix) { first.isOnePage(below: $0) }
            verdict.require(first.isOnePage(below: up), "⌘PgUp moved the view up a page", seen: up.summary)
            try await pillShows(driver, evidence, scrolled: up, &verdict)
            try await pressPill(driver, evidence, &verdict)
        })
    }

    private func noPillAtTheBottom(
        _ driver: L2TermDriver, _ evidence: L2TermEvidence, _ verdict: inout TerminalVerdict
    ) async throws {
        try await driver.workspace.run(L2TermDriver.numbered(Self.bottomPrefix, Limits.l2BottomBurst))
        let bottom = try await driver.waitForView(Self.bottomPrefix, timeout: Timing.l2OutputWait) {
            $0.shows(Limits.l2BottomBurst)
        }
        try await Waiter.pause(Timing.l2NoPillSettle)
        let pill = driver.pill()
        verdict.require(
            bottom.shows(Limits.l2BottomBurst) && pill == nil,
            "output at the bottom shows no pill",
            seen: "\(bottom.summary), pill \(TerminalAX.describe(pill))"
        )
        await verdict.note(evidence.record("output at the bottom", [
            "view: \(bottom.summary)", "pill: \(TerminalAX.describe(pill))", "text:", driver.workspace.terminalText,
        ]))
    }

    private func pillShows(
        _ driver: L2TermDriver, _ evidence: L2TermEvidence, scrolled up: L2ScrollView, _ verdict: inout TerminalVerdict
    ) async throws {
        var pill: AXElement?
        _ = try await Waiter.until(timeout: Timing.l2PillWait) {
            pill = driver.pill()
            return pill != nil
        }
        let held = driver.view(Self.firstPrefix)
        let pillFrame = pill.flatMap(TerminalAX.frame(of:))
        let area = driver.terminalFrame()
        verdict.require(
            pill != nil,
            "the pill shows when output arrives below the view",
            seen: TerminalAX.describe(pill)
        )
        verdict.require(pill?.help == L2Labels.newOutputHelp, "its help", seen: pill?.help ?? "none")
        verdict.require(held == up, "the view stays put while output arrives", seen: held.summary)
        verdict.require(
            L2Place.isBottomCentre(pillFrame, in: area),
            "it sits at the bottom centre of the terminal",
            seen: "pill \(pillFrame.map(TerminalGeometry.describe) ?? "none"), terminal "
                + (area.map(TerminalGeometry.describe) ?? "none")
        )
        await verdict.note(evidence.record("pill shown", [
            "pill: \(TerminalAX.describe(pill)), help \(pill?.help ?? "none")",
            "pill frame: \(pillFrame.map(TerminalGeometry.describe) ?? "none")",
            "terminal frame: \(area.map(TerminalGeometry.describe) ?? "none")",
            "view: \(held.summary)", "text:", driver.workspace.terminalText,
        ]))
    }

    private func pressPill(
        _ driver: L2TermDriver, _ evidence: L2TermEvidence, _ verdict: inout TerminalVerdict
    ) async throws {
        guard let pill = driver.pill() else { return }
        try driver.context.gate.press(pill)
        let live = try await driver.waitForView(Self.secondPrefix) {
            $0.shows(Limits.l2PillSecondBurst) && driver.pill() == nil
        }
        let gone = driver.pill() == nil
        verdict.require(live.shows(Limits.l2PillSecondBurst), "pressing it shows the newest line", seen: live.summary)
        verdict.require(gone, "the pill is gone", seen: TerminalAX.describe(driver.pill()))
        let focused = driver.terminalHasFocus()
        verdict.require(focused, "the keyboard stays in the terminal", seen: "terminal focused \(focused)")
        await verdict.note(evidence.record("after pressing the pill", [
            "view: \(live.summary)", "pill: \(TerminalAX.describe(driver.pill()))", "terminal focused: \(focused)",
            "text:", driver.workspace.terminalText,
        ]))
    }
}
