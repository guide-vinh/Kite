import AppKit

/// The find bar's search field (brief T12 B3): an `NSSearchField` whose cell is a `TerminalFindFieldCell`.
final class TerminalFindField: NSSearchField {
    override class var cellClass: AnyClass? {
        get {
            TerminalFindFieldCell.self
        }
        set {
            super.cellClass = newValue
        }
    }

    /// The field editor that forwards text-finder actions, or nil if the cell is not the expected one.
    var finderEditor: TerminalFindFieldEditor? {
        (cell as? TerminalFindFieldCell)?.editor
    }
}
