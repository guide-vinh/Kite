import Foundation
import Observation

/// Asks Replace / Keep Both / Cancel for one dropped item and waits for the answer, like `UnsavedChangesPrompter`.
@MainActor
@Observable
final class FileImportPrompter {
    /// The question on screen; `nil` when none is pending.
    private(set) var question: FileImportQuestion?
    /// The dialog's "Apply to all": the answer also stands for the drop's later conflicts. Off at every new drop.
    var appliesToAll = false

    @ObservationIgnored private var continuation: CheckedContinuation<FileImportChoice, Never>?

    func ask(_ question: FileImportQuestion) async -> FileImportChoice {
        answer(.cancel)
        return await withCheckedContinuation { continuation in
            self.continuation = continuation
            self.question = question
        }
    }

    /// Answers the pending question (does nothing when none is pending).
    func answer(_ choice: FileImportChoice) {
        let pending = continuation
        continuation = nil
        question = nil
        pending?.resume(returning: choice)
    }

    /// The dialog went away without a button: cancels the question `id` if it is still the pending one.
    func dismissed(_ id: UUID?) {
        guard let id, question?.id == id else { return }
        answer(.cancel)
    }
}
