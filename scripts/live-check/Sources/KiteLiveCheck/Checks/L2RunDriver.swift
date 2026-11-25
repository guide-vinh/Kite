import ApplicationServices
import Foundation
import LiveCheckCore

/// Driving the Run segment for the `L2.run.*` checks (FR-RUN-05…09), built on `L2FileDriver` → `T43Driver` →
/// `TerminalDriver`. The sample project `lc2/run-sample` (`L2Fixtures`) has one Makefile task, "check", whose recipe
/// only prints compiler-style lines and exits 1. Every event goes through `InputGate`: the segment by View > Tool
/// Windows > Run (AXPress), the task by its row's named action, Run Again / Read Output by AXPress.
@MainActor
struct L2RunDriver {
    let files: L2FileDriver

    init(context: CheckContext) {
        files = L2FileDriver(context: context)
    }

    var context: CheckContext {
        files.context
    }

    var terminal: TerminalDriver {
        files.terminal
    }

    static var project: String {
        TerminalDriver.name(of: L2Fixtures.runProject)
    }

    // MARK: Setup

    /// Makes `lc2/run-sample` and opens it on the Kite engine (the run tab's text is then AX-readable).
    func openSample() async throws {
        let root = try files.t43.makeFolder(L2Fixtures.runProject)
        let contents = [
            (L2Fixtures.makefile, L2Fixtures.makefileText),
            (L2Fixtures.script, L2Fixtures.scriptText),
            (L2Fixtures.sourceFile, L2Fixtures.sourceText),
        ]
        for (relative, text) in contents {
            let url = root.appendingPathComponent(relative)
            try FileManager.default.createDirectory(
                at: url.deletingLastPathComponent(),
                withIntermediateDirectories: true
            )
            try Data(text.utf8).write(to: url)
        }
        try await terminal.openKite([L2Fixtures.runProject])
    }

    /// Shows the Run segment (View > Tool Windows > Run toggles shown → focused → hidden) until the task row shows.
    func showRunSegment() async throws -> Bool {
        for _ in 0 ..< Limits.l2ToolWindowPresses {
            if taskRow() != nil {
                return true
            }
            try context.gate.pressMenuItem(L2Labels.runToolWindowMenu)
            if try await Waiter.until(timeout: Timing.l2TaskListWait, { taskRow() != nil }) {
                return true
            }
        }
        return taskRow() != nil
    }

    // MARK: Reading the segment

    private var window: AXElement? {
        terminal.workspace.frontWindow
    }

    var texts: [String] {
        window.map { TerminalAX.texts(under: $0) } ?? []
    }

    /// The "check" row: the element labelled with the task's name that carries the row's named Run action.
    func taskRow() -> AXElement? {
        guard let window else { return nil }
        let action = L2Labels.runAction(task: L2Fixtures.taskName)
        return AXSearch.all(AXQuery(label: L2Fixtures.taskName), under: window).first { element in
            element.actionNames.contains { V1ActionName.matches($0, action) }
        }
    }

    /// The Problems summary ("check — …"), if it shows.
    var summary: String? {
        texts.first { $0.hasPrefix(L2Fixtures.taskName + " — ") }
    }

    func problemRow(_ problem: L2Fixtures.Problem) -> AXElement? {
        guard let window else { return nil }
        let label = L2Labels.problemLabel(
            severity: problem.severity, file: problem.fileName, line: problem.line, column: problem.column,
            message: problem.message
        )
        return AXSearch.all(AXQuery(), under: window).first { $0.label?.hasPrefix(label) == true }
    }

    func pillCount() -> Int {
        window.map { terminal.pills(in: $0).count } ?? 0
    }

    // MARK: Running

    /// Performs the row's named action "Run “check” in a new terminal tab"; returns the pill count before.
    func runTask() async throws -> Int {
        guard let row = taskRow() else { throw V1CheckError.notFound("the Run segment's row \(L2Fixtures.taskName)") }
        let action = L2Labels.runAction(task: L2Fixtures.taskName)
        guard let name = row.actionNames.first(where: { V1ActionName.matches($0, action) })
        else { throw V1CheckError.notFound("the row's action \"\(action)\"") }
        let before = pillCount()
        try context.gate.perform(name, on: row)
        return before
    }

    /// Waits for the run's end: the summary names a state other than "Running…". Without shell integration it presses
    /// Read Output and waits for "Read from the output". Returns the route taken.
    func waitForEnd() async throws -> String {
        let running = L2Labels.summaryWhileRunning(task: L2Fixtures.taskName)
        _ = try await Waiter.until(timeout: Timing.l2RunEndWait) {
            let ended = summary.map { $0 != running } ?? false
            return ended || texts.contains(L2Labels.needsIntegration)
        }
        guard texts.contains(L2Labels.needsIntegration) else { return "shell integration" }
        guard let window, let read = TerminalAX.button(L2Labels.readOutput, under: window)
            ?? AXSearch.first(AXQuery(role: kAXButtonRole, title: L2Labels.readOutput), under: window)
        else { throw V1CheckError.notFound("the \"\(L2Labels.readOutput)\" button") }
        try context.gate.press(read)
        _ = try await Waiter.until(timeout: Timing.l2RunEndWait) {
            summary?.contains(L2Labels.readFromOutput) == true
        }
        return "Read Output (no shell integration)"
    }

    /// The summary the run should end with on `route` (shell integration: Failed (exit 2); else read from the output).
    static func expectedSummary(route: String) -> String {
        let state = route == "shell integration"
            ? L2Labels.failed(exit: L2Fixtures.makeExitStatus) : L2Labels.readFromOutput
        return L2Labels.summary(
            task: L2Fixtures.taskName, state: state,
            counts: L2Labels.counts(errors: L2Fixtures.errorCount, warnings: L2Fixtures.warningCount)
        )
    }

    /// Opens the sample, shows the segment, runs the task to its end. Returns the route of the end.
    func runToEnd(_ verdict: inout TerminalVerdict) async throws -> String {
        try await openSample()
        let shown = try await showRunSegment()
        verdict.require(shown, "the Run segment lists \(L2Fixtures.taskName)", seen: shown ? "row found" : "no row")
        guard shown else { throw V1CheckError.notFound("the Run segment's task row") }
        _ = try await runTask()
        return try await waitForEnd()
    }

    func finish() async {
        await files.finish()
    }
}
