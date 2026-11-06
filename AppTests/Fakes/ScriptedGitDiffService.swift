import CoreKit
import Foundation

/// `GitDiffProviding` whose calls each take the next scripted result, and wait until released when their number is
/// in `held`, so a test can finish an older load after a newer one.
actor ScriptedGitDiffService: GitDiffProviding {
    private var results: [GitDiffResult]
    private var held: Set<Int>
    private(set) var calls = 0
    private(set) var cancelledCalls = 0
    private static let pollInterval: Duration = .milliseconds(2)

    init(results: [GitDiffResult], held: Set<Int> = []) {
        self.results = results
        self.held = held
    }

    func release(_ call: Int) {
        held.remove(call)
    }

    func diff(_: GitDiffRequest, in _: URL) async throws(GitError) -> GitDiffResult {
        let call = calls
        calls += 1
        let result = results[min(call, results.count - 1)]
        while held.contains(call) {
            do {
                try await Task.sleep(for: Self.pollInterval)
            } catch {
                cancelledCalls += 1
                break
            }
        }
        return result
    }

    func sizes(_: GitDiffRequest, in _: URL) async throws(GitError) -> GitDiffSizes {
        GitDiffSizes(old: 1, new: 1)
    }
}
