import CoreKit
import Foundation

/// Maps an unsuccessful git `ProcessResult` to a `GitError`.
/// stderr is only inspected here; it is never logged or parsed. `.commitFailed(output:)` and `.switchFailed(output:)`
/// carry git's output as opaque data for display (ADR 0010 amendments); no other error stores it.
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

    /// A failed `git switch`: like `error(for:)`, except that a non-zero exit carries git's output for display
    /// (`.switchFailed(output:)`), because an exit code alone tells the user nothing. Never parsed, never logged.
    static func switchError(for result: ProcessResult) -> GitError {
        let general = error(for: result)
        guard case .exited = result.status, case .commandFailed = general else { return general }
        return .switchFailed(output: output(of: result, maxBytes: GitKitLimits.switchOutputMaxBytes))
    }

    /// stdout + stderr, capped at `maxBytes`, decoded lossily (display only).
    static func output(of result: ProcessResult, maxBytes: Int) -> String {
        String(decoding: (result.standardOutput + result.standardError).prefix(maxBytes), as: UTF8.self)
    }

    private static func mentionsNotARepository(_ standardError: Data) -> Bool {
        String(decoding: standardError, as: UTF8.self).contains(notARepositoryMarker)
    }
}
