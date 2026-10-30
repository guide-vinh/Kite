import Foundation
import Observation

/// Asks "Do you want to terminate running processes…?" (Terminate / Cancel) in a workspace's window and waits for the
/// answer.
///
/// `ask` publishes `prompt` (the view shows a dialog for it) and suspends until `answer(_:)`. A newer question
/// cancels a pending one, so no caller waits forever.
@MainActor
@Observable
final class TerminalTerminationPrompter {
    /// The question on screen; `nil` when none is pending.
    private(set) var prompt: TerminalTerminationPrompt?

    @ObservationIgnored private var continuation: CheckedContinuation<Bool, Never>?

    /// Shows `prompt` and returns `true` for Terminate, `false` for Cancel.
    func ask(_ prompt: TerminalTerminationPrompt) async -> Bool {
        answer(false)
        return await withCheckedContinuation { continuation in
            self.continuation = continuation
            self.prompt = prompt
        }
    }

    /// Answers the pending question (does nothing when none is pending): `true` = Terminate.
    func answer(_ terminate: Bool) {
        let pending = continuation
        continuation = nil
        prompt = nil
        pending?.resume(returning: terminate)
    }

    /// The dialog went away without a button (Escape, or the window closed): cancels the question `id` if it is
    /// still the pending one. A button's own answer, given in the same event, wins.
    func dismissed(_ id: UUID?) {
        guard let id, prompt?.id == id else {
            return
        }
        answer(false)
    }
}
