import CoreKit
import Foundation
import os
@testable import ProcessKit
import Testing

struct LoginShellEnvironmentProviderTests {
    private static let baseEnvironment = ["PATH": "base-path", "BASE_ONLY": "1"]
    private static let timeout: Duration = .milliseconds(1234)
    private let logger = LoggerFactory(subsystem: "ProcessKitTests").logger(for: .processKit)

    private func makeProvider(
        runner: FakeProcessRunner,
        shell: URL?
    ) -> LoginShellEnvironmentProvider {
        let shellPath = shell?.path
        return LoginShellEnvironmentProvider(
            runner: runner,
            shellResolver: LoginShellResolver(environment: [:]) { shellPath },
            baseEnvironment: Self.baseEnvironment,
            logger: logger,
            timeout: Self.timeout
        )
    }

    private static func result(status: ProcessExitStatus = .exited(0), stdout: String) -> ProcessResult {
        ProcessResult(status: status, standardOutput: Data(stdout.utf8), standardError: Data("rc error".utf8))
    }

    @Test func successReturnsParsedLoginEnvironment() async throws {
        let directory = try TemporaryDirectory()
        defer { directory.remove() }
        let shell = try directory.makeFile("fake-shell", executable: true)
        let marker = LoginShellEnvironmentProvider.environmentMarker
        let runner = FakeProcessRunner(outcome: .success(Self.result(stdout: "motd\n\(marker)PATH=login-path\0X=y\0")))
        let environment = await makeProvider(runner: runner, shell: shell).resolve()
        #expect(environment == ShellEnvironment(
            shell: shell, variables: ["PATH": "login-path", "X": "y"], source: .loginShell
        ))
        let call = try #require(await runner.calls.first)
        #expect(await runner.calls.count == 1)
        #expect(call.executable == shell)
        #expect(Array(call.arguments.prefix(3)) == ["-l", "-i", "-c"])
        #expect(call.arguments.count == 4)
        let command = try #require(call.arguments.last)
        #expect(command.contains(marker))
        #expect(command.contains("env -0"))
        #expect(call.environment == Self.baseEnvironment)
        #expect(call.timeout == Self.timeout)
        #expect(call.currentDirectory == nil)
    }

    @Test func timeoutFallsBack() async throws {
        let directory = try TemporaryDirectory()
        defer { directory.remove() }
        let shell = try directory.makeFile("fake-shell", executable: true)
        let error = ProcessError.timedOut(executable: shell, timeout: Self.timeout)
        let environment = await makeProvider(runner: FakeProcessRunner(outcome: .failure(error)), shell: shell)
            .resolve()
        #expect(environment == ShellEnvironment(
            shell: shell, variables: Self.baseEnvironment, source: .fallback(.processFailed(error))
        ))
    }

    @Test(arguments: [ProcessExitStatus.exited(1), .signaled(9)])
    func unsuccessfulExitFallsBack(status: ProcessExitStatus) async throws {
        let directory = try TemporaryDirectory()
        defer { directory.remove() }
        let shell = try directory.makeFile("fake-shell", executable: true)
        let marker = LoginShellEnvironmentProvider.environmentMarker
        let runner = FakeProcessRunner(outcome: .success(Self.result(status: status, stdout: "\(marker)A=1\0")))
        let environment = await makeProvider(runner: runner, shell: shell).resolve()
        #expect(environment == ShellEnvironment(
            shell: shell, variables: Self.baseEnvironment, source: .fallback(.unsuccessfulExit(status))
        ))
    }

    @Test func missingMarkerFallsBack() async throws {
        let directory = try TemporaryDirectory()
        defer { directory.remove() }
        let shell = try directory.makeFile("fake-shell", executable: true)
        let runner = FakeProcessRunner(outcome: .success(Self.result(stdout: "A=1\0")))
        let environment = await makeProvider(runner: runner, shell: shell).resolve()
        #expect(environment == ShellEnvironment(
            shell: shell, variables: Self.baseEnvironment, source: .fallback(.markerMissing)
        ))
    }

    @Test func markerWithoutEntriesFallsBackAsUnparsable() async throws {
        let directory = try TemporaryDirectory()
        defer { directory.remove() }
        let shell = try directory.makeFile("fake-shell", executable: true)
        let marker = LoginShellEnvironmentProvider.environmentMarker
        let runner = FakeProcessRunner(outcome: .success(Self.result(stdout: "\(marker)garbage")))
        let environment = await makeProvider(runner: runner, shell: shell).resolve()
        #expect(environment.source == .fallback(.unparsableOutput))
        #expect(environment.variables == Self.baseEnvironment)
    }

    @Test func noUsableShellFallsBackWithoutRunning() async {
        let runner = FakeProcessRunner(outcome: .success(Self.result(stdout: "")))
        let environment = await makeProvider(runner: runner, shell: nil).resolve()
        #expect(environment == ShellEnvironment(
            shell: nil, variables: Self.baseEnvironment, source: .fallback(.noUsableShell)
        ))
        #expect(await runner.calls.isEmpty)
    }
}
