import CoreKit
import Foundation

/// The one-time trust step before a git action the user starts (commit, stage, unstage, discard, switch, stash and
/// switch, create branch, worktree add / remove): when the repository has code of its own that git would run (hooks,
/// a repository-set `core.hooksPath`, signing programs, merge / filter / diff drivers), the user is asked first.
/// A repository without any never sees the question. Finding that code runs none of it (`RepositoryCodeInspecting`).
struct RepositoryTrustGate: Sendable {
    let inspector: any RepositoryCodeInspecting
    let prompter: any RepositoryTrustPrompting

    /// - Parameters:
    ///   - repository: the folder the action runs in (any folder inside the repository).
    ///   - origin: the project whose window shows the question.
    /// - Throws: the inspection's git error (the action is then not run).
    @MainActor
    func authorize(
        _ action: RepositoryTrustAction, in repository: URL, origin: URL
    ) async throws(GitError) -> RepositoryTrustDecision {
        let report = try await inspector.repositoryCode(in: repository)
        guard !report.isEmpty else { return .withRepositoryHooks }
        return await prompter.decide(RepositoryTrustRequest(action: action, report: report, origin: origin))
    }
}
