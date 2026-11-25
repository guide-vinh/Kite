import Foundation
import LiveCheckCore

/// L2.run.tasks (FR-RUN-05, -06, -09): `lc2/run-sample` on the Kite engine; View > Tool Windows > Run (AXPress)
/// shows the segment: "Tasks", the "Make" group, and a row "check" whose value is the Makefile's description. The
/// row's named action "Run “check” in a new terminal tab" opens one more terminal pill whose label names "check", and
/// that tab's text shows the script's three compiler-style lines (the recipe prints them; nothing else runs).
struct L2RunTasksCheck: Check {
    let id = "L2.run.tasks"

    func run(_ context: CheckContext) async throws -> CheckOutcome {
        let driver = L2RunDriver(context: context)
        let evidence = L2TermEvidence(context: context)
        return try await driver.terminal.session(cleanup: { await driver.finish() }, { verdict in
            try await driver.openSample()
            let shown = try await driver.showRunSegment()
            let row = driver.taskRow()
            verdict.require(shown, "the Run segment shows the task", seen: TerminalAX.describe(row))
            let texts = driver.texts
            verdict.require(
                texts.contains(L2Labels.tasksTitle),
                "the Tasks header",
                seen: header(texts, L2Labels.tasksTitle)
            )
            verdict.require(
                texts.contains { $0.caseInsensitiveCompare(L2Labels.makeGroup) == .orderedSame },
                "the Make group", seen: header(texts, L2Labels.makeGroup)
            )
            verdict.require(
                row?.valueText == L2Fixtures.taskDescription, "the row shows the description",
                seen: row?.valueText ?? "no value"
            )
            await verdict.note(evidence.record("Run segment", texts))
            guard shown else { return }
            let before = try await driver.runTask()
            let added = try await Waiter.until(timeout: Timing.terminalUIWait) { driver.pillCount() == before + 1 }
            verdict.require(added, "one more terminal tab", seen: "\(before) → \(driver.pillCount()) pills")
            try await runTab(driver, evidence, &verdict)
        })
    }

    private func runTab(
        _ driver: L2RunDriver,
        _ evidence: L2TermEvidence,
        _ verdict: inout TerminalVerdict
    ) async throws {
        let window = try driver.terminal.window()
        let names = driver.terminal.pills(in: window).map { TerminalAX.ownTexts($0).compactMap(\.self) }
        verdict.require(
            names.last?.contains { $0.contains(L2Fixtures.taskName) } == true,
            "the new tab is named \(L2Fixtures.taskName)",
            seen: names.last?.joined(separator: " / ") ?? "no pill"
        )
        let printed = L2Fixtures.problems.map(\.printed)
        let ran = try await driver.terminal.workspace.waitForText(timeout: Timing.l2RunEndWait) { text in
            printed.allSatisfy(text.contains)
        }
        let text = driver.terminal.workspace.terminalText
        verdict.require(ran, "the tab runs the task and shows its output", seen: ran ? "3 lines seen" : text)
        await verdict.note(evidence.record("run tab", ["pills: \(names)", "text:", text]))
    }

    private func header(_ texts: [String], _ wanted: String) -> String {
        let near = texts.filter { $0.localizedCaseInsensitiveContains(wanted) }
        return near.isEmpty ? "no \"\(wanted)\" text" : near.prefix(4).joined(separator: " | ")
    }
}
