import CoreKit
import Foundation
import os

/// A `GitBranchManaging` that records its calls, in order, and answers from what a test set. With `holdsCommands` a
/// switch, stash or create waits until `release()` or its task is cancelled, as a slow git does.
final class FakeBranchService: GitBranchManaging {
    /// The same fake: its tests do not tell hooks apart.
    func withoutRepositoryHooks() -> any GitBranchManaging {
        self
    }

    enum Call: Sendable, Equatable {
        case branches
        case switchBranch(String)
        case stashAndSwitch(String)
        case createBranch(String)
    }

    private struct State {
        var calls: [Call] = []
        var branches: Result<[GitBranch], GitError> = .success([])
        var switchResult: Result<Void, GitError> = .success(())
        var stashResult: Result<GitStashSwitchOutcome, GitError> = .success(GitStashSwitchOutcome(didStash: true))
        var holdsBranches = false
        var holdsCommands = false
        var wasCancelled = false
    }

    private let state = OSAllocatedUnfairLock(initialState: State())
    /// How often a held call looks at the gate.
    private static let pollInterval: Duration = .milliseconds(2)

    init(branches: [GitBranch] = []) {
        state.withLock { $0.branches = .success(branches) }
    }

    var calls: [Call] {
        state.withLock(\.calls)
    }

    /// A held command saw its task cancelled.
    var wasCancelled: Bool {
        state.withLock(\.wasCancelled)
    }

    func setBranches(_ result: Result<[GitBranch], GitError>) {
        state.withLock { $0.branches = result }
    }

    func setSwitchFailure(_ error: GitError?) {
        state.withLock { $0.switchResult = error.map { .failure($0) } ?? .success(()) }
    }

    func setStashFailure(_ error: GitError) {
        state.withLock { $0.stashResult = .failure(error) }
    }

    func hold(branches: Bool = false, commands: Bool = false) {
        state.withLock {
            $0.holdsBranches = branches
            $0.holdsCommands = commands
        }
    }

    func release() {
        hold()
    }

    func branches(in _: URL) async throws(GitError) -> [GitBranch] {
        record(.branches)
        await wait(while: \.holdsBranches)
        return try state.withLock(\.branches).get()
    }

    func switchBranch(to name: String, in _: URL) async throws(GitError) {
        record(.switchBranch(name))
        await wait(while: \.holdsCommands)
        try state.withLock(\.switchResult).get()
    }

    func stashAndSwitch(to name: String, in _: URL) async throws(GitError) -> GitStashSwitchOutcome {
        record(.stashAndSwitch(name))
        await wait(while: \.holdsCommands)
        return try state.withLock(\.stashResult).get()
    }

    func createBranch(named name: String, switchToIt _: Bool, in _: URL) async throws(GitError) {
        record(.createBranch(name))
        await wait(while: \.holdsCommands)
        try state.withLock(\.switchResult).get()
    }

    private func record(_ call: Call) {
        state.withLock { $0.calls.append(call) }
    }

    private func wait(while isHeld: KeyPath<State, Bool> & Sendable) async {
        while state.withLock({ $0[keyPath: isHeld] }) {
            if Task.isCancelled {
                state.withLock { $0.wasCancelled = true }
                return
            }
            do {
                try await Task.sleep(for: Self.pollInterval)
            } catch {
                state.withLock { $0.wasCancelled = true }
                return
            }
        }
    }
}
