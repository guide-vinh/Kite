import CoreKit
import Foundation
import os
@testable import ProcessKit
import Testing

struct LoginShellEnvironmentProviderTests {
    private typealias Fake = FakeLoginShellSystemValues
    /// Variables from the app's own environment that must never reach the shell or the fallback.
    private static let pollutingKeys = ["CLAUDE_CODE_CHILD_SESSION", "FOO", "VIRTUAL_ENV", "TERM_PROGRAM"]
    private static let inheritedEnvironment = [
        "CLAUDE_CODE_CHILD_SESSION": "1",
        "FOO": "bar",
        "VIRTUAL_ENV": FileManager.default.temporaryDirectory.appendingPathComponent("venv").path,
        "TERM_PROGRAM": "x",
        "__CF_USER_TEXT_ENCODING": Fake.textEncoding,
    ]
    private static let timeout: Duration = .milliseconds(1234)
    private let logger = LoggerFactory(subsystem: "ProcessKitTests").logger(for: .processKit)

    private func makeProvider(runner: FakeProcessRunner, shell: URL?) -> LoginShellEnvironmentProvider {
        let shellPath = shell?.path
        return LoginShellEnvironmentProvider(
            runner: runner,
            shellResolver: LoginShellResolver(environment: [:]) { shellPath },
            inheritedEnvironment: Self.inheritedEnvironment,
            systemValues: Fake.make(),
            logger: logger,
            timeout: Self.timeout
        )
    }

    private static func result(status: ProcessExitStatus = .exited(0), stdout: String) -> ProcessResult {
        ProcessResult(status: status, standardOutput: Data(stdout.utf8), standardError: Data("rc error".utf8))
    }

    /// The fallback is exactly the clean base: no inherited pollution.
    private static func expectCleanFallback(_ environment: ShellEnvironment, shell: URL?) {
        #expect(environment.variables == Fake.expectedBase(shell: shell))
        for key in pollutingKeys {
            #expect(environment.variables[key] == nil)
        }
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
        #expect(call.timeout == Self.timeout)
        #expect(call.currentDirectory == nil)
    }

    @Test func captureRunsWithExactlyTheCleanBaseEnvironment() async throws {
        let directory = try TemporaryDirectory()
        defer { directory.remove() }
        let shell = try directory.makeFile("fake-shell", executable: true)
        let marker = LoginShellEnvironmentProvider.environmentMarker
        let runner = FakeProcessRunner(outcome: .success(Self.result(stdout: "\(marker)A=1\0")))
        _ = await makeProvider(runner: runner, shell: shell).resolve()
        let call = try #require(await runner.calls.first)
        #expect(call.environment == [
            "HOME": Fake.home, "USER": Fake.userName, "LOGNAME": Fake.userName, "SHELL": shell.path,
            "TMPDIR": Fake.temporaryDirectory, "LANG": Fake.lang, "PATH": Fake.searchPath,
            "__CF_USER_TEXT_ENCODING": Fake.textEncoding,
        ])
        #expect(Set(call.environment.keys).isSubset(of: LoginShellBaseEnvironmentKey.all))
    }

    /// A locale macOS lacks: the shell starts with `LC_CTYPE`, no `LANG`. The seed goes once the rc files set `LANG`.
    @Test(arguments: [
        ("LC_CTYPE=UTF-8\0LANG=de_DE.UTF-8\0", ["LANG": "de_DE.UTF-8"]),
        ("LC_CTYPE=UTF-8\0A=1\0", ["LC_CTYPE": "UTF-8", "A": "1"]),
    ] as [(String, [String: String])])
    func seededCharacterTypeNeverOverridesTheUsersLang(output: String, expected: [String: String]) async throws {
        let directory = try TemporaryDirectory()
        defer { directory.remove() }
        let shell = try directory.makeFile("fake-shell", executable: true)
        let marker = LoginShellEnvironmentProvider.environmentMarker
        let runner = FakeProcessRunner(outcome: .success(Self.result(stdout: marker + output)))
        let shellPath = shell.path
        let provider = LoginShellEnvironmentProvider(
            runner: runner,
            shellResolver: LoginShellResolver(environment: [:]) { shellPath },
            inheritedEnvironment: [:],
            systemValues: Fake.make(localeIdentifier: "vi_VN", installedLocales: []),
            logger: logger,
            timeout: Self.timeout
        )
        let environment = await provider.resolve()
        #expect(environment.variables == expected)
        let call = try #require(await runner.calls.first)
        #expect(call.environment["LC_CTYPE"] == "UTF-8")
        #expect(call.environment["LANG"] == nil)
    }

    @Test func timeoutFallsBack() async throws {
        let directory = try TemporaryDirectory()
        defer { directory.remove() }
        let shell = try directory.makeFile("fake-shell", executable: true)
        let error = ProcessError.timedOut(executable: shell, timeout: Self.timeout)
        let environment = await makeProvider(runner: FakeProcessRunner(outcome: .failure(error)), shell: shell)
            .resolve()
        #expect(environment.shell == shell)
        #expect(environment.source == .fallback(.processFailed(error)))
        Self.expectCleanFallback(environment, shell: shell)
    }

    @Test(arguments: [ProcessExitStatus.exited(1), .signaled(9)])
    func unsuccessfulExitFallsBack(status: ProcessExitStatus) async throws {
        let directory = try TemporaryDirectory()
        defer { directory.remove() }
        let shell = try directory.makeFile("fake-shell", executable: true)
        let marker = LoginShellEnvironmentProvider.environmentMarker
        let runner = FakeProcessRunner(outcome: .success(Self.result(status: status, stdout: "\(marker)A=1\0")))
        let environment = await makeProvider(runner: runner, shell: shell).resolve()
        #expect(environment.shell == shell)
        #expect(environment.source == .fallback(.unsuccessfulExit(status)))
        Self.expectCleanFallback(environment, shell: shell)
    }

    @Test func missingMarkerFallsBack() async throws {
        let directory = try TemporaryDirectory()
        defer { directory.remove() }
        let shell = try directory.makeFile("fake-shell", executable: true)
        let runner = FakeProcessRunner(outcome: .success(Self.result(stdout: "A=1\0")))
        let environment = await makeProvider(runner: runner, shell: shell).resolve()
        #expect(environment.source == .fallback(.markerMissing))
        Self.expectCleanFallback(environment, shell: shell)
    }

    @Test func markerWithoutEntriesFallsBackAsUnparsable() async throws {
        let directory = try TemporaryDirectory()
        defer { directory.remove() }
        let shell = try directory.makeFile("fake-shell", executable: true)
        let marker = LoginShellEnvironmentProvider.environmentMarker
        let runner = FakeProcessRunner(outcome: .success(Self.result(stdout: "\(marker)garbage")))
        let environment = await makeProvider(runner: runner, shell: shell).resolve()
        #expect(environment.source == .fallback(.unparsableOutput))
        Self.expectCleanFallback(environment, shell: shell)
    }

    @Test func noUsableShellFallsBackWithoutRunning() async {
        let runner = FakeProcessRunner(outcome: .success(Self.result(stdout: "")))
        let environment = await makeProvider(runner: runner, shell: nil).resolve()
        #expect(environment.shell == nil)
        #expect(environment.source == .fallback(.noUsableShell))
        Self.expectCleanFallback(environment, shell: nil)
        #expect(environment.variables["SHELL"] == nil)
        #expect(await runner.calls.isEmpty)
    }

    @Test func legacyInitTreatsBaseEnvironmentAsInherited() async {
        let provider = LoginShellEnvironmentProvider(
            runner: FakeProcessRunner(outcome: .success(Self.result(stdout: ""))),
            shellResolver: LoginShellResolver(environment: [:]) { nil },
            baseEnvironment: Self.inheritedEnvironment,
            logger: logger
        )
        let environment = await provider.resolve()
        #expect(environment.source == .fallback(.noUsableShell))
        #expect(Set(environment.variables.keys).isSubset(of: LoginShellBaseEnvironmentKey.all))
        #expect(environment.variables["__CF_USER_TEXT_ENCODING"] == Fake.textEncoding)
        for key in Self.pollutingKeys {
            #expect(environment.variables[key] == nil)
        }
    }
}
