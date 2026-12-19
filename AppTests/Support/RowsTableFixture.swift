import AppKit

/// A plain table with `count` rows of one column, never in a window (`TreeRowPressTests`): enough for row hit tests
/// and selection, nothing on screen and no drag.
@MainActor
final class RowsTableFixture: NSObject, NSTableViewDataSource {
    let table = NSTableView(frame: NSRect(x: 0, y: 0, width: 200, height: 200))
    private let count: Int

    init(rows count: Int) {
        self.count = count
        super.init()
        table.addTableColumn(NSTableColumn(identifier: NSUserInterfaceItemIdentifier("name")))
        table.rowHeight = 20
        table.allowsMultipleSelection = true
        table.dataSource = self
        table.reloadData()
    }

    func numberOfRows(in _: NSTableView) -> Int {
        count
    }

    /// The middle of `row` in the coordinates an event's `locationInWindow` uses.
    func centre(ofRow row: Int) -> NSPoint {
        let rect = table.rect(ofRow: row)
        return table.convert(NSPoint(x: rect.midX, y: rect.midY), to: nil)
    }

    /// A left-mouse event of `type` at the middle of `row`, with `modifiers` held, as the `clickCount`th click; it is
    /// fed, never posted.
    func event(
        _ type: NSEvent.EventType, atRow row: Int, modifiers: NSEvent.ModifierFlags = [], clickCount: Int = 1
    ) -> NSEvent? {
        NSEvent.mouseEvent(
            with: type, location: centre(ofRow: row), modifierFlags: modifiers, timestamp: 0, windowNumber: 0,
            context: nil, eventNumber: 0, clickCount: type == .leftMouseDragged ? 0 : clickCount, pressure: 1
        )
    }
}
