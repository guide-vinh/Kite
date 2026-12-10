import Foundation
import Observation

/// Asks "Do you want to save the changes…?" in a workspace's window and waits for the answer.
///
/// `ask` publishes `prompt` (the view shows a dialog for it) and suspends until `answer(_:)`. A newer question
/// cancels a pending one, so no caller waits forever.
@MainActor
@Observable
final class UnsavedChangesPrompter {
    /// The question on screen; `nil` when none is pending.
    private(set) var prompt: UnsavedChangesPrompt?

    @ObservationIgnored private var continuation: CheckedContinuation<UnsavedChangesChoice, Never>?

    /// Shows the question for `fileNames` (one question for all of them) and returns the user's choice: `.save` is
    /// Save (Save All for several files).
    func ask(fileNames: [String], reason: UnsavedChangesPrompt.Reason) async -> UnsavedChangesChoice {
        answer(.cancel)
        return await withCheckedContinuation { continuation in
            self.continuation = continuation
            prompt = UnsavedChangesPrompt(fileNames: fileNames, reason: reason)
        }
    }

    /// Answers the pending question (does nothing when none is pending).
    func answer(_ choice: UnsavedChangesChoice) {
        let pending = continuation
        continuation = nil
        prompt = nil
        pending?.resume(returning: choice)
    }

    /// The dialog went away without a button (Escape, or the window closed): cancels the question `id` if it is
    /// still the pending one. A button's own answer, given in the same event, wins.
    func dismissed(_ id: UUID?) {
        guard let id, prompt?.id == id else {
            return
        }
        answer(.cancel)
    }
}
