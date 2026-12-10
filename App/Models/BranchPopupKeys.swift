/// What the popup's keys do right now (git spec §2, brief 29B fix 2 F1). The view model acts on this and the footer
/// shows it, so a hint cannot promise what its key would not do. Pure.
struct BranchPopupKeys: Sendable, Equatable {
    /// What ↩ does.
    enum ReturnAction: Sendable, Equatable {
        case nothing
        /// The current branch is selected: the popup just closes.
        case close
        /// Switches to this branch.
        case switchBranch(String)
        /// The create row is selected.
        case create
    }

    let returnAction: ReturnAction
    /// ⌘↩ creates the typed name.
    let commandReturnCreates: Bool
    /// ↑ ↓ have somewhere to go.
    let movesSelection: Bool

    /// The footer shows ⌘↩: a branch row is selected and a create row exists. On the create row ↩ already says it, and
    /// one action gets one hint; ⌘↩ still works there.
    var showsCommandReturnHint: Bool {
        commandReturnCreates && returnAction != .create
    }

    /// `context`: `nil` while there is nothing to list. Only the plain list takes keys: while git runs or a card shows,
    /// ↩ and ⌘↩ belong to the flow.
    init(content: BranchPopupContent, selectedIndex: Int, context: BranchPopupContext?, phase: BranchSwitchPhase) {
        guard phase == .list else {
            returnAction = .nothing
            commandReturnCreates = false
            movesSelection = false
            return
        }
        let canCreate = content.createRow?.isEnabled == true
        commandReturnCreates = canCreate
        movesSelection = content.selectableCount > 1
        if content.rows.indices.contains(selectedIndex) {
            returnAction = Self.action(on: content.rows[selectedIndex], context: context)
        } else {
            returnAction = canCreate ? .create : .nothing
        }
    }

    private static func action(on row: BranchPopupRow, context: BranchPopupContext?) -> ReturnAction {
        if row.isCurrent {
            return .close
        }
        return context?.isBlocked == false ? .switchBranch(row.title) : .nothing
    }
}
