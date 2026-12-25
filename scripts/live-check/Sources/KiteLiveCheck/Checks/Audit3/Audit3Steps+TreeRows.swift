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

    /// The row called `name` (`prefix`: whose name starts with it), scrolled into view; `nil` when it was not found.
    func findTreeRow(_ name: String, prefix: Bool = false, folder: Bool = false) async throws -> AXElement? {
        if case let .found(row) = try await lookForTreeRow(name, prefix: prefix, folder: folder) {
            row
        } else {
            nil
        }
    }

    /// Looks for the row among the visible rows, then scrolls through the tree. The tree stays where the row was found;
    /// without such a row it goes back to where it was.
    func lookForTreeRow(
        _ name: String, prefix: Bool = false, folder: Bool = false
    ) async throws -> TreeLook<AXElement> {
        guard let outline = treeOutline() else { return .unknown("no tree shows") }
        if let row = visibleRow(name, prefix: prefix, folder: folder, in: outline) {
            return .found(row)
        }
        let rows = outline.count(kAXRowsAttribute)
        let visible = outline.count(kAXVisibleRowsAttribute)
        let bar = outline.element(kAXParentAttribute)?.element(kAXVerticalScrollBarAttribute)
        let before = bar?.attribute(kAXValueAttribute) as? NSNumber
        var unnamed = 0
        if rows <= visible {
            unnamed = unnamedVisibleRows(in: outline)
        } else if let bar, let before {
            for stop in TreeScroll.stops(rows: rows, visible: visible) {
                unnamed += try await scrollTree(bar, to: NSNumber(value: stop), in: outline)
                if let row = visibleRow(name, prefix: prefix, folder: folder, in: outline) {
                    context.log("tree: scrolled to \(name)")
                    return .found(row)
                }
            }
            _ = try await scrollTree(bar, to: before, in: outline)
        }
        return TreeLook(notFound: TreeSight(
            rows: rows, visible: visible, canScroll: bar != nil && before != nil, unnamed: unnamed,
            rowsAfter: outline.count(kAXRowsAttribute)
        ))
    }

    /// `folder`: only a row with a disclosure button (a submodule's `.git` file has the repository folder's name).
    func visibleRow(
        _ name: String, prefix: Bool = false, folder: Bool = false, in outline: AXElement
    ) -> AXElement? {
        outline.elements(kAXVisibleRowsAttribute).first { row in
            guard let shown = Self.treeName(row), prefix ? shown.hasPrefix(name) : shown == name else { return false }
            return !folder || AXSearch.first(AXQuery(role: kAXButtonRole), under: row) != nil
        }
    }

    private func unnamedVisibleRows(in outline: AXElement) -> Int {
        outline.elements(kAXVisibleRowsAttribute).count { Self.treeName($0) == nil }
    }

    /// Moves the scroll bar, then waits until every visible row has its name; the number of rows that never had one.
    private func scrollTree(_ bar: AXElement, to value: NSNumber, in outline: AXElement) async throws -> Int {
        try gate.setAttribute(kAXValueAttribute, to: value, on: bar)
        try await Waiter.pause(Timing.treeScrollPause)
        var unnamed = 0
        _ = try await Waiter.until(timeout: Timing.treeScrollWait, poll: Timing.treePoll) {
            unnamed = unnamedVisibleRows(in: outline)
            return unnamed == 0
        }
        return unnamed
    }
}
