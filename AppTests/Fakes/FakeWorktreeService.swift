import CoreKit
import Foundation
import GitKit

/// `GitWorktreeManaging` with scripted answers (G5): validation through the real pure rules, recorded adds and
/// removals. `addGate`, when set, holds an add until it is opened (progress tests).
actor FakeWorktreeService: GitWorktreeManaging {
    /// The same fake: its tests do not tell hooks apart.
    nonisolated func withoutRepositoryHooks() -> any GitWorktreeManaging {
        self
    }

    var context: Result<GitWorktreeContext, GitError>
    var addResult: Result<GitWorktree, GitError>?
    var check: Result<GitWorktreeRemovalCheck, GitError>?
    var removeError: GitError?
    /// `baseTree(of:)`'s answer for every folder (G5-C); `nil`: no base.
    var base: Result<GitWorktreeBase?, GitError> = .success(nil)
    private(set) var baseReads = 0
    private(set) var adds: [(branch: String, repository: URL)] = []
    private(set) var removals: [(worktree: URL, consent: GitWorktreeRemovalConsent)] = []
    private var gate: CheckedContinuation<Void, Never>?
    private var isGated = false

    init(context: Result<GitWorktreeContext, GitError>) {
        self.context = context
    }

    func script(add: Result<GitWorktree, GitError>?) {
        addResult = add
    }

    func script(check: Result<GitWorktreeRemovalCheck, GitError>?, removeError: GitError? = nil) {
        self.check = check
        self.removeError = removeError
    }

    func script(base: Result<GitWorktreeBase?, GitError>) {
        self.base = base
    }

    func script(context: Result<GitWorktreeContext, GitError>) {
        self.context = context
    }

    /// The next add waits until `openGate()`.
    func holdAdds() {
        isGated = true
    }

    func openGate() {
        isGated = false
        gate?.resume()
        gate = nil
    }

    func context(for _: URL) async throws(GitError) -> GitWorktreeContext {
        try context.get()
    }

    nonisolated func branchNameIssues(_ name: String, in context: GitWorktreeContext) -> [GitBranchNameIssue] {
        GitBranchNameRules.issues(
            for: name, existingBranches: context.existingBranches, existingFolderNames: context.existingFolderNames
        )
    }

    func addWorktree(branch: String, in repository: URL) async throws(GitError) -> GitWorktree {
        adds.append((branch, repository))
        if isGated {
            await withCheckedContinuation { gate = $0 }
        }
        guard let addResult else {
            throw .worktreeAddFailed(output: "")
        }
        return try addResult.get()
    }

    func baseBranch(of _: URL) async throws(GitError) -> String? {
        nil
    }

    func baseTree(of _: URL) async throws(GitError) -> GitWorktreeBase? {
        baseReads += 1
        return try base.get()
    }

    func removalCheck(of _: URL) async throws(GitError) -> GitWorktreeRemovalCheck {
        guard let check else {
            throw .worktreeNotFound
        }
        return try check.get()
    }

    func removeWorktree(at worktree: URL, consent: GitWorktreeRemovalConsent) async throws(GitError) {
        removals.append((worktree, consent))
        if let removeError {
            throw removeError
        }
    }
}
