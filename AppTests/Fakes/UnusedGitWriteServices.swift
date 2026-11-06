import CoreKit
import Foundation

/// The git service no fake-based workspace test reaches yet (commit): each call fails.
struct UnusedGitWriteServices: GitCommitting {
    func commit(message _: String, amend _: Bool, in _: URL) async throws(GitError) -> GitCommitResult {
        throw .gitNotFound
    }
}
