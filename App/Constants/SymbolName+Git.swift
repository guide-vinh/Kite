/// SF Symbols of the branch button and the branch popup (`docs/design/git/spec.md` §12).
extension SymbolName {
    /// The chevron on the branch button.
    static let branchChevron = "chevron.down"
    /// The current branch's row.
    static let branchCurrent = "checkmark"
    /// The create row.
    static let branchCreate = "plus"
    /// A validation line and the refused card's plate.
    static let branchProblem = "exclamationmark.circle"
    /// The branch popup's reason during a merge or rebase, above the rows (UX2-43).
    static let branchBlocked = "exclamationmark.triangle.fill"
    /// The progress card's plate.
    static let branchProgress = "arrow.triangle.2.circlepath"
    /// The stash confirmation card's plate.
    static let branchStash = "archivebox"
    /// A Changes row's Stage action.
    static let changeStage = "plus"
    /// A Changes row's Unstage action.
    static let changeUnstage = "minus"
    /// A Changes row's Discard action.
    static let changeDiscard = "arrow.uturn.backward"
    /// A conflicted row's Mark resolved action.
    static let changeMarkResolved = "checkmark"
    /// Amend: the field's hint and the card's plate.
    static let commitAmend = "clock.arrow.circlepath"
    /// The commit success toast.
    static let commitSuccess = "checkmark.circle"
    /// The commit failure card.
    static let commitFailure = "xmark.circle"
    /// The failure card's dismiss button.
    static let commitDismiss = "xmark"
    /// The discard card's plate.
    static let changeDiscardCard = "trash"
}

/// SF Symbols of the diff tab (`docs/design/git/spec.md` §7, §12).
extension SymbolName {
    /// The diff tab's chip.
    static let diffTab = "plus.forwardslash.minus"
    /// The rename arrow in a diff's header.
    static let diffRenameArrow = "arrow.right"
    /// The binary state.
    static let diffBinary = "photo"
    /// The large state.
    static let diffLarge = "doc.badge.ellipsis"
    /// The mode state.
    static let diffMode = "terminal"
    /// A state with nothing to show.
    static let diffEmpty = "doc.text"
    /// A diff that could not be read.
    static let diffFailed = "exclamationmark.triangle"
    /// The chevron of a linked worktree's Changes filter pull-down (G5-C).
    static let changesFilterMenu = "chevron.down"
}
