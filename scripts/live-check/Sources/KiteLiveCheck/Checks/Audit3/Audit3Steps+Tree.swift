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
///     expect-tree-selected <row name | (none)> (several rows: names in tree order joined by " | ")
///     expect-paste-paths <name> | <name> … (⌘V into the scratch file gives one absolute path per line, each ending in
///         "/<name>", in that order: Copy Path of several rows) | dropfiles … | rowdrag … (`+TreeDrop`)
///     rowout … | rowout-straight … | doubleclick … | treewheel … | textdrag … (`+OpenDrop`)
extension Audit3Steps {
    private static let noRow = "(none)"
    private static let rowSeparator = " | "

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
            let wanted = rest == Self.noRow ? [] : rest.components(separatedBy: Self.rowSeparator)
            let matched = try await Waiter.until(timeout: Timing.treeWait) { selectedTreeNames() == wanted }
            verdict.expect(matched, "the tree's selection is \(wanted) (is: \(selectedTreeNames()))")
        case "expect-paste-paths":
            let pasted = try await pastedText()
            let lines = pasted.components(separatedBy: "\n")
            let names = rest.components(separatedBy: Self.rowSeparator)
            let matched = lines.count == names.count && zip(lines, names).allSatisfy { line, name in
                line.hasPrefix("/") && line.hasSuffix("/\(name)")
            }
            verdict.expect(matched, "⌘V gives the paths of \(names) (gave: \(Self.escape(pasted).prefix(300)))")
        case "dropfiles": try await dropFiles(rest, &verdict)
        case "rowdrag", "rowdrag-straight": try await dragRow(rest, straight: verb != "rowdrag")
        case "rowout", "rowout-straight": try await dragRowOut(rest, straight: verb != "rowout", &verdict)
        case "doubleclick": try await doubleClickRow(rest)
        case "treewheel": try await wheelOverTree(rest, &verdict)
        case "textdrag": try await dragText(rest)
        default: return try await runDock(verb, rest, verdict: &verdict)
        }
        return true
    }

    /// The rows of the Files tree of the focused window, else of the main window (the project window behind a focused
    /// panel such as Quick Look, TREEQL), else of the first window.
    func treeRows() -> [AXElement] {
        (treeOutline()?.children ?? []).filter { $0.role == kAXRowRole }
    }

    private func treeOutline() -> AXElement? {
        let main = context.app.windows.first { $0.bool(kAXMainAttribute) == true }
        return [focusedWindow, main, context.app.windows.first].lazy
            .compactMap { $0.flatMap { AXSearch.first(AXQuery(role: kAXOutlineRole), under: $0) } }
            .first
    }

    private func selectedTreeNames() -> [String] {
        treeRows().filter { $0.bool(kAXSelectedAttribute) == true }.map { Self.treeName($0) ?? "?" }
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
        // Reading every row's name takes up to half a second in a long tree, so the clock stops when the number of rows
        // changes (one call); the name is read after that.
        let outline = treeOutline()
        var count = outline?.children.count ?? 0
        try await shell(halves[1])
        let started = ContinuousClock.now
        var elapsed = Duration.zero
        let shown = try await Waiter.until(timeout: Timing.treeWait, poll: Timing.treePoll) {
            let rows = (outline ?? treeOutline())?.children.count ?? 0
            elapsed = started.duration(to: .now)
            guard rows != count else { return false }
            count = rows
            return treeRow(name) != nil
        } || treeRow(name) != nil
        let milliseconds = Int(elapsed / .milliseconds(1))
        context.log("tree-add \(name): \(shown ? "shown after \(milliseconds) ms" : "NOT shown in \(milliseconds) ms")")
        verdict.expect(
            shown && milliseconds <= limit,
            "\"\(name)\" in the tree within \(limit) ms (\(shown ? "\(milliseconds) ms" : "never"))"
        )
    }
}
