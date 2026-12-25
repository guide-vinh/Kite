import ApplicationServices
import Foundation
import LiveCheckCore

/// TREEFILES: the steps that read the Files tree of the copy's project windows.
///
/// A row below the visible part is scrolled to first (`+TreeRows`).
///
///     tree <label> (the rows' names, to the log)
///     tree-add <ms> <row name> = <sh command> (runs the command in the fixtures folder, then times until the row
///         is in the tree, on screen or not; FAIL when it takes longer than <ms>, or never comes)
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
            guard let row = try await findTreeRow(rest, folder: true), let button = AXSearch.first(
                AXQuery(role: kAXButtonRole),
                under: row
            ) else {
                throw EditorCheckError.notFound("the disclosure button of the tree row \(rest)")
            }
            try gate.press(button)
        case "tree-count":
            let wanted = Int(rest) ?? 0
            let matched = try await Waiter.until(timeout: Timing.treeWait) { treeRows().count == wanted }
            verdict.expect(matched, "the tree has \(wanted) rows (is: \(treeRows().count))")
        case "expect-tree", "expect-no-tree": try await expectTree(rest, isThere: verb == "expect-tree", &verdict)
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

    /// `expect-no-tree` passes only when every row was seen with its name (`TreeLook`).
    private func expectTree(_ name: String, isThere wanted: Bool, _ verdict: inout EditorVerdict) async throws {
        var doubt: String?
        let matched = try await Waiter.until(timeout: Timing.treeWait) {
            let look = try await lookForTreeRow(name)
            doubt = look.doubt
            return look.proves(isThere: wanted)
        }
        let unseen = doubt.map { "; not every row was seen: \($0)" } ?? ""
        verdict.expect(
            matched, "the tree \(wanted ? "shows" : "does not show") \"\(name)\" (is: \(treeNames())\(unseen))"
        )
    }

    /// `<ms> <row name> = <command>`.
    private static func addition(_ rest: String) throws -> (limit: Int, name: String, command: String) {
        let halves = rest.split(separator: "=", maxSplits: 1).map { $0.trimmingCharacters(in: .whitespaces) }
        let head = (halves.first ?? "").split(separator: " ", maxSplits: 1).map(String.init)
        guard halves.count == 2, head.count == 2, let limit = Int(head[0]) else {
            throw EditorCheckError.notFound("tree-add needs `<ms> <row name> = <command>` (\(rest))")
        }
        return (limit, head[1], halves[1])
    }

    private func treeAdd(_ rest: String, _ verdict: inout EditorVerdict) async throws {
        let (limit, name, command) = try Self.addition(rest)
        // Only the visible rows are checked: a look through 500 rows costs the app 6 s of CPU just before the clock
        // starts (HARNESS0120). An empty project has no list yet: its rows count from 0.
        let outline = treeOutline()
        guard outline.flatMap({ visibleRow(name, in: $0) }) == nil else {
            throw EditorCheckError.notFound("a tree without \(name) among its visible rows before the command")
        }
        // Only the number of rows is read while the clock runs (`TreeArrival`): the list answers it without making a
        // row. Finding the row by its name, scrolling included, comes after the count changed and is not timed.
        var arrival = TreeArrival(count: outline?.count(kAXRowsAttribute) ?? 0)
        var reads: [String] = []
        try await shell(command)
        let started = ContinuousClock.now
        func countChanged() -> Bool {
            let asked = started.duration(to: .now)
            let count = (outline ?? treeOutline())?.count(kAXRowsAttribute) ?? 0
            let answered = started.duration(to: .now)
            guard arrival.note(count: count, at: answered) else { return false }
            reads.append("\(count) rows at \(Self.milliseconds(answered)) ms, asked at \(Self.milliseconds(asked)) ms")
            return true
        }
        let shown = try await Waiter.until(timeout: Timing.treeWait, poll: Timing.treePoll) {
            guard countChanged(), try await findTreeRow(name) != nil else { return false }
            _ = countChanged() // Rows that came during the search: the time is the last change before the row was seen.
            return true
        }
        // The app answers when its main thread is free: asked long before answered, it was putting the rows in.
        context.log("tree-add \(name): \(reads.isEmpty ? "no new row" : reads.joined(separator: "; "))")
        let elapsed = arrival.lastChange ?? started.duration(to: .now)
        let milliseconds = Self.milliseconds(elapsed)
        context.log("tree-add \(name): \(shown ? "shown after \(milliseconds) ms" : "NOT shown in \(milliseconds) ms")")
        verdict.expect(
            shown && milliseconds <= limit,
            "\"\(name)\" in the tree within \(limit) ms (\(shown ? "\(milliseconds) ms" : "never"))"
        )
    }

    private static func milliseconds(_ duration: Duration) -> Int {
        Int(duration / .milliseconds(1))
    }
}
