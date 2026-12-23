import AppKit

/// Which left presses in the Files tree go straight to the list's table (TREEMOVE B3a round 2, ADR
/// 2026-12-19-the-tree-s-table-drags-the-pressed-row). The rows' SwiftUI gestures (`takesFirstClick`, the taps in
/// `FileTreeView`) held a press back from the table until the pointer had moved, and the table then dragged the row
/// under the pointer by that time: a drag going down onto Chat's composer carried the row below the pressed one. A
/// press the table gets at once drags the pressed row with its own picture and keeps the table's ⌘- and ⇧-clicks. A
/// plain press on a row that is not selected selects it first (Finder's rule, `selectsRow`, ADR
/// 2026-12-24-a-press-selects-the-row-a-click-opens-it). Pure.
enum TreeRowPress {
    /// A press with ⌃ is a right click: the list's menu takes it as before.
    static let menuPress: NSEvent.ModifierFlags = .control
    /// A press with ⌘ or ⇧ changes a several-row selection: the table's own gesture, at the click.
    static let selectionChange: NSEvent.ModifierFlags = [.command, .shift]

    /// Whether a press handed to the table selects its row before the table has it: a plain press on a row that is
    /// not selected. A selected row keeps the selection, so a drag that starts on it leaves several rows selected.
    static func selectsRow(modifiers: NSEvent.ModifierFlags, isSelected: Bool) -> Bool {
        !isSelected && modifiers.isDisjoint(with: selectionChange)
    }

    /// The row whose press goes straight to the table, or `nil` to leave the press to the window as before: the window
    /// is not the key window of the active app (the activating click is the rows' own, UX1-12), ⌃ is held, the press is
    /// off the rows, the table and the tree disagree on the rows (being updated), or it is on a folder's disclosure
    /// button (`disclosure`, the span of x in the table's coordinates; the button is SwiftUI's).
    static func rowForTable(
        isActiveKeyWindow: Bool, modifiers: NSEvent.ModifierFlags, pressed: Int?, rowsInTable: Int, rowsInTree: Int,
        x: CGFloat, disclosure: ClosedRange<CGFloat>?
    ) -> Int? {
        guard isActiveKeyWindow, !modifiers.contains(menuPress), let pressed, pressed >= 0, pressed < rowsInTree,
              rowsInTable == rowsInTree
        else {
            return nil
        }
        if let disclosure, disclosure.contains(x) {
            return nil
        }
        return pressed
    }

    /// Where a row's disclosure button is, as x in the table's coordinates, with `slop` on both sides; `nil` for a row
    /// without one. `rowMinX`: the row's leading edge; `contentInset`: where the list starts a row's content
    /// (`Layout.sidebarListContentInset`); then `depth` indents of `indent`, then the button, `width` wide
    /// (`FileTreeRowView`).
    static func disclosureSpan(
        rowMinX: CGFloat, contentInset: CGFloat, depth: Int, isExpandable: Bool, indent: CGFloat, width: CGFloat,
        slop: CGFloat
    ) -> ClosedRange<CGFloat>? {
        guard isExpandable else {
            return nil
        }
        let start = rowMinX + contentInset + CGFloat(depth) * indent
        return (start - slop) ... (start + width + slop)
    }
}
