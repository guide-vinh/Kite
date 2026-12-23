import AppKit

/// The left mouse over the Files tree, seen by a local event monitor before the window handles it: a press on a row
/// (`TreeRowPress.rowForTable`) goes straight to the list's table, which selects, drags (the pressed row, its own
/// picture) and takes ⌘- and ⇧-clicks as AppKit does; the rows' SwiftUI gestures never see it. A plain press on a row
/// that is not selected first selects it in the tree's model (`TreeRowPressTree.pressed`), never in the table: whether
/// or not the list has caught up when the drag starts, the table drags the pressed row alone. When the press ends as a
/// click on the same row, the tree hears of it (`TreeRowPressTree.clicked`: keyboard, double click). Every other event
/// goes on untouched.
@MainActor
final class TreeRowPressMonitor {
    /// A press handed to the table: its row and URL, and how many clicks it is.
    private struct Press {
        let row: Int
        let url: URL
        let clickCount: Int
        weak var table: NSTableView?
    }

    var tree = TreeRowPressTree.none
    private var monitor: Any?
    /// A press the table returned from while the button was still down, until its release.
    private var pending: Press?

    /// Watches the left mouse in `view`'s window; `tableAt` is the list's table when a press at a point in window
    /// coordinates is the table's (`TreeDropView.pressedTable`).
    func start(over view: NSView, tableAt: @escaping @MainActor (NSPoint) -> NSTableView?) {
        stop()
        let mask: NSEvent.EventTypeMask = [.leftMouseDown, .leftMouseDragged, .leftMouseUp]
        monitor = NSEvent.addLocalMonitorForEvents(matching: mask) { [weak self, weak view] event in
            let isTaken = MainActor.assumeIsolated {
                guard let self, let view, let window = event.window, window === view.window else {
                    return false
                }
                let table = event.type == .leftMouseDown ? tableAt(event.locationInWindow) : nil
                let isActiveKey = NSApp.isActive && window.isKeyWindow
                return self.handle(event, table: table, isActiveKeyWindow: isActiveKey, deliver: Self.mouseDown) == nil
            }
            return isTaken ? nil : event
        }
    }

    func stop() {
        if let monitor {
            NSEvent.removeMonitor(monitor)
        }
        monitor = nil
        pending = nil
    }

    /// One left-mouse event in the tree's window; `nil` when the table took it. `deliver` gives the table the press
    /// and returns the event the press ended with, or `nil` while the button is still down (`internal` for tests, which
    /// never let a table track the mouse).
    func handle(
        _ event: NSEvent, table: NSTableView?, isActiveKeyWindow: Bool,
        deliver: @MainActor (NSTableView, NSEvent) -> NSEvent?
    ) -> NSEvent? {
        switch event.type {
        case .leftMouseDown:
            pending = nil
            guard let table, let press = press(event, in: table, isActiveKeyWindow: isActiveKeyWindow) else {
                return event
            }
            if TreeRowPress.selectsRow(modifiers: event.modifierFlags, isSelected: tree.isSelected(press.url)) {
                tree.pressed(press.url)
            }
            if let end = deliver(table, event), end.type == .leftMouseUp {
                finish(press, releasedAt: end.locationInWindow)
            } else {
                pending = press
            }
            return nil
        case .leftMouseUp:
            if let pending {
                finish(pending, releasedAt: event.locationInWindow)
            }
            pending = nil
        default:
            pending = nil // The button moved on its own: a drag, not a click.
        }
        return event
    }

    /// The press of `event` when it is the table's, else `nil`.
    private func press(_ event: NSEvent, in table: NSTableView, isActiveKeyWindow: Bool) -> Press? {
        let point = table.convert(event.locationInWindow, from: nil)
        let rows = tree.rows()
        let pressed = table.row(at: point)
        let span = rows.indices.contains(pressed) ? TreeRowPress.disclosureSpan(
            rowMinX: table.rect(ofRow: pressed).minX, contentInset: Layout.sidebarListContentInset,
            depth: rows[pressed].depth, isExpandable: rows[pressed].node.isExpandable, indent: tree.indent,
            width: tree.disclosureWidth, slop: Layout.treeDisclosureHitSlop
        ) : nil
        guard let row = TreeRowPress.rowForTable(
            isActiveKeyWindow: isActiveKeyWindow, modifiers: event.modifierFlags, pressed: pressed,
            rowsInTable: table.numberOfRows, rowsInTree: rows.count, x: point.x, disclosure: span
        ) else {
            return nil
        }
        return Press(row: row, url: rows[row].node.url, clickCount: event.clickCount, table: table)
    }

    /// A press released on its own row was a click; released elsewhere, it was a drag.
    private func finish(_ press: Press, releasedAt location: NSPoint) {
        guard let table = press.table, table.row(at: table.convert(location, from: nil)) == press.row else {
            return
        }
        tree.clicked(press.url, press.clickCount)
    }

    /// The table tracks the press itself (selection, drag) and returns at its release or once a drag is under way.
    private static func mouseDown(_ table: NSTableView, _ event: NSEvent) -> NSEvent? {
        table.mouseDown(with: event)
        let end = NSApp.currentEvent
        return end?.type == .leftMouseUp ? end : nil
    }
}
