import CoreKit

/// Why a tab has no session baseline (FR-GIT-22, FR-GIT-25).
enum AISessionBaselineFailure: Sendable, Equatable {
    case notARepository
    /// Too many or too large untracked files to record (`GitError.snapshotTooLarge`).
    case tooLarge
    /// Any other git error.
    case failed(GitError)

    init(_ error: GitError) {
        switch error {
        case .notARepository: self = .notARepository
        case .snapshotTooLarge: self = .tooLarge
        default: self = .failed(error)
        }
    }
}
