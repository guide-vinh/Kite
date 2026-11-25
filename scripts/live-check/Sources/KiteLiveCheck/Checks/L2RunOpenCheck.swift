import ApplicationServices
import Foundation
import LiveCheckCore

/// L2.run.open (FR-RUN-08): after "check" ran, a click on a problem row (a mouse click posted to the copy's PID at the
/// row's centre: the row opens on its tap gesture, which has no AX action; the real cursor does not move) opens
/// `Sources/Main.swift` (title "Main.swift — run-sample") with the caret (`AXSelectedTextRange`, read as line:column)
/// at the problem's line and column: 3:5 for the error, 6:9 for the warning. A click on the Gone.swift row opens
/// nothing: the title and the caret stay.
struct L2RunOpenCheck: Check {
    let id = "L2.run.open"

    func run(_ context: CheckContext) async throws -> CheckOutcome {
        let driver = L2RunDriver(context: context)
        let evidence = L2TermEvidence(context: context)
        return try await driver.terminal.session(cleanup: { await driver.finish() }, { verdict in
            let route = try await driver.runToEnd(&verdict)
            verdict.note("end route: \(route)")
            for problem in L2Fixtures.problems.prefix(2) {
                try await opens(problem, driver, &verdict)
                await verdict.note(evidence.record("after clicking \(problem.fileName) \(problem.line)", state(driver)))
            }
            guard let gone = L2Fixtures.problems.last else { return }
            let before = (driver.files.title, caret(driver))
            try await click(gone, driver)
            try await Waiter.pause(Timing.l2NothingOpensSettle)
            let after = (driver.files.title, caret(driver))
            verdict.require(
                after == before, "the gone file's row opens nothing",
                seen: "title \(after.0), caret \(after.1?.description ?? "none") (before \(before.0), "
                    + "\(before.1?.description ?? "none"))"
            )
            await verdict.note(evidence.record("after clicking the gone file's row", state(driver)))
        })
    }

    private func opens(
        _ problem: L2Fixtures.Problem,
        _ driver: L2RunDriver,
        _ verdict: inout TerminalVerdict
    ) async throws {
        try await click(problem, driver)
        let wanted = L2TextPosition(line: problem.line, column: problem.column)
        let title = L2Labels.windowTitle(file: problem.fileName, project: L2RunDriver.project)
        let opened = try await Waiter.until(timeout: Timing.l2FileOpenWait) {
            driver.files.title == title && caret(driver) == wanted
        }
        verdict.require(
            opened, "\(problem.severity) row opens \(problem.fileName) at \(wanted)",
            seen: "title \(driver.files.title), caret \(caret(driver)?.description ?? "none")"
        )
    }

    private func click(_ problem: L2Fixtures.Problem, _ driver: L2RunDriver) async throws {
        guard let row = driver.problemRow(problem), let point = driver.terminal.workspace.centre(of: row)
        else { throw V1CheckError.notFound("the problem row of \(problem.fileName) \(problem.line)") }
        driver.context.log("PID-posted click on the problem row (the real cursor does not move)")
        try await driver.context.gate.click(at: point)
    }

    private func caret(_ driver: L2RunDriver) -> L2TextPosition? {
        guard let window = driver.terminal.workspace.frontWindow,
              let editor = AXSearch.first(
                  AXQuery(role: kAXTextAreaRole, label: EditorLabels.editorTextArea), under: window
              ),
              let range = EditorAX.selectedRange(editor), let text = editor.valueText else { return nil }
        return L2TextPosition(offset: range.location, in: text)
    }

    private func state(_ driver: L2RunDriver) -> [String] {
        ["window title: \(driver.files.title)", "caret: \(caret(driver)?.description ?? "none")"]
            + L2Fixtures.problems.map { "row: \(driver.problemRow($0)?.label ?? "none")" }
    }
}
