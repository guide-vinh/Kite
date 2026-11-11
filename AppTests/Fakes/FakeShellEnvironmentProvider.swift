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

    /// The shell is named `zsh` like the fixtures' session titles ("zsh — Kite"), so a tab drops the "zsh — " prefix
    /// as the app does (`TerminalTab.attach(…, shellName:)`; brief 43 Peer 6 item 1: renders showed "zsh — Kite").
    static let sample = ShellEnvironment(
        shell: URL(filePath: "/fake/bin/zsh"),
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
