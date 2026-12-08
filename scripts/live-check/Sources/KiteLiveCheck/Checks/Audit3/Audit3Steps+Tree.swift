import ApplicationServices
import Foundation
import LiveCheckCore

/// TREEFILES: the steps that read the Files tree of the copy's project windows.
///
///     tree <label> (the rows' names, to the log)
///     tree-add <ms> <row name> = <sh command> (runs the command in the fixtures folder, then times until the row
///         shows; FAIL when it takes longer than <ms>, or never shows)
///     tree-toggle <folder name> (its disclosure button, AXPress) | tree-count <rows>
///     expect-tree <row name> | expect-no-tree <row name> (exact names; both wait `Timing.treeWait` for it)
///     expect-tree-selected <row name> | dropfiles … (`+TreeDrop`)
extension Audit3Steps {
    /// The verbs of this extension; `false` when `verb` is not one of them.
    func runTree(_ verb: String, _ rest: String, verdict: inout EditorVerdict) async throws -> Bool {
        switch verb {
        case "tree": context.log("tree \(rest): \(treeNames().joined(separator: " | "))")
        case "tree-add": try await treeAdd(rest, &verdict)
        case "tree-toggle":
            guard let row = treeRow(rest), let button = AXSearch.first(AXQuery(role: kAXButtonRole), under: row) else {
                throw EditorCheckError.notFound("the disclosure button of the tree row \(rest)")
            }
            try gate.press(button)
        case "tree-count":
            let wanted = Int(rest) ?? 0
            let matched = try await Waiter.until(timeout: Timing.treeWait) { treeRows().count == wanted }
            verdict.expect(matched, "the tree has \(wanted) rows (is: \(treeRows().count))")
        case "expect-tree", "expect-no-tree":
            let wanted = verb == "expect-tree"
            let matched = try await Waiter.until(timeout: Timing.treeWait) { (treeRow(rest) != nil) == wanted }
            verdict.expect(matched, "the tree \(wanted ? "shows" : "does not show") \"\(rest)\" (is: \(treeNames()))")
        case "expect-tree-selected":
            let matched = try await Waiter.until(timeout: Timing.treeWait) {
                treeRow(rest)?.bool(kAXSelectedAttribute) == true
            }
            verdict.expect(matched, "the tree row \"\(rest)\" is selected")
        case "dropfiles": try await dropFiles(rest, &verdict)
        default: return false
        }
        return true
    }

    /// The rows of the focused (else first) window's Files tree.
    func treeRows() -> [AXElement] {
        guard let window = focusedWindow ?? context.app.windows.first,
              let outline = AXSearch.first(AXQuery(role: kAXOutlineRole), under: window)
        else { return [] }
        return outline.children.filter { $0.role == kAXRowRole }
    }

    func treeNames() -> [String] {
        treeRows().map { Self.treeName($0) ?? "?" }
    }

    func treeRow(_ name: String) -> AXElement? {
        treeRows().first { Self.treeName($0) == name }
    }

    /// A row's file name: its first static text (the status letter comes after it).
    static func treeName(_ row: AXElement) -> String? {
        let text = AXSearch.first(AXQuery(role: kAXStaticTextRole), under: row)
        return text?.valueText ?? text?.label
    }

    private func treeAdd(_ rest: String, _ verdict: inout EditorVerdict) async throws {
        let halves = rest.split(separator: "=", maxSplits: 1).map { $0.trimmingCharacters(in: .whitespaces) }
        let head = (halves.first ?? "").split(separator: " ", maxSplits: 1).map(String.init)
        guard halves.count == 2, head.count == 2, let limit = Int(head[0]) else {
            throw EditorCheckError.notFound("tree-add needs `<ms> <row name> = <command>` (\(rest))")
        }
        let name = head[1]
        guard treeRow(name) == nil else { throw EditorCheckError.notFound("a tree without \(name) before the command") }
        try await shell(halves[1])
        let started = ContinuousClock.now
        let shown = try await Waiter.until(timeout: Timing.treeWait, poll: Timing.treePoll) { treeRow(name) != nil }
        let elapsed = started.duration(to: .now)
        let milliseconds = Int(elapsed / .milliseconds(1))
        context.log("tree-add \(name): \(shown ? "shown after \(milliseconds) ms" : "NOT shown in \(milliseconds) ms")")
        verdict.expect(
            shown && milliseconds <= limit,
            "\"\(name)\" in the tree within \(limit) ms (\(shown ? "\(milliseconds) ms" : "never"))"
        )
    }
}
