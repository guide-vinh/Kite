import ApplicationServices
import Foundation
import LiveCheckCore

/// The rows of the Files tree, by name. The list keeps views only for the rows near its visible part; for any other row
/// Accessibility gets a passing view, whose name is there on one read and gone on the next (HARNESS0120). So a name is
/// looked up among the visible rows, and the tree is scrolled, as a person would, until the row is one of them.
extension Audit3Steps {
    /// The rows of the Files tree of the focused window, else of the main window (the project window behind a focused
    /// panel such as Quick Look, TREEQL), else of the first window.
    func treeRows() -> [AXElement] {
        (treeOutline()?.children ?? []).filter { $0.role == kAXRowRole }
    }

    func treeOutline() -> AXElement? {
        let main = context.app.windows.first { $0.bool(kAXMainAttribute) == true }
        return [focusedWindow, main, context.app.windows.first].lazy
            .compactMap { $0.flatMap { AXSearch.first(AXQuery(role: kAXOutlineRole), under: $0) } }
            .first
    }

    func selectedTreeNames() -> [String] {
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

    /// The row called `name` (`prefix`: whose name starts with it), scrolled into view when it is not visible. The
    /// tree stays where the row was found; without such a row it goes back to where it was.
    func findTreeRow(_ name: String, prefix: Bool = false) async throws -> AXElement? {
        guard let outline = treeOutline() else { return nil }
        if let row = visibleRow(name, prefix: prefix, in: outline) {
            return row
        }
        let area = outline.element(kAXParentAttribute)
        guard let bar = area?.element(kAXVerticalScrollBarAttribute),
              let before = bar.attribute(kAXValueAttribute) as? NSNumber
        else { return nil }
        let rows = outline.count(kAXRowsAttribute)
        let visible = outline.count(kAXVisibleRowsAttribute)
        for stop in TreeScroll.stops(rows: rows, visible: visible) {
            try await scrollTree(bar, to: NSNumber(value: stop), in: outline)
            if let row = visibleRow(name, prefix: prefix, in: outline) {
                context.log("tree: scrolled to \(name)")
                return row
            }
        }
        try await scrollTree(bar, to: before, in: outline)
        return nil
    }

    private func visibleRow(_ name: String, prefix: Bool, in outline: AXElement) -> AXElement? {
        outline.elements(kAXVisibleRowsAttribute).first { row in
            guard let shown = Self.treeName(row) else { return false }
            return prefix ? shown.hasPrefix(name) : shown == name
        }
    }

    /// Moves the scroll bar, then waits until every visible row has its name.
    private func scrollTree(_ bar: AXElement, to value: NSNumber, in outline: AXElement) async throws {
        try gate.setAttribute(kAXValueAttribute, to: value, on: bar)
        try await Waiter.pause(Timing.treeScrollPause)
        let named = try await Waiter.until(timeout: Timing.treeScrollWait, poll: Timing.treePoll) {
            outline.elements(kAXVisibleRowsAttribute).allSatisfy { Self.treeName($0) != nil }
        }
        if !named {
            context.log("tree: a visible row has no name after scrolling to \(value)")
        }
    }
}
