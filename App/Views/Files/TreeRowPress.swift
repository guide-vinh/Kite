import AppKit

/// Which row a press in the Files tree selects before the list's table drags (TREEMOVE B3a, Finder's rule): a drag that
/// starts on a row that is not selected drags that row and selects it; a drag that starts on a selected row drags the
/// selection, which is left alone. The list's table drags its selected rows: the rows' own gestures
/// (`takesFirstClick`, the taps in `FileTreeView`) keep a press from selecting before the drag, so without this the
/// table handed over the row selected before (ADR 2026-12-19-the-tree-s-table-drags-the-pressed-row). Pure.
enum TreeRowPress {
    /// The modifiers that make a press something other than a plain press: ⌘ and ⇧ change the selection themselves,
    /// ⌃ is a right click.
    static let otherPresses: NSEvent.ModifierFlags = [.command, .shift, .control]

    /// The row to select at the first drag event of a press on row `pressed` (`nil`: off the rows), with `selected`
    /// selected then; `nil` when the selection stays as it is.
    static func rowToSelect(pressed: Int?, selected: IndexSet, modifiers: NSEvent.ModifierFlags) -> Int? {
        guard let pressed, pressed >= 0, !selected.contains(pressed) else {
            return nil
        }
        return modifiers.isDisjoint(with: otherPresses) ? pressed : nil
    }
}
