import AppKit
@testable import Kite
import Testing

/// TREEMOVE B3a: the list's table drags its selected rows, so a drag that starts on a row that is not selected selects
/// that row first (Finder's rule); a drag of a selected row and a plain click leave the selection alone. The events are
/// fed to `TreeRowPressMonitor.handle`, never posted: no drag starts.
@MainActor
struct TreeRowPressTests {
    @Test func aPlainPressOnARowThatIsNotSelectedSelectsIt() {
        #expect(TreeRowPress.rowToSelect(pressed: 2, selected: [0], modifiers: []) == 2)
        #expect(TreeRowPress.rowToSelect(pressed: 2, selected: [], modifiers: []) == 2)
        #expect(TreeRowPress.rowToSelect(pressed: 2, selected: [0], modifiers: .option) == 2, "⌥ (a copy) too")
    }

    @Test func aPressOnTheSelectionOrOffTheRowsSelectsNothing() {
        #expect(TreeRowPress.rowToSelect(pressed: 0, selected: [0], modifiers: []) == nil)
        #expect(TreeRowPress.rowToSelect(pressed: 1, selected: [0, 1], modifiers: []) == nil)
        #expect(TreeRowPress.rowToSelect(pressed: nil, selected: [0], modifiers: []) == nil)
        #expect(TreeRowPress.rowToSelect(pressed: -1, selected: [0], modifiers: []) == nil)
    }

    @Test func aPressWithCommandShiftOrControlSelectsNothing() {
        for modifier in [NSEvent.ModifierFlags.command, .shift, .control] {
            #expect(TreeRowPress.rowToSelect(pressed: 2, selected: [0], modifiers: modifier) == nil)
        }
    }

    @Test func theFirstDragEventSelectsThePressedRow() throws {
        let fixture = RowsTableFixture(rows: 4)
        fixture.table.selectRowIndexes([0], byExtendingSelection: false)
        let monitor = TreeRowPressMonitor()
        try monitor.handle(#require(fixture.event(.leftMouseDown, atRow: 2))) { _ in fixture.table }
        #expect(fixture.table.selectedRowIndexes == [0], "the press alone selects nothing")
        try monitor.handle(#require(fixture.event(.leftMouseDragged, atRow: 2))) { _ in fixture.table }
        #expect(fixture.table.selectedRowIndexes == [2], "the table then drags row 2, not row 0")
    }

    @Test func aClickOrADragOfTheSelectedRowLeavesTheSelection() throws {
        let fixture = RowsTableFixture(rows: 4)
        fixture.table.selectRowIndexes([0, 1], byExtendingSelection: false)
        let monitor = TreeRowPressMonitor()
        try monitor.handle(#require(fixture.event(.leftMouseDown, atRow: 2))) { _ in fixture.table }
        try monitor.handle(#require(fixture.event(.leftMouseUp, atRow: 2))) { _ in fixture.table }
        try monitor.handle(#require(fixture.event(.leftMouseDragged, atRow: 2))) { _ in fixture.table }
        #expect(fixture.table.selectedRowIndexes == [0, 1], "a release forgets the press")
        try monitor.handle(#require(fixture.event(.leftMouseDown, atRow: 1))) { _ in fixture.table }
        try monitor.handle(#require(fixture.event(.leftMouseDragged, atRow: 1))) { _ in fixture.table }
        #expect(fixture.table.selectedRowIndexes == [0, 1], "the selection is dragged as it is")
        let commandPress = try #require(fixture.event(.leftMouseDown, atRow: 3, modifiers: .command))
        monitor.handle(commandPress) { _ in fixture.table }
        try monitor.handle(#require(fixture.event(.leftMouseDragged, atRow: 3))) { _ in fixture.table }
        #expect(fixture.table.selectedRowIndexes == [0, 1], "⌘ is the table's own")
    }
}
