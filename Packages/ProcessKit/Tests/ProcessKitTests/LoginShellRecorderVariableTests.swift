import CoreKit
import Foundation
import os
@testable import ProcessKit
import Testing

/// The terminal recorder's folder variable (brief T16, Fix round 1 F1) set in Kite's own process environment never
/// reaches the login shell, so it cannot come back in the captured environment, on success or on fallback.
struct LoginShellRecorderVariableTests {
    private static let recorderVariable = "KITE_TERMREC_DIR"
    private static let recorderFolder = "/Users/jane/recordings"
    private static let timeout: Duration = .seconds(1)
    private let logger = LoggerFactory(subsystem: "ProcessKitTests").logger(for: .processKit)

    private func makeProvider(runner: any ProcessRunner, shell: URL) -> LoginShellEnvironmentProvider {
        let shellPath = shell.path
        return LoginShellEnvironmentProvider(
            runner: runner,
            shellResolver: LoginShellResolver(environment: [:]) { shellPath },
            inheritedEnvironment: [
                Self.recorderVariable: Self.recorderFolder,
                "__CF_USER_TEXT_ENCODING": FakeLoginShellSystemValues.textEncoding,
            ],
            systemValues: FakeLoginShellSystemValues.make(),
            logger: logger,
            timeout: Self.timeout
        )
    }

    @Test func capturedEnvironmentHasNoRecorderVariable() async throws {
        let directory = try TemporaryDirectory()
        defer { directory.remove() }
        let shell = try directory.makeFile("fake-shell", executable: true)
        let runner = EchoEnvironmentProcessRunner()
        let environment = await makeProvider(runner: runner, shell: shell).resolve()
        #expect(environment.source == .loginShell)
        let received = try #require(await runner.receivedEnvironments.first)
        #expect(received[Self.recorderVariable] == nil)
        #expect(environment.variables[Self.recorderVariable] == nil)
        #expect(environment.variables["HOME"] == FakeLoginShellSystemValues.home)
    }

    @Test func fallbackEnvironmentHasNoRecorderVariable() async throws {
        let directory = try TemporaryDirectory()
        defer { directory.remove() }
        let shell = try directory.makeFile("fake-shell", executable: true)
        let error = ProcessError.timedOut(executable: shell, timeout: Self.timeout)
        let environment = await makeProvider(runner: FakeProcessRunner(outcome: .failure(error)), shell: shell)
            .resolve()
        #expect(environment.source == .fallback(.processFailed(error)))
        #expect(environment.variables[Self.recorderVariable] == nil)
        #expect(environment.variables["HOME"] == FakeLoginShellSystemValues.home)
    }
}
