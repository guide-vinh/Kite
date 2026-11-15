import CoreKit
import Foundation
import os
@testable import ProcessKit
import Testing

/// UX1-10: the login-shell probe runs once per tool and environment (it may take seconds); `PATH` is still looked at
/// every time; an undetermined answer is asked again; two triggers during one probe share it.
struct LoginShellAIToolLocatorCacheTests {
    private static let toolName = "kite-tool"
    private static let shell = URL(fileURLWithPath: "/kite-test/bin/zsh")

    private let logger = LoggerFactory(subsystem: "ProcessKitTests").logger(for: .processKit)

    private static func environment(path: String = "/kite-test/bin") -> ShellEnvironment {
        ShellEnvironment(shell: shell, variables: ["PATH": path], source: .loginShell)
    }

    private static func exited(_ code: Int32) -> Result<ProcessResult, ProcessError> {
        .success(ProcessResult(status: .exited(code), standardOutput: Data(), standardError: Data()))
    }

    private func locator(runner: FakeProcessRunner) -> LoginShellAIToolLocator {
        LoginShellAIToolLocator(
            executableLocator: StubExecutableLocator(result: nil), runner: runner, logger: logger,
            timeout: .milliseconds(50)
        )
    }

    @Test(arguments: [Int32(0), 1])
    func aDefiniteAnswerIsProbedOnce(code: Int32) async {
        let runner = FakeProcessRunner(outcome: Self.exited(code))
        let locator = locator(runner: runner)
        let first = await locator.availability(of: Self.toolName, in: Self.environment())
        let second = await locator.availability(of: Self.toolName, in: Self.environment())
        #expect(first == second)
        #expect(first == (code == 0 ? .found : .notFound))
        #expect(await runner.calls.count == 1)
    }

    @Test func anotherEnvironmentOrToolIsProbedAgain() async {
        let runner = FakeProcessRunner(outcome: Self.exited(1))
        let locator = locator(runner: runner)
        _ = await locator.availability(of: Self.toolName, in: Self.environment())
        _ = await locator.availability(of: Self.toolName, in: Self.environment(path: "/kite-test/other"))
        _ = await locator.availability(of: "other-tool", in: Self.environment())
        #expect(await runner.calls.count == 3)
    }

    @Test func anUndeterminedAnswerIsAskedAgain() async {
        let runner = FakeProcessRunner(outcome: .failure(.timedOut(executable: Self.shell, timeout: .milliseconds(50))))
        let locator = locator(runner: runner)
        #expect(await locator.availability(of: Self.toolName, in: Self.environment()) == .undetermined)
        #expect(await locator.availability(of: Self.toolName, in: Self.environment()) == .undetermined)
        #expect(await runner.calls.count == 2)
    }

    /// A probe still running is shared: the second caller waits for it instead of starting a second login shell.
    @Test func aRunningProbeIsShared() async {
        let cache = AIToolProbeCache()
        let gate = ProbeGate()
        let environment = Self.environment()
        let first = Task { await cache.availability(of: Self.toolName, in: environment) { await gate.answer() } }
        #expect(await gate.waitForCalls(1))
        let second = Task { await cache.availability(of: Self.toolName, in: environment) { await gate.answer() } }
        for _ in 0 ..< 10 {
            await Task.yield()
        }
        await gate.open()
        #expect(await first.value == .notFound)
        #expect(await second.value == .notFound)
        #expect(await gate.callCount == 1)
    }
}

/// A probe that answers `.notFound` once `open()` is called.
private actor ProbeGate {
    private(set) var callCount = 0
    private var waiting: [CheckedContinuation<Void, Never>] = []
    private var isOpen = false

    func answer() async -> AIToolAvailability {
        callCount += 1
        if !isOpen {
            await withCheckedContinuation { waiting.append($0) }
        }
        return .notFound
    }

    func open() {
        isOpen = true
        waiting.forEach { $0.resume() }
        waiting = []
    }

    /// Polls until `count` probes started (bounded).
    func waitForCalls(_ count: Int) async -> Bool {
        for _ in 0 ..< 1000 where callCount < count {
            await Task.yield()
        }
        return callCount >= count
    }
}
