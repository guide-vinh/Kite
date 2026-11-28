import CoreKit
import Foundation
import os
@testable import ProcessKit
import Testing

/// The real zsh and bash from the system, with a temp `HOME` so no developer shell file is read: the inherited
/// `SSH_AUTH_SOCK` reaches the capture, and a startup file that sets its own agent socket wins.
/// Only test paths are used as values; nothing is printed.
struct LoginShellSessionVariableRealShellTests {
    private static let socketKey = "SSH_AUTH_SOCK"
    private static let startupFiles = ["zsh": ".zshrc", "bash": ".bash_profile"]
    private static let launchdSocket = FileManager.default.temporaryDirectory
        .appendingPathComponent("kite-launchd-agent.sock").path
    private static let userSocket = FileManager.default.temporaryDirectory
        .appendingPathComponent("kite-user-agent.sock").path

    private let logger = LoggerFactory(subsystem: "ProcessKitTests").logger(for: .processKit)

    private func capture(shellName: String, startupScript: String?) async throws -> ShellEnvironment {
        let home = try TemporaryDirectory()
        defer { home.remove() }
        let systemPath = try #require(SystemConfigurationString.value(for: _CS_PATH))
        let searchEnvironment = ShellEnvironment(shell: nil, variables: ["PATH": systemPath], source: .loginShell)
        let shellPath = try #require(PathExecutableLocator().locate(shellName, in: searchEnvironment)).path
        if let startupScript {
            let startupFile = try #require(Self.startupFiles[shellName])
            try Data(startupScript.utf8).write(to: home.url.appendingPathComponent(startupFile))
        }
        let provider = LoginShellEnvironmentProvider(
            runner: FoundationProcessRunner(logger: logger),
            shellResolver: LoginShellResolver(environment: [:]) { shellPath },
            inheritedEnvironment: [Self.socketKey: Self.launchdSocket],
            systemValues: FakeLoginShellSystemValues.make(home: home.url.path, searchPath: systemPath),
            logger: logger
        )
        return await provider.resolve()
    }

    @Test(arguments: ["zsh", "bash"])
    func inheritedSocketReachesTheShell(shellName: String) async throws {
        let environment = try await capture(shellName: shellName, startupScript: nil)
        #expect(environment.source == .loginShell)
        #expect(environment.variables[Self.socketKey] == Self.launchdSocket)
    }

    @Test(arguments: ["zsh", "bash"])
    func startupFileSocketWins(shellName: String) async throws {
        let script = "export \(Self.socketKey)='\(Self.userSocket)'\n"
        let environment = try await capture(shellName: shellName, startupScript: script)
        #expect(environment.source == .loginShell)
        #expect(environment.variables[Self.socketKey] == Self.userSocket)
    }
}
