import CoreKit
import Foundation

/// `ShellEnvironmentProvider` returning a preset environment. Counts calls; `hold()` makes calls wait.
actor FakeShellEnvironmentProvider: ShellEnvironmentProvider {
    private(set) var callCount = 0
    private let environment: ShellEnvironment
    private var isHolding = false
    private var held: [CheckedContinuation<Void, Never>] = []

    init(environment: ShellEnvironment = FakeShellEnvironmentProvider.sample) {
        self.environment = environment
    }

    static let sample = ShellEnvironment(
        shell: URL(filePath: "/fake/shell"),
        variables: ["PATH": "/fake/bin"],
        source: .loginShell
    )

    func hold() {
        isHolding = true
    }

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
