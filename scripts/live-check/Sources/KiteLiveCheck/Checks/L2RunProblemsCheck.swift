import Foundation
import LiveCheckCore

/// L2.run.problems (FR-RUN-06, -07, -08): after "check" ran to its end (with shell integration: the summary reads
/// "check — Failed (exit 2) · Errors: 1, warnings: 2"; without it, Read Output is pressed and the state reads "Read
/// from the output"), the three problem rows show by their accessibility labels; the gone file's row adds "This file
/// was not found in the project." (label and help). Run Again (AXPress) runs the task in the same tab: no new pill,
/// and the run ends again with the same summary.
struct L2RunProblemsCheck: Check {
    let id = "L2.run.problems"

    func run(_ context: CheckContext) async throws -> CheckOutcome {
        let driver = L2RunDriver(context: context)
        let evidence = L2TermEvidence(context: context)
        return try await driver.terminal.session(cleanup: { await driver.finish() }, { verdict in
            let route = try await driver.runToEnd(&verdict)
            verdict.note("end route: \(route)")
            let expected = L2RunDriver.expectedSummary(route: route)
            verdict.require(driver.summary == expected, "the summary", seen: driver.summary ?? "no summary")
            rows(driver, &verdict)
            await verdict.note(evidence.record("problems", driver.texts))
            try await runAgain(driver, route: route, &verdict)
            await verdict.note(evidence.record("after Run Again", driver.texts))
        })
    }

    private func rows(_ driver: L2RunDriver, _ verdict: inout TerminalVerdict) {
        for problem in L2Fixtures.problems {
            let row = driver.problemRow(problem)
            verdict.require(
                row != nil,
                "a row for \(problem.fileName) \(problem.line):\(problem.column)",
                seen: row?.label ?? "none"
            )
        }
        guard let gone = L2Fixtures.problems.last, let row = driver.problemRow(gone) else { return }
        let says = (row.label ?? "").hasSuffix(L2Labels.unresolvedMissing)
            && (row.help ?? "").contains(L2Labels.unresolvedMissing)
        verdict.require(
            says, "the gone file's row says why it does not open",
            seen: "label \(row.label ?? "none"); help \((row.help ?? "none").debugDescription)"
        )
    }

    private func runAgain(_ driver: L2RunDriver, route: String, _ verdict: inout TerminalVerdict) async throws {
        let before = driver.pillCount()
        guard let window = driver.terminal.workspace.frontWindow,
              let again = TerminalAX.button(L2Labels.runAgain, under: window)
        else {
            verdict.require(false, "a \"\(L2Labels.runAgain)\" button", seen: "none")
            return
        }
        try driver.context.gate.press(again)
        let line = L2Fixtures.problems[0].printed
        let ranTwice = try await driver.terminal.workspace.waitForText(timeout: Timing.l2RunEndWait) { text in
            text.components(separatedBy: line).count - 1 >= 2
        }
        verdict.require(
            ranTwice,
            "Run Again runs the task again in that tab",
            seen: "the first problem line twice \(ranTwice)"
        )
        let routeAgain = try await driver.waitForEnd()
        verdict.note("Run Again: first end route \(route), second \(routeAgain)")
        let after = driver.pillCount()
        verdict.require(after == before, "Run Again uses the same tab", seen: "\(before) → \(after) pills")
        verdict.require(
            driver.summary == L2RunDriver.expectedSummary(route: routeAgain), "the run ends again",
            seen: driver.summary ?? "no summary"
        )
    }
}
