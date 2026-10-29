import CoreKit
import Foundation

/// `IgnoreChecking` that reports a preset set of URLs as ignored and records every call.
actor FakeIgnoreChecker: IgnoreChecking {
    private(set) var calls: [[URL]] = []
    private var ignored: Set<URL>

    init(ignored: Set<URL> = []) {
        self.ignored = ignored
    }

    var callCount: Int {
        calls.count
    }

    func ignoredPaths(_ paths: [URL], repositoryRoot _: URL) async throws(GitError) -> Set<URL> {
        calls.append(paths)
        return ignored.intersection(paths)
    }
}
