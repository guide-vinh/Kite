import CoreKit
import Foundation

/// Maps an unsuccessful git `ProcessResult` to a `GitError`.
/// stderr is only inspected here; it is never logged, stored in an error or shown.
enum GitFailureClassifier {
    /// Git's exit code for fatal errors (`die()`).
    static let fatalExitCode: Int32 = 128
    /// Printed by git (English, guaranteed by `LC_ALL=C`) when no repository is found.
    static let notARepositoryMarker = "not a git repository"

    /// - exit 128 and stderr mentions "not a git repository" → `.notARepository`;
    /// - any other exit code → `.commandFailed(exitCode:)`;
    /// - killed by a signal → `.commandFailed(exitCode: -signal)` (negative, like `subprocess` in Python),
    ///   so a signal can never be mistaken for a real exit code.
    static func error(for result: ProcessResult) -> GitError {
        switch result.status {
        case let .exited(code):
            if code == fatalExitCode, mentionsNotARepository(result.standardError) {
                return .notARepository
            }
            return .commandFailed(exitCode: code)
        case let .signaled(signal):
            return .commandFailed(exitCode: -signal)
        }
    }

    private static func mentionsNotARepository(_ standardError: Data) -> Bool {
        String(decoding: standardError, as: UTF8.self).contains(notARepositoryMarker)
    }
}
