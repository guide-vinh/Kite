import CoreKit
import Foundation

/// When the Chat composer sends, shows Stop and shows the "waiting for a choice" notice (CHATSEND). Pure.
///
/// The session's activity comes only from what Kite already reads: the Chat's state and the facts poll's status of
/// Claude Code's pid file (`busy` is working, `waiting` is a permission prompt, dialog or other question in the TUI).
struct ChatComposerRules: Equatable {
    /// What the tab's Claude Code session is doing, as Kite knows it.
    enum Activity: Equatable {
        /// The tab runs no Claude Code (it quit), or the Chat is closed: nothing to send to.
        case noSession
        case idle
        /// Working on a turn: typed input is queued by Claude Code, and Stop can interrupt it.
        case working
        /// A permission prompt, menu or dialog in the TUI: the Chat cannot answer it, and text would land in it.
        case waitingForChoice

        init(state: ChatViewState, status: AgentSessionStatus?) {
            switch (state, status) {
            case (.closed, _), (.notAgentTab, _): self = .noSession
            case (_, .working): self = .working
            case (_, .waiting): self = .waitingForChoice
            default: self = .idle
            }
        }
    }

    var draft: String
    var activity: Activity
    /// A send is on its way (between the click and the Return).
    var isSubmitting = false
    /// Images waiting in the composer (CHATIMAGE): a message of images alone may be sent.
    var attachmentCount = 0

    /// The text that would be sent: the draft without leading and trailing blanks and line breaks; `nil` when nothing
    /// is left.
    var message: String? {
        let trimmed = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }

    var canSend: Bool {
        guard message != nil || attachmentCount > 0, !isSubmitting else {
            return false
        }
        switch activity {
        case .idle, .working: return true
        case .noSession, .waitingForChoice: return false
        }
    }

    var showsStop: Bool {
        activity == .working
    }

    var showsWaitingNotice: Bool {
        activity == .waitingForChoice
    }
}
