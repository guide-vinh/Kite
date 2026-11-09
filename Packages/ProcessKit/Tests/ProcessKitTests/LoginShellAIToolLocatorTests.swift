import CoreKit
import Foundation
import os
@testable import ProcessKit
import Testing

struct LoginShellAIToolLocatorTests {
    private static let toolName = "kite-tool"
    private static let shell = URL(fileURLWithPath: "/kite-test/bin/zsh")
    private static let found = URL(fileURLWithPath: "/kite-test/bin/kite-tool")
    private static let probeTimeout: Duration = .milliseconds(50)

    private let logger = LoggerFactory(subsystem: "ProcessKitTests").logger(for: .processKit)
    private let environment = ShellEnvironment(
        shell: shell, variables: ["PATH": "/kite-test/bin", "HOME": "/kite-test/home"], source: .loginShell
    )

    private func locator(
        pathResult: URL? = nil,
        runner: FakeProcessRunner
    ) -> LoginShellAIToolLocator {
        LoginShellAIToolLocator(
            executableLocator: StubExecutableLocator(result: pathResult),
            runner: runner,
            logger: logger,
            timeout: Self.probeTimeout
        )
    }

    private static func exited(_ code: Int32) -> Result<ProcessResult, ProcessError> {
        .success(ProcessResult(status: .exited(code), standardOutput: Data(), standardError: Data()))
    }

    @Test func foundOnPathDoesNotProbe() async {
        let runner = FakeProcessRunner(outcome: Self.exited(1))
        let answer = await locator(pathResult: Self.found, runner: runner)
            .availability(of: Self.toolName, in: environment)
        #expect(answer == .found)
        #expect(await runner.calls.isEmpty)
    }

    @Test func probeExitZeroIsFound() async {
        let runner = FakeProcessRunner(outcome: Self.exited(0))
        let answer = await locator(runner: runner).availability(of: Self.toolName, in: environment)
        #expect(answer == .found)
    }

    @Test(arguments: [Int32(1), 127])
    func probeNotFoundCodes(code: Int32) async {
        let runner = FakeProcessRunner(outcome: Self.exited(code))
        let answer = await locator(runner: runner).availability(of: Self.toolName, in: environment)
        #expect(answer == .notFound)
    }

    @Test func probeTimeoutIsUndetermined() async {
        let runner = FakeProcessRunner(outcome: .failure(.timedOut(executable: Self.shell, timeout: Self.probeTimeout)))
        let answer = await locator(runner: runner).availability(of: Self.toolName, in: environment)
        #expect(answer == .undetermined)
    }

    @Test func probeLaunchFailureIsUndetermined() async {
        let runner = FakeProcessRunner(outcome: .failure(.launchFailed(executable: Self.shell, reason: "reason")))
        let answer = await locator(runner: runner).availability(of: Self.toolName, in: environment)
        #expect(answer == .undetermined)
    }

    @Test func anotherExitCodeOrASignalIsUndetermined() async {
        let codeTwo = FakeProcessRunner(outcome: Self.exited(2))
        #expect(await locator(runner: codeTwo).availability(of: Self.toolName, in: environment) == .undetermined)
        let signaled = FakeProcessRunner(outcome: .success(ProcessResult(
            status: .signaled(9), standardOutput: Data(), standardError: Data()
        )))
        #expect(await locator(runner: signaled).availability(of: Self.toolName, in: environment) == .undetermined)
    }

    @Test func noShellIsUndeterminedWithoutProbing() async {
        let runner = FakeProcessRunner(outcome: Self.exited(0))
        let noShell = ShellEnvironment(shell: nil, variables: [:], source: .loginShell)
        #expect(await locator(runner: runner).availability(of: Self.toolName, in: noShell) == .undetermined)
        #expect(await runner.calls.isEmpty)
    }

    @Test func aShellWithoutPosixCommandDashVIsUndeterminedWithoutProbing() async {
        let runner = FakeProcessRunner(outcome: Self.exited(1))
        let tcsh = ShellEnvironment(
            shell: URL(fileURLWithPath: "/kite-test/bin/tcsh"), variables: [:], source: .loginShell
        )
        #expect(await locator(runner: runner).availability(of: Self.toolName, in: tcsh) == .undetermined)
        #expect(await runner.calls.isEmpty)
    }

    @Test func theNameReachesTheProbeOnlyThroughTheEnvironment() async throws {
        let name = "kite tool; touch injected $(id) \"quoted\""
        let runner = FakeProcessRunner(outcome: Self.exited(0))
        _ = await locator(runner: runner).availability(of: name, in: environment)
        let call = try #require(await runner.calls.first)
        #expect(call.executable == Self.shell)
        #expect(call.arguments == ["-l", "-i", "-c", "command -v -- \"$KITE_AI_TOOL_PROBE_NAME\""])
        #expect(!call.arguments.joined().contains("kite tool"))
        #expect(call.environment["KITE_AI_TOOL_PROBE_NAME"] == name)
        #expect(call.environment["PATH"] == environment.variables["PATH"])
        #expect(call.timeout == Self.probeTimeout)
    }

    @Test func anAbsolutePathIsAFileCheck() async throws {
        let directory = try TemporaryDirectory()
        defer { directory.remove() }
        let runner = FakeProcessRunner(outcome: Self.exited(0))
        let tool = try directory.makeFile(Self.toolName, executable: true)
        let plain = try directory.makeFile("plain", executable: false)
        let sut = locator(runner: runner)
        #expect(await sut.availability(of: tool.path, in: environment) == .found)
        #expect(await sut.availability(of: plain.path, in: environment) == .notFound)
        let missing = directory.url.appendingPathComponent("no").path
        #expect(await sut.availability(of: missing, in: environment) == .notFound)
        #expect(await runner.calls.isEmpty)
    }

    @Test(arguments: ["./kite-tool", "bin/kite-tool"])
    func aRelativePathIsUndeterminedBecauseItDependsOnTheFolder(path: String) async {
        let runner = FakeProcessRunner(outcome: Self.exited(0))
        #expect(await locator(runner: runner).availability(of: path, in: environment) == .undetermined)
        #expect(await runner.calls.isEmpty)
    }
}
