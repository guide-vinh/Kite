import CoreKit
import Foundation

/// `ShellEnvironmentProvider` that returns a fixed environment, optionally suspending until `release()`.
actor FakeShellEnvironmentProvider: ShellEnvironmentProvider {
    private let environment: ShellEnvironment
    private var isReleased: Bool
    private var waiters: [CheckedContinuation<Void, Never>] = []
    private(set) var resolveCount = 0

    init(environment: ShellEnvironment, suspendsUntilReleased: Bool = false) {
        self.environment = environment
        isReleased = !suspendsUntilReleased
    }

    func resolve() async -> ShellEnvironment {
        resolveCount += 1
        if !isReleased {
            await withCheckedContinuation { waiters.append($0) }
        }
        return environment
    }

    /// Lets every pending and future `resolve()` return.
    func release() {
        isReleased = true
        let pending = waiters
        waiters = []
        for waiter in pending {
            waiter.resume()
        }
    }
}
