import CoreGraphics
import Foundation

/// What `TreeRowPressMonitor` needs from the Files tree (`FileTreeView` through `TreeDropArea`): its rows in table
/// order, where a row's disclosure button is, which rows are selected, and what a press and a click on a row do.
struct TreeRowPressTree {
    /// The tree's visible rows, in the order of the table's rows.
    var rows: @MainActor () -> [FileTreeRow]
    /// One tree level's indent and the disclosure button's width, at the current text size (`FileTreeRowView`).
    var indent: CGFloat
    var disclosureWidth: CGFloat
    /// Whether the row at the URL is selected (one of several counts).
    var isSelected: @MainActor (_ url: URL) -> Bool
    /// A plain press on a row that is not selected: the row is selected, nothing opens yet
    /// (`FileTreeSelectionViewModel.rowPressed`).
    var pressed: @MainActor (_ url: URL) -> Void
    /// A click (not a drag) on the row at the URL ended, as the `clickCount`th click: a row its press selected
    /// opens, the tree takes the keyboard (FIXBASICS7), a second click opens the row (a
    /// permanent tab, or a folder opens or closes).
    var clicked: @MainActor (_ url: URL, _ clickCount: Int) -> Void

    /// No tree yet: no rows, so every press is left to the window.
    static var none: Self {
        Self(
            rows: { [] }, indent: 0, disclosureWidth: 0, isSelected: { _ in false }, pressed: { _ in },
            clicked: { _, _ in }
        )
    }
}
