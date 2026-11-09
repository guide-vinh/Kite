import CoreKit
import Foundation
import os
@testable import ProcessKit
import Testing

/// The probe against real zsh and bash from the system, with a temp `HOME`/`ZDOTDIR`, so no developer shell file is
/// read and the only alias and function are the test's own.
struct LoginShellAIToolLocatorRealShellTests {
    private static let aliasName = "kite-alias-tool"
    private static let functionName = "kite-function-tool"
    private static let missingName = "kite-no-such-tool-zz"
    private static let startupFiles = ["zsh": ".zshrc", "bash": ".bash_profile"]

    private let logger = LoggerFactory(subsystem: "ProcessKitTests").logger(for: .processKit)

    private func environment(shellName: String, home: TemporaryDirectory) throws -> ShellEnvironment {
        let systemPath = try #require(SystemConfigurationString.value(for: _CS_PATH))
        let searchEnvironment = ShellEnvironment(shell: nil, variables: ["PATH": systemPath], source: .loginShell)
        let shell = try #require(PathExecutableLocator().locate(shellName, in: searchEnvironment))
        let startupFile = try #require(Self.startupFiles[shellName])
        let script = "alias \(Self.aliasName)=true\n\(Self.functionName)() { true; }\n"
        try Data(script.utf8).write(to: home.url.appendingPathComponent(startupFile))
        let homePath = home.url.path
        return ShellEnvironment(
            shell: shell,
            variables: ["PATH": systemPath, "HOME": homePath, "ZDOTDIR": homePath],
            source: .loginShell
        )
    }

    private func answer(for name: String, shellName: String) async throws -> AIToolAvailability {
        let home = try TemporaryDirectory()
        defer { home.remove() }
        let resolved = try environment(shellName: shellName, home: home)
        let locator = LoginShellAIToolLocator(
            executableLocator: PathExecutableLocator(),
            runner: FoundationProcessRunner(logger: logger),
            logger: logger
        )
        return await locator.availability(of: name, in: resolved)
    }

    @Test(arguments: ["zsh", "bash"])
    func anAliasIsFound(shellName: String) async throws {
        #expect(try await answer(for: Self.aliasName, shellName: shellName) == .found)
    }

    @Test(arguments: ["zsh", "bash"])
    func aFunctionIsFound(shellName: String) async throws {
        #expect(try await answer(for: Self.functionName, shellName: shellName) == .found)
    }

    @Test(arguments: ["zsh", "bash"])
    func aMissingToolIsNotFound(shellName: String) async throws {
        #expect(try await answer(for: Self.missingName, shellName: shellName) == .notFound)
    }

    @Test(arguments: ["zsh", "bash"])
    func aNameThatLooksLikeCodeIsOnlyEverAName(shellName: String) async throws {
        #expect(try await answer(for: "kite; echo no-such-tool", shellName: shellName) == .notFound)
    }
}
