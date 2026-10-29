import CoreKit
import Foundation
import os
@testable import ProcessKit
import Testing

/// Runs the real login shell: inherited pollution must not reach the captured environment.
/// Never prints environment values.
struct LoginShellEnvironmentRealShellTests {
    private let logger = LoggerFactory(subsystem: "ProcessKitTests").logger(for: .processKit)

    @Test func realLoginShellDoesNotInheritAppEnvironment() async {
        let leakKey = "KITE_LEAK_" + UUID().uuidString.replacingOccurrences(of: "-", with: "_")
        var inherited = ProcessInfo.processInfo.environment
        inherited["CLAUDE_CODE_CHILD_SESSION"] = "1"
        inherited[leakKey] = "leak"
        let resolver = LoginShellResolver(environment: inherited, accountShellPath: LoginShellResolver.accountShellPath)
        // The only machine-dependent skip: without a usable `$SHELL` or account shell there is nothing to run.
        guard resolver.resolve() != nil else { return }
        let provider = LoginShellEnvironmentProvider(
            runner: FoundationProcessRunner(logger: logger),
            shellResolver: resolver,
            inheritedEnvironment: inherited,
            systemValues: .live(),
            logger: logger
        )
        let environment = await provider.resolve()
        #expect(environment.source == .loginShell)
        #expect(environment.variables["CLAUDE_CODE_CHILD_SESSION"] == nil)
        #expect(environment.variables[leakKey] == nil)
        #expect(environment.variables["HOME"]?.isEmpty == false)
        #expect(environment.variables["PATH"]?.isEmpty == false)
    }
}
