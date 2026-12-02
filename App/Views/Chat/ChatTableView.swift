import AppKit

/// The Chat list's table: never takes the keyboard (typing stays in the terminal; text inside rows is still
/// selectable) and selects no rows.
final class ChatTableView: NSTableView {
    override var acceptsFirstResponder: Bool {
        false
    }
}
