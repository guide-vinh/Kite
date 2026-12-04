import Foundation
import Observation

/// Asks "N terminals are still running commands" (Update When They Finish / Update Now / Later) in a workspace's
/// window before an update relaunch (UPDATEWAIT) and waits for the answer.
///
/// `ask` publishes `prompt` (the view shows a dialog for it) and suspends until `answer(_:)`. A newer question answers
/// a pending one with Later, so no caller waits forever; a dismissal without a button is Later too.
@MainActor
@Observable
final class UpdateWaitPrompter {
    /// The question on screen; `nil` when none is pending.
    private(set) var prompt: UpdateWaitPrompt?

    @ObservationIgnored private var continuation: CheckedContinuation<UpdateWaitChoice, Never>?

    /// Shows `prompt` and returns the choice.
    func ask(_ prompt: UpdateWaitPrompt) async -> UpdateWaitChoice {
        answer(.later)
        return await withCheckedContinuation { continuation in
            self.continuation = continuation
            self.prompt = prompt
        }
    }

    /// Answers the pending question (does nothing when none is pending).
    func answer(_ choice: UpdateWaitChoice) {
        let pending = continuation
        continuation = nil
        prompt = nil
        pending?.resume(returning: choice)
    }

    /// The dialog went away without a button (Escape, or the window closed): Later for the question `id` if it is
    /// still the pending one. A button's own answer, given in the same event, wins.
    func dismissed(_ id: UUID?) {
        guard let id, prompt?.id == id else {
            return
        }
        answer(.later)
    }
}
