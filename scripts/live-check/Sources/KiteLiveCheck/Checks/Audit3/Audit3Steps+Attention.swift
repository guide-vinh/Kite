import ApplicationServices
import CoreGraphics
import Foundation
import LiveCheckCore

/// ATTENTION (PLAN-021 track 3): the steps that drive and read the attention features — stub agent sessions and their
/// cues, the sessions board card's and the menu bar panel's rows, the "needs you" marks and counts, where the keyboard
/// went after a jump, and how long a board row click takes to put it there.
///
///     stub <claude|codex> <name> (the stub, by its path, in the shown tab) | cue <name> <busy|idle|wait|quit|echo>
///     clearcue <name> (removes the stub's cue file)
///     attention <label> (board rows, panel rows, status item, marks, Dock badge and focus to the readout)
///     expect-board <rows> | expect-panel <rows>   (rows `beta=Needs you; alpha=Working; gamma`, top to bottom, or
///         `none`; the panel is opened by AXPress on the status item when it does not show)
///     expect-status <sessions> <needing> | expect-marks <needs-you pills> <needs-you tiles> | expect-dock <badge|none>
///     expect-label | expect-no-label <text> (an element of any window of the copy, the panel included, has a label
///     holding <text>) expect-focused-tab <marker> (the keyboard in a shown terminal that shows <marker>, no board
///     card) openrow <name> (AXPress; also background: the background copy never activates, BOARDCLICK) | clickrow
///         <name> | panelrow <name> | rowaction <name> = <action>   (classic only: each activates the copy)
///     clickpanelrow <name> (one real-pointer click on the menu bar panel's row, MENUBAR0118: no eaten click)
///     timed-click <name> = <marker> (A8: real-pointer click on the board row, then the focus polled every 5 ms)
extension Audit3Steps {
    var attention: AttentionReader {
        AttentionReader(context: context)
    }

    /// The verbs of this extension; `false` when `verb` is not one of them.
    func runAttention(_ verb: String, _ rest: String, verdict: inout EditorVerdict) async throws -> Bool {
        switch verb {
        case "stub": try await startNamedStub(rest)
        case "cue": try cueStub(rest)
        case "clearcue": // A stale cue would act at once in a stub started (or resumed) later under that name.
            let file = stubs.layout.cueFile(name: rest)
            if FileManager.default.fileExists(atPath: file.path) {
                try FileManager.default.removeItem(at: file)
            }
            context.log("cue file of \(rest) cleared")
        case "attention": readoutLines(attentionLines(rest))
        case "expect-board", "expect-panel": try await expectRows(rest, panel: verb == "expect-panel", &verdict)
        case "expect-status": try await expectStatus(rest, &verdict)
        case "expect-marks": try await expectMarks(rest, &verdict)
        case "expect-dock": try await expectDock(rest, &verdict)
        case "expect-focused-tab": try await expectFocusedTab(rest, &verdict)
        case "openrow": try gate.press(boardRow(rest)) // BOARDCLICK: the background copy never activates.
        case "panelrow": try activating(verb) { try gate.press(panelRow(rest)) }
        case "clickrow", "clickpanelrow":
            let frame = try frame(of: verb == "clickrow" ? boardRow(rest) : panelRow(rest), rest)
            try await gate.pointerClick(at: CGPoint(x: frame.midX, y: frame.midY))
        case "rowaction": try rowAction(rest)
        case "timed-click": try await timedClick(rest, &verdict)
        case "expect-label", "expect-no-label":
            let found = context.app.windows.contains { window in
                EditorAX.first(under: window) { ($0.label ?? "").contains(rest) } != nil
            }
            let wanted = verb == "expect-label"
            verdict.expect(
                found == wanted,
                "\(wanted ? "an" : "no") element labelled with \"\(rest)\" (any window, panel included)"
            )
        default: return try await runHub(verb, rest, verdict: &verdict)
        }
        return true
    }

    // MARK: Stubs

    private var stubs: L2StubDriver {
        L2StubDriver(context: context, terminal: TerminalDriver(context: context))
    }

    private func startNamedStub(_ rest: String) async throws {
        let parts = rest.split(separator: " ").map(String.init)
        guard parts.count == 2, let kind = AgentStubKind.allCases.first(where: { $0.program == parts[0] }) else {
            throw EditorCheckError.notFound("stub needs `<claude|codex> <name>` (\(rest))")
        }
        try await stubs.start(kind, name: parts[1])
    }

    private func cueStub(_ rest: String) throws {
        let parts = rest.split(separator: " ").map(String.init)
        guard parts.count == 2, let cue = AgentStubCue(rawValue: parts[1]) else {
            throw EditorCheckError.notFound("cue needs `<name> <\(AgentStubCue.allCases.map(\.rawValue))>` (\(rest))")
        }
        try stubs.cue(cue, parts[0])
    }

    // MARK: Rows

    private func expectRows(_ rest: String, panel: Bool, _ verdict: inout EditorVerdict) async throws {
        guard let spec = AttentionRowsSpec(rest) else { throw EditorCheckError.notFound("rows spec (\(rest))") }
        if panel {
            try await attention.menuBar.openPanel()
        }
        var rows: [L2MenuBarRow] = []
        _ = try await Waiter.until(timeout: Timing.attentionStateWait) {
            rows = (panel ? attention.panelRows() : attention.boardRows()).map(\.row)
            return spec.matches(rows)
        }
        let place = panel ? "menu bar panel" : "sessions board"
        verdict.expect(
            spec.matches(rows), "\(place) rows \(spec.text) (is: \(AttentionRowsSpec.describe(rows)))"
        )
    }

    /// `name`, or `name@project` when two rows share a name (resumed stubs all run as `session`).
    static func rowMatches(_ row: L2MenuBarRow, _ spec: String) -> Bool {
        let parts = spec.split(separator: "@", maxSplits: 1).map(String.init)
        return row.name == parts[0] && (parts.count == 1 || row.project == parts[1])
    }

    private func boardRow(_ name: String) throws -> AXElement {
        guard let row = attention.boardRows().first(where: { Self.rowMatches($0.row, name) }) else {
            throw EditorCheckError.notFound("a sessions board row \(name)")
        }
        return row.element
    }

    private func panelRow(_ name: String) throws -> AXElement {
        guard let row = attention.panelRows().first(where: { Self.rowMatches($0.row, name) }) else {
            throw EditorCheckError.notFound("a menu bar panel row \(name)")
        }
        return row.element
    }

    /// `rowaction <name> = <action>`: a named action of the board row (Send to Coordinator…, Review).
    private func rowAction(_ rest: String) throws {
        let parts = rest.components(separatedBy: " = ")
        guard parts.count == 2 else { throw EditorCheckError.notFound("rowaction needs `name = action`") }
        let row = try boardRow(parts[0])
        guard let action = row.actionNames.first(where: { $0.contains(parts[1]) }) else {
            throw EditorCheckError.notFound("action \(parts[1]) of row \(parts[0]) (has \(row.actionNames))")
        }
        try activating("rowaction") { try gate.perform(action, on: row) }
    }

    /// A step that makes the copy the active app (`TerminalNotificationRouter.present`): refused in background mode,
    /// where it would take the person's focus. The refusal stops the walk.
    private func activating(_ verb: String, _ body: () throws -> Void) throws {
        guard gate.mode != .background else {
            throw InputGateError.needsIdle("\(verb) activates the copy; hosted (classic) runs only")
        }
        try body()
    }

    func frame(of element: AXElement, _ name: String) throws -> CGRect {
        guard let frame = EditorAX.frame(element) else { throw EditorCheckError.notFound("frame of \(name)") }
        return frame
    }

    // MARK: Counts and marks

    private func expectStatus(_ rest: String, _ verdict: inout EditorVerdict) async throws {
        let numbers = rest.split(separator: " ").compactMap { Int($0) }
        guard numbers.count == 2 else { throw EditorCheckError.notFound("expect-status needs 2 numbers (\(rest))") }
        let matched = try await attention.menuBar.waitForStatus(sessions: numbers[0], needing: numbers[1])
        verdict.expect(
            matched,
            "status item counts \(numbers[0]) sessions, \(numbers[1]) needing you (is: \(attention.statusLabel ?? "none"))"
        )
    }

    private func expectMarks(_ rest: String, _ verdict: inout EditorVerdict) async throws {
        let numbers = rest.split(separator: " ").compactMap { Int($0) }
        guard numbers.count == 2 else { throw EditorCheckError.notFound("expect-marks needs 2 numbers (\(rest))") }
        let reader = attention
        let matched = try await Waiter.until(timeout: Timing.attentionStateWait) {
            reader.needsYouTabs() == numbers[0] && reader.needsYouTiles() == numbers[1]
        }
        verdict.expect(
            matched,
            "\(numbers[0]) Needs-you pills, \(numbers[1]) needs-you rail tiles "
                + "(is: \(reader.needsYouTabs()) pills, \(reader.needsYouTiles()) tiles)"
        )
    }

    private func expectDock(_ rest: String, _ verdict: inout EditorVerdict) async throws {
        let wanted = rest == AttentionRowsSpec.noRows ? "" : rest
        let reader = attention
        let matched = try await Waiter.until(timeout: Timing.attentionStateWait) { reader.dockBadge() == wanted }
        verdict.expect(matched, "Dock badge \"\(wanted)\" (is: \(reader.dockBadge().map { "\"\($0)\"" } ?? "no item"))")
    }

    // MARK: Focus

    private func expectFocusedTab(_ marker: String, _ verdict: inout EditorVerdict) async throws {
        let judge = AttentionFocusJudge(marker: marker)
        let reader = attention
        var problem: String?
        _ = try await Waiter.until(timeout: Timing.attentionFocusWait) {
            problem = judge.problem(in: reader.focusReading())
            return problem == nil
        }
        let reading = reader.focusReading()
        verdict.expect(
            problem == nil,
            "the keyboard is in the shown terminal of \"\(marker)\""
                + (problem.map { " (\($0); selected tabs \(reading.selectedTabs))" } ?? "")
        )
        context.log("focused tab: selected \(reading.selectedTabs), focus \(describeFocus())")
    }

    /// `timed-click <name> = <marker>`: the real-pointer click on the board row, then the copy's focus read every
    /// `Timing.attentionTimingPoll` (the cheap reading: is the focused element a terminal) until a terminal has the
    /// keyboard and shows `marker`. The time lies between the start of the last read that did not see it and the end
    /// of the one that did; both go to the log ("A8 click→focus"), with the mean cost of one read measured before the
    /// click, and the later one is judged against `Limits.attentionJumpBudget`.
    private func timedClick(_ rest: String, _ verdict: inout EditorVerdict) async throws {
        let parts = rest.components(separatedBy: " = ")
        guard parts.count == 2 else { throw EditorCheckError.notFound("timed-click needs `name = marker`") }
        let frame = try frame(of: boardRow(parts[0]), parts[0])
        let judge = AttentionFocusJudge(marker: parts[1])
        let reader = attention
        let readCost = Self.meanCost(of: Self.readCostSamples) { _ = reader.focusIsTerminal() }
        let home = gate.pointerLocation
        defer { gate.returnHome(to: home) }
        let released = try await gate.timedPointerClick(at: CGPoint(x: frame.midX, y: frame.midY))
        var notYet = released
        var bounds: (lower: Duration, upper: Duration)?
        while ContinuousClock.now - released < Timing.attentionTimingLimit {
            let start = ContinuousClock.now
            if reader.focusIsTerminal() {
                let end = ContinuousClock.now
                let reading = reader.keyboardReading()
                if judge.keyboardArrived(focusIsTerminal: reading.isTerminal, terminalText: reading.text) {
                    bounds = (notYet - released, end - released)
                    break
                }
            }
            notYet = start
            try await Task.sleep(for: Timing.attentionTimingPoll)
        }
        let text = bounds.map { Self.millis($0.lower) + " to " + Self.millis($0.upper) } ?? "no focus"
        context.log("A8 click→focus \(parts[0]): \(text) (one AX read: \(Self.millis(readCost)))")
        verdict.expect(
            bounds.map { AttentionFocusJudge.withinBudget($0.upper, budget: Limits.attentionJumpBudget) } ?? false,
            "A8 board row \(parts[0]) click → its terminal focused within \(Limits.attentionJumpBudget) (is: \(text))"
        )
    }

    /// AX reads timed before a click, for the cost of one.
    static let readCostSamples = 5

    static func meanCost(of samples: Int, _ body: () -> Void) -> Duration {
        let start = ContinuousClock.now
        for _ in 0 ..< samples {
            body()
        }
        return (ContinuousClock.now - start) / samples
    }

    static func millis(_ duration: Duration) -> String {
        String(format: "%.1f ms", V1LatencyStats.milliseconds(duration))
    }

    // MARK: Readout

    private func attentionLines(_ label: String) -> [String] {
        let reader = attention
        return ["# attention: \(label)"]
            + reader.boardRows().map { "board row: \($0.element.label ?? "")" }
            + reader.panelRows().map { "panel row: \($0.element.label ?? "")" }
            + [
                "status item: \(reader.statusLabel ?? "none")",
                "needs-you pills: \(reader.needsYouTabs()), needs-you tiles: \(reader.needsYouTiles())",
                "dock badge: \(reader.dockBadge().map { "\"\($0)\"" } ?? "no item")",
                "focus: \(describeFocus())",
            ]
            + reader.tabButtons().map { "tab: \($0.label ?? "") | \($0.valueText ?? "") | \($0.help ?? "")" }
            + reader.railTiles().map { "tile: \($0.label ?? "") | \($0.valueText ?? "")" }
    }
}
