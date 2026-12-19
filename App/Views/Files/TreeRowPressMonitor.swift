import AppKit

/// The left mouse over the Files tree, seen by a local event monitor before the window handles it (every event goes
/// on untouched): a plain press on a row that is not selected, then the first drag event of that press selects that
/// row in the list's table (`TreeRowPress`), so the table, which drags its selected rows, drags the row under the
/// pointer. A click without a drag selects as before; a release or another press forgets the press.
@MainActor
final class TreeRowPressMonitor {
    private var monitor: Any?
    /// The table and the row of the press, until its first drag event or its release.
    private weak var pressedTable: NSTableView?
    private var pressedRow: Int?

    /// Watches the left mouse in `view`'s window; `tableAt` is the list's table under a point in window coordinates.
    func start(over view: NSView, tableAt: @escaping @MainActor (NSPoint) -> NSTableView?) {
        stop()
        let mask: NSEvent.EventTypeMask = [.leftMouseDown, .leftMouseDragged, .leftMouseUp]
        monitor = NSEvent.addLocalMonitorForEvents(matching: mask) { [weak self, weak view] event in
            MainActor.assumeIsolated {
                if let self, let view, event.window != nil, event.window === view.window {
                    self.handle(event, tableAt: tableAt)
                }
            }
            return event
        }
    }

    func stop() {
        if let monitor {
            NSEvent.removeMonitor(monitor)
        }
        monitor = nil
        forget()
    }

    /// One left-mouse event in the tree's window (`internal` for tests, which feed events without a monitor).
    func handle(_ event: NSEvent, tableAt: (NSPoint) -> NSTableView?) {
        switch event.type {
        case .leftMouseDown:
            forget()
            guard let table = tableAt(event.locationInWindow) else { return }
            let row = table.row(at: table.convert(event.locationInWindow, from: nil))
            let chosen = TreeRowPress.rowToSelect(
                pressed: row, selected: table.selectedRowIndexes, modifiers: event.modifierFlags
            )
            pressedTable = chosen == nil ? nil : table
            pressedRow = chosen
        case .leftMouseDragged:
            if let table = pressedTable, let row = pressedRow, row < table.numberOfRows {
                table.selectRowIndexes(IndexSet(integer: row), byExtendingSelection: false)
            }
            forget()
        default:
            forget()
        }
    }

    private func forget() {
        pressedTable = nil
        pressedRow = nil
    }
}
