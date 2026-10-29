import CoreKit
import Foundation

/// `ShellEnvironmentProvider` returning a preset environment. Counts calls; `hold()` (or
/// `suspendsUntilReleased: true`) makes calls wait until `release()`.
actor FakeShellEnvironmentProvider: ShellEnvironmentProvider {
    private(set) var callCount = 0
    private let environment: ShellEnvironment
    private var isHolding: Bool
    private var held: [CheckedContinuation<Void, Never>] = []

    init(environment: ShellEnvironment = FakeShellEnvironmentProvider.sample, suspendsUntilReleased: Bool = false) {
        self.environment = environment
        isHolding = suspendsUntilReleased
    }

    static let sample = ShellEnvironment(
        shell: URL(filePath: "/fake/shell"),
        variables: ["PATH": "/fake/bin"],
        source: .loginShell
    )

    func hold() {
        isHolding = true
    }

    /// Lets every pending and future `resolve()` return.
    func release() {
        isHolding = false
        let waiting = held
        held = []
        for continuation in waiting {
            continuation.resume()
        }
    }

    func resolve() async -> ShellEnvironment {
        callCount += 1
        if isHolding {
            await withCheckedContinuation { held.append($0) }
        }
        return environment
    }
}
