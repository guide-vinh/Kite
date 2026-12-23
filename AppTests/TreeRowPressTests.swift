import AppKit
@testable import Kite
import Testing

/// TREEMOVE B3a round 2: a press on a Files tree row in the key window goes straight to the list's table, which then
/// drags the PRESSED row (held back by the rows' gestures, it dragged the row under the moved pointer); a press on the
/// disclosure button, a right click, an activating click and a press off the rows stay the window's. A click that ends
/// on its row tells the tree (keyboard, double click). The events are fed to `TreeRowPressMonitor.handle` with a fake
/// table press, never posted and never tracked by a table: no drag starts.
@MainActor
struct TreeRowPressTests {
    private static let root = URL(fileURLWithPath: "/tmp/tm")

    private func forTable(
        active: Bool = true, _ modifiers: NSEvent.ModifierFlags = [], pressed: Int? = 2, table: Int = 4,
        tree: Int = 4, x: CGFloat = 100, disclosure: ClosedRange<CGFloat>? = nil
    ) -> Int? {
        TreeRowPress.rowForTable(
            isActiveKeyWindow: active, modifiers: modifiers, pressed: pressed, rowsInTable: table, rowsInTree: tree,
            x: x, disclosure: disclosure
        )
    }

    @Test func aPressOnARowInTheKeyWindowIsTheTables() {
        #expect(forTable() == 2)
        for modifier in [NSEvent.ModifierFlags.command, .shift, .option] {
            #expect(forTable(modifier) == 2, "⌘, ⇧ and ⌥ presses are the table's own")
        }
        #expect(forTable(x: 40, disclosure: 10 ... 30) == 2, "beside the disclosure button")
    }

    @Test func otherPressesStayTheWindows() {
        #expect(forTable(active: false) == nil, "the activating click is the rows' own (UX1-12)")
        #expect(forTable(.control) == nil, "a right click")
        #expect(forTable(pressed: nil) == nil)
        #expect(forTable(pressed: -1) == nil, "off the rows")
        #expect(forTable(pressed: 4) == nil, "past the tree's rows")
        #expect(forTable(table: 5) == nil, "the rows are being updated")
        #expect(forTable(x: 20, disclosure: 10 ... 30) == nil, "on the disclosure button")
    }

    @Test func theDisclosureSpanFollowsTheDepth() {
        let span = TreeRowPress.disclosureSpan(
            rowMinX: 0, contentInset: 16, depth: 2, isExpandable: true, indent: 14, width: 12, slop: 4
        )
        #expect(span == 40 ... 60)
        #expect(TreeRowPress.disclosureSpan(
            rowMinX: 0, contentInset: 16, depth: 2, isExpandable: false, indent: 14, width: 12, slop: 4
        ) == nil, "a file row has no button")
    }

    @Test func onlyAPlainPressOnARowNotSelectedSelectsIt() {
        #expect(TreeRowPress.selectsRow(modifiers: [], isSelected: false))
        #expect(TreeRowPress.selectsRow(modifiers: .option, isSelected: false))
        #expect(!TreeRowPress.selectsRow(modifiers: [], isSelected: true), "a drag keeps the several rows")
        for modifier in [NSEvent.ModifierFlags.command, .shift, [.command, .shift]] {
            #expect(!TreeRowPress.selectsRow(modifiers: modifier, isSelected: false), "the table's own gesture")
        }
    }

    private func makeMonitor(
        selected: Set<String> = [], presses: @escaping @MainActor (URL) -> Void = { _ in },
        clicks: @escaping @MainActor (URL, Int) -> Void
    ) -> TreeRowPressMonitor {
        let rows = (0 ..< 4).map { index in
            FileTreeRow(node: FileNodeFactory.file("f\(index).txt", in: Self.root), depth: 0, isExpanded: false)
        }
        let monitor = TreeRowPressMonitor()
        monitor.tree = TreeRowPressTree(
            rows: { rows }, indent: 14, disclosureWidth: 12,
            isSelected: { selected.contains($0.lastPathComponent) }, pressed: presses, clicked: clicks
        )
        return monitor
    }

    @Test func aPressGoesToTheTableAtOnceAndAClickOnItsRowTellsTheTree() throws {
        let fixture = RowsTableFixture(rows: 4)
        var clicked: [String] = []
        let monitor = makeMonitor { clicked.append("\($0.lastPathComponent) \($1)") }
        var delivered: [Int] = []
        let down = try #require(fixture.event(.leftMouseDown, atRow: 2))
        let up = try #require(fixture.event(.leftMouseUp, atRow: 2))
        let taken = monitor.handle(down, table: fixture.table, isActiveKeyWindow: true) { table, event in
            delivered.append(table.row(at: table.convert(event.locationInWindow, from: nil)))
            return up
        }
        #expect(taken == nil, "the window never sees the press")
        #expect(delivered == [2], "the table got the press on row 2 itself")
        #expect(clicked == ["f2.txt 1"])
        let second = try #require(fixture.event(.leftMouseDown, atRow: 2, clickCount: 2))
        _ = monitor.handle(second, table: fixture.table, isActiveKeyWindow: true) { _, _ in up }
        #expect(clicked == ["f2.txt 1", "f2.txt 2"], "a double click opens the row")
    }

    /// Finder's rule: the pressed row is selected in the model before the table has the press; the table's own
    /// selection is left alone, so the drag it starts carries the pressed row whatever the list has drawn by then.
    @Test func aPressSelectsItsRowBeforeTheTableHasIt() throws {
        let fixture = RowsTableFixture(rows: 4)
        var order: [String] = []
        let monitor = makeMonitor(
            selected: ["f1.txt", "f3.txt"], presses: { order.append($0.lastPathComponent) }, clicks: { _, _ in }
        )
        func press(_ row: Int, _ modifiers: NSEvent.ModifierFlags = []) throws -> [String] {
            order = []
            let down = try #require(fixture.event(.leftMouseDown, atRow: row, modifiers: modifiers))
            _ = monitor.handle(down, table: fixture.table, isActiveKeyWindow: true) { table, _ in
                order.append("table \(table.selectedRowIndexes.count)")
                return nil
            }
            return order
        }
        #expect(try press(2) == ["f2.txt", "table 0"])
        #expect(try press(1) == ["table 0"], "one of several selected rows")
        #expect(try press(2, .command) == ["table 0"])
        #expect(try press(2, .shift) == ["table 0"])
        let down = try #require(fixture.event(.leftMouseDown, atRow: 2))
        order = []
        _ = monitor.handle(down, table: fixture.table, isActiveKeyWindow: false) { _, _ in nil }
        #expect(order.isEmpty, "the activating click is the rows' own")
    }

    @Test func aDragIsNoClick() throws {
        let fixture = RowsTableFixture(rows: 4)
        var clicked: [String] = []
        let monitor = makeMonitor { clicked.append("\($0.lastPathComponent) \($1)") }
        let down = try #require(fixture.event(.leftMouseDown, atRow: 1))
        let elsewhere = try #require(fixture.event(.leftMouseUp, atRow: 3))
        _ = monitor.handle(down, table: fixture.table, isActiveKeyWindow: true) { _, _ in elsewhere }
        _ = monitor.handle(down, table: fixture.table, isActiveKeyWindow: true) { _, _ in nil } // Still down.
        let dragged = try #require(fixture.event(.leftMouseDragged, atRow: 1))
        let up = try #require(fixture.event(.leftMouseUp, atRow: 1))
        _ = monitor.handle(dragged, table: nil, isActiveKeyWindow: true) { _, _ in nil }
        _ = monitor.handle(up, table: nil, isActiveKeyWindow: true) { _, _ in nil }
        #expect(clicked.isEmpty, "released on another row, or dragged before the release")
    }

    @Test func aPressLeftToTheWindowIsNotDelivered() throws {
        let fixture = RowsTableFixture(rows: 4)
        let monitor = makeMonitor { _, _ in }
        let down = try #require(fixture.event(.leftMouseDown, atRow: 2))
        var delivered = false
        let passed = monitor.handle(down, table: fixture.table, isActiveKeyWindow: false) { _, _ in
            delivered = true
            return nil
        }
        #expect(passed === down && !delivered, "an activating click goes to the rows as before")
        #expect(monitor.handle(down, table: nil, isActiveKeyWindow: true) { _, _ in nil } === down, "not the tree's")
    }
}
