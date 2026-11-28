import CoreKit
import Foundation

/// A note for the workspace's error banner from the Changes panel that is not a git error (`GitStepFailure` reports
/// those). The banner words it in its `\.locale`'s language.
enum GitChangesFailure: Error, LocaleMessageError, Equatable {
    /// `files` untracked files were not moved to the Trash: they are no longer untracked.
    case trashSkipped(files: Int)

    var errorDescription: String? {
        message(bundle: .main, locale: .current)
    }

    func message(locale: Locale) -> String {
        message(bundle: LocalizedBundle.bundle(for: locale), locale: locale)
    }

    private func message(bundle: Bundle, locale: Locale) -> String {
        switch self {
        case let .trashSkipped(files):
            GitChangesText.trashSkipped(files, bundle: bundle, locale: locale)
        }
    }
}
