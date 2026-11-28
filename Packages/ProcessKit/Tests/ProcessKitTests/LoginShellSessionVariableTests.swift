import CoreKit
import Foundation
import os
@testable import ProcessKit
import Testing

/// launchd's per-session `SSH_AUTH_SOCK` must reach the login shell (and so every terminal and git call), while the
/// user's own startup files keep the last word. Only a path string is passed; no socket or key file is touched.
struct LoginShellSessionVariableTests {
    private typealias Fake = FakeLoginShellSystemValues
    private static let socketKey = "SSH_AUTH_SOCK"
    private static let launchdSocket = FileManager.default.temporaryDirectory
        .appendingPathComponent("launchd-session").appendingPathComponent("Listeners").path
    private static let userSocket = FileManager.default.temporaryDirectory
        .appendingPathComponent("user-agent.sock").path
    private static let inherited = [socketKey: launchdSocket, "FOO": "bar"]
    private let logger = LoggerFactory(subsystem: "ProcessKitTests").logger(for: .processKit)

    private func makeProvider(runner: any ProcessRunner, shell: URL?) -> LoginShellEnvironmentProvider {
        let shellPath = shell?.path
        return LoginShellEnvironmentProvider(
            runner: runner,
            shellResolver: LoginShellResolver(environment: [:]) { shellPath },
            inheritedEnvironment: Self.inherited,
            systemValues: Fake.make(),
            logger: logger
        )
    }

    private static func capture(_ entries: String) -> ProcessResult {
        let output = LoginShellEnvironmentProvider.environmentMarker + entries
        return ProcessResult(status: .exited(0), standardOutput: Data(output.utf8), standardError: Data())
    }

    @Test func baseCarriesTheInheritedAgentSocket() {
        let base = LoginShellBaseEnvironment.make(inherited: Self.inherited, shell: nil, values: Fake.make())
        #expect(base[Self.socketKey] == Self.launchdSocket)
        #expect(base["FOO"] == nil)
    }

    @Test(arguments: [[:], [socketKey: ""]])
    func noOrEmptyInheritedSocketIsOmitted(inherited: [String: String]) {
        let base = LoginShellBaseEnvironment.make(inherited: inherited, shell: nil, values: Fake.make())
        #expect(base[Self.socketKey] == nil)
    }

    @Test func shellWhoseStartupFilesAddNothingKeepsTheLaunchdSocket() async throws {
        let directory = try TemporaryDirectory()
        defer { directory.remove() }
        let shell = try directory.makeFile("fake-shell", executable: true)
        let runner = EchoEnvironmentProcessRunner()
        let environment = await makeProvider(runner: runner, shell: shell).resolve()
        #expect(environment.source == .loginShell)
        #expect(environment.variables[Self.socketKey] == Self.launchdSocket)
        #expect(await runner.receivedEnvironments.first?[Self.socketKey] == Self.launchdSocket)
    }

    @Test func socketSetByTheUsersStartupFilesWins() async throws {
        let directory = try TemporaryDirectory()
        defer { directory.remove() }
        let shell = try directory.makeFile("fake-shell", executable: true)
        let runner = FakeProcessRunner(outcome: .success(Self.capture("\(Self.socketKey)=\(Self.userSocket)\0A=1\0")))
        let environment = await makeProvider(runner: runner, shell: shell).resolve()
        #expect(environment.variables[Self.socketKey] == Self.userSocket)
        let call = try #require(await runner.calls.first)
        #expect(call.environment[Self.socketKey] == Self.launchdSocket)
    }

    @Test func socketUnsetByTheUsersStartupFilesStaysUnset() async throws {
        let directory = try TemporaryDirectory()
        defer { directory.remove() }
        let shell = try directory.makeFile("fake-shell", executable: true)
        let runner = FakeProcessRunner(outcome: .success(Self.capture("A=1\0")))
        let environment = await makeProvider(runner: runner, shell: shell).resolve()
        #expect(environment.variables[Self.socketKey] == nil)
    }

    @Test func fallbackCarriesTheLaunchdSocket() async {
        let runner = FakeProcessRunner(outcome: .success(Self.capture("")))
        let environment = await makeProvider(runner: runner, shell: nil).resolve()
        #expect(environment.source == .fallback(.noUsableShell))
        #expect(environment.variables[Self.socketKey] == Self.launchdSocket)
    }
}
