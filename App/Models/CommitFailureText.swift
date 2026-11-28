import CoreKit
import Foundation

/// A line of the commit failure card (git spec §6), kept typed so the card words it in its `\.locale`'s language.
enum CommitFailureText: Sendable, Equatable {
    /// "The commit was rejected".
    case rejected
    /// The amended commit is no longer the last one.
    case amendStale
    /// git has no user.name / user.email.
    case identityHint
    /// The error's own message.
    case error(GitError)

    func text(locale: Locale) -> String {
        text(bundle: LocalizedBundle.bundle(for: locale), locale: locale)
    }

    func text(bundle: Bundle, locale: Locale) -> String {
        switch self {
        case .rejected: GitCommitText.rejectedTitle(bundle: bundle, locale: locale)
        case .amendStale: GitCommitText.amendStale(bundle: bundle, locale: locale)
        case .identityHint: GitCommitText.identityHint(bundle: bundle, locale: locale)
        case let .error(error): error.message(locale: locale)
        }
    }
}
