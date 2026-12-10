import CoreKit

/// The Amend toggle as a pure state machine (git spec §6), the shape of `GitDiscardFlow`:
/// `off → loading → confirming → on → off`. Only `.confirm` on the card reaches `.on`, and `amended` is what the commit
/// reads, so no amend can happen without the user's answer.
struct CommitAmendFlow: Sendable, Equatable {
    enum Phase: Sendable, Equatable {
        case off
        /// The last commit is being read; the card is not up yet.
        case loading
        /// The card is up.
        case confirming(GitCommitSummary)
        /// Confirmed: `previousDraft` is what the field held before the last message replaced it.
        case on(GitCommitSummary, previousDraft: String)
    }

    enum Event: Sendable, Equatable {
        /// The toggle turned on.
        case request
        /// The last commit arrived; `nil`: there is none.
        case loaded(GitCommitSummary?)
        /// Cancel, esc, a click outside the card, another card opening.
        case cancel
        /// The card's Amend or ⌘↩, with what the field holds now.
        case confirm(draft: String)
        /// The toggle turned off, or amending stopped being allowed.
        case turnOff
        /// The amend ran, or there is nothing left to amend: the field keeps what it has.
        case finish
    }

    enum Command: Sendable, Equatable {
        case loadLastCommit
        /// The field's text changes to this.
        case setDraft(String)
    }

    private(set) var phase = Phase.off

    /// The commit a confirmed amend replaces.
    var amended: GitCommitSummary? {
        if case let .on(summary, _) = phase {
            return summary
        }
        return nil
    }

    /// The commit the card asks about.
    var asking: GitCommitSummary? {
        if case let .confirming(summary) = phase {
            return summary
        }
        return nil
    }

    @discardableResult
    mutating func apply(_ event: Event) -> Command? {
        switch (event, phase) {
        case (.request, .off):
            phase = .loading
            return .loadLastCommit
        case let (.loaded(summary?), .loading):
            phase = .confirming(summary)
        case (.loaded(nil), .loading), (.cancel, .loading), (.cancel, .confirming):
            phase = .off
        case let (.confirm(draft), .confirming(summary)):
            phase = .on(summary, previousDraft: draft)
            return .setDraft(summary.message)
        case let (.turnOff, .on(_, previousDraft)):
            phase = .off
            return .setDraft(previousDraft)
        case (.finish, .on):
            phase = .off
        default:
            break
        }
        return nil
    }
}
