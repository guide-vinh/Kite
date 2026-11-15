/// How a branch row reads (git spec §2, brief 29B fix 3 F3). Normally the selected row is the full `SelectionFill`: a
/// promise that ↩ acts. During a merge or rebase ↩ does not, so the keyboard cursor is the unfocused chip of spec line
/// 72 with label text, and the rows that cannot be switched to dim; the current row stays whole. Pure.
struct BranchPopupRowLook: Equatable {
    let selection: RowSelectionStyle
    /// The row's content; the plate behind it stays whole, so the cursor can always be found.
    let contentOpacity: Double
    /// Whether the pointer lights the row up (`CardBackground`): not during a merge or rebase, when a click cannot
    /// switch (UX2-43).
    let showsHoverPlate: Bool

    /// `isBlocked`: a merge or rebase is in progress.
    init(isSelected: Bool, isCurrent: Bool, isBlocked: Bool) {
        selection = RowSelectionStyle(isSelected: isSelected, isListFocused: !isBlocked, isWindowKey: true)
        contentOpacity = isBlocked && !isCurrent ? Layout.branchBlockedRowOpacity : Layout.fullOpacity
        showsHoverPlate = !isBlocked
    }

    /// White text on `SelectionFill`.
    var usesSelectionColors: Bool {
        selection == .focused
    }
}
