import CoreKit
import Foundation

/// Why a diff tab could not be read (`DiffBody.failed`): the typed error, so the tab words it in its `\.locale`'s
/// language.
enum DiffLoadFailure: Sendable, Equatable {
    /// The diff could not be read from git.
    case git(GitError)
    /// The conflicted file could not be read.
    case file(TextFileError)

    func message(locale: Locale) -> String {
        switch self {
        case let .git(error): error.message(locale: locale)
        case let .file(error): error.message(locale: locale)
        }
    }
}
