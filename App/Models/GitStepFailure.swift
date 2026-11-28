import CoreKit
import Foundation

/// A git error and the step it stopped, as the branch popup, a switch card and the Changes panel's banner word it
/// (`BranchPopupText.failure`: `.commandFailed` becomes a sentence about the step). Kept typed, so the view words it
/// in its `\.locale`'s language.
struct GitStepFailure: LocaleMessageError, Sendable, Equatable {
    let error: GitError
    let step: BranchGitStep

    var errorDescription: String? {
        BranchPopupText.failure(error, during: step)
    }

    func message(locale: Locale) -> String {
        BranchPopupText.failure(error, during: step, bundle: LocalizedBundle.bundle(for: locale), locale: locale)
    }
}
