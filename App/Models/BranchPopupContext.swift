import CoreKit
import Foundation

/// Where HEAD is when the popup opens, and what that allows (git spec §1 lines "Detached HEAD", "No commits yet",
/// "Merge /
/// rebase in progress"). Pure; built from the git panel's state.
struct BranchPopupContext: Sendable, Equatable {
    let head: GitHeadDisplay
    let operation: GitOperation

    /// `nil` unless a status with a known HEAD is shown: there is nothing to list.
    init?(state: GitPanelState) {
        guard case let .ready(presentation) = state, presentation.head != .unknown else {
            return nil
        }
        head = presentation.head
        operation = presentation.operation
    }

    init(head: GitHeadDisplay, operation: GitOperation) {
        self.head = head
        self.operation = operation
    }

    var isUnborn: Bool {
        if case .unborn = head {
            return true
        }
        return false
    }

    /// A merge or rebase is in progress: the list opens, but ↩ and Create are disabled.
    var isBlocked: Bool {
        operation != .none
    }

    /// The name a new branch starts from: the branch, the detached commit or the unborn branch.
    var sourceName: String {
        switch head {
        case let .branch(name), let .unborn(name): name
        case let .detached(shortID): shortID
        case .unknown: ""
        }
    }

    /// Why switching is disabled, or `nil`.
    func blockedReason(bundle: Bundle = .main, locale: Locale = .current) -> String? {
        switch operation {
        case .none:
            nil
        case .merging:
            String(localized: "git.branch.switchBlocked.operation", table: "Git", bundle: bundle, locale: locale)
        case .rebasing:
            String(localized: "git.branch.switchBlocked.rebase", table: "Git", bundle: bundle, locale: locale)
        }
    }
}
