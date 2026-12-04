import CoreKit
import Foundation

/// What the Chat composer reads from the Chat (CHATSEND): the session's activity and the newest prompt shown.
extension ChatViewModel {
    /// The id of the newest user prompt in the list (searched from the end, where a new one lands); `nil` without one.
    var lastUserPromptID: ChatItem.ID? {
        items.last { item in
            if case .userPrompt = item.kind {
                return true
            }
            return false
        }?.id
    }

    /// The tab's Claude Code session as the composer sees it (the Chat's state and the facts' status).
    var composerActivity: ChatComposerRules.Activity {
        ChatComposerRules.Activity(state: state, status: sessionStatus)
    }
}
