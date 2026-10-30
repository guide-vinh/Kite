import CoreKit
import Foundation

/// `IgnoreChecking` that reports a preset set of URLs as ignored and records every call. `hold()` makes calls
/// (already recorded) wait until `release()`, so a test can act while an ignore check is in flight.
actor FakeIgnoreChecker: IgnoreChecking {
    private(set) var calls: [[URL]] = []
    private var ignored: Set<URL>
    private var isHolding = false
    private var held: [CheckedContinuation<Void, Never>] = []

    init(ignored: Set<URL> = []) {
        self.ignored = ignored
    }

    var callCount: Int {
        calls.count
    }

    /// Number of calls waiting for `release()`.
    var heldCount: Int {
        held.count
    }

    func setIgnored(_ ignored: Set<URL>) {
        self.ignored = ignored
    }

    /// Calls from now on wait (after being recorded) until `release()`.
    func hold() {
        isHolding = true
    }

    /// Lets every waiting call finish; later calls no longer wait.
    func release() {
        isHolding = false
        let waiting = held
        held = []
        for continuation in waiting {
            continuation.resume()
        }
    }

    func ignoredPaths(_ paths: [URL], repositoryRoot _: URL) async throws(GitError) -> Set<URL> {
        calls.append(paths)
        if isHolding {
            await withCheckedContinuation { held.append($0) }
        }
        return ignored.intersection(paths)
    }
}
