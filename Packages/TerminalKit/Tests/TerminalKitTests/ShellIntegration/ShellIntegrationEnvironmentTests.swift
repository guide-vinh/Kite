import CoreKit
import Foundation
@testable import TerminalKit
import Testing

/// The child environment with shell integration (brief 49 Peer 1): zsh is pointed at the wrapper with the user's
/// `ZDOTDIR` and a fresh nonce; other shells and sessions without a setup get none of it.
struct ShellIntegrationEnvironmentTests {
    private static let wrapper = FileManager.default.temporaryDirectory
        .appending(path: "Kite-ShellIntegration-Test/zsh", directoryHint: .isDirectory)
    private static let setup = ShellIntegrationSetup(wrapperFolder: wrapper)
    private static let shellFolder = FileManager.default.temporaryDirectory.appending(path: "bin")

    private static func shell(_ name: String) -> URL {
        shellFolder.appending(path: name, directoryHint: .notDirectory)
    }

    private static func plan(
        _ setup: ShellIntegrationSetup?,
        shell: URL?
    ) -> (ShellIntegrationLaunch?, ShellIntegrationStatus) {
        var generator = SystemRandomNumberGenerator()
        let plan = ShellIntegrationLaunch.plan(setup: setup, shell: shell, generator: &generator)
        return (plan.launch, plan.status)
    }

    private static func build(_ variables: [String: String], launch: ShellIntegrationLaunch?) -> [String: String] {
        TerminalEnvironmentBuilder.variables(
            shellVariables: variables, overrides: [:], locale: Locale(identifier: "en_US"),
            localeAvailability: POSIXLocaleAvailability { _ in true }, shellIntegration: launch
        )
    }

    /// Fix round 2, S2: without a setup because the install failed, the session is `.unavailable`, not `.off`.
    @Test func aFailedInstallIsUnavailableNotOff() {
        let error = ShellIntegrationError.cannotWrite(folder: Self.wrapper)
        var generator = SystemRandomNumberGenerator()
        for shell in [Self.shell("zsh"), Self.shell("fish")] {
            let plan = ShellIntegrationLaunch.plan(setup: nil, failure: error, shell: shell, generator: &generator)
            #expect(plan.launch == nil)
            #expect(plan.status == .unavailable(error))
        }
        #expect(Self.plan(nil, shell: Self.shell("zsh")).1 == .off)
    }

    @Test func zshGetsTheWrapperAndANonce() throws {
        let (launch, status) = Self.plan(Self.setup, shell: Self.shell("zsh"))
        #expect(status == .waiting)
        let environment = try Self.build(["PATH": "/bin"], launch: #require(launch) as ShellIntegrationLaunch)
        #expect(environment["ZDOTDIR"] == Self.wrapper.path(percentEncoded: false))
        #expect(environment["KITE_USER_ZDOTDIR"] == nil) // the user has none: absent, not empty
        #expect(environment["KITE_SHELL_INTEGRATION_NONCE"] == launch?.nonce)
        #expect(environment["PATH"] == "/bin")
    }

    @Test(arguments: ["", "relative/zsh-config", "/folder with space/zsh"])
    func theUsersZDOTDIRIsPassedOnExactly(value: String) throws {
        let (launch, _) = Self.plan(Self.setup, shell: Self.shell("zsh"))
        let environment = try Self.build(["ZDOTDIR": value], launch: #require(launch) as ShellIntegrationLaunch)
        #expect(environment["KITE_USER_ZDOTDIR"] == value)
        #expect(environment["ZDOTDIR"] == Self.wrapper.path(percentEncoded: false))
    }

    @Test(arguments: ["bash", "fish", "sh", "zsh5"])
    func otherShellsGetNothing(name: String) {
        let (launch, status) = Self.plan(Self.setup, shell: Self.shell(name))
        #expect(launch == nil)
        #expect(status == .unsupportedShell(name))
    }

    @Test func noSetupMeansOffAndNoIntegrationVariables() {
        let (launch, status) = Self.plan(nil, shell: Self.shell("zsh"))
        #expect(launch == nil)
        #expect(status == .off)
        let inherited = ["ZDOTDIR": "kept", "KITE_USER_ZDOTDIR": "stale", "KITE_SHELL_INTEGRATION_NONCE": "stale"]
        let environment = Self.build(inherited, launch: nil)
        #expect(environment["ZDOTDIR"] == "kept")
        #expect(environment["KITE_USER_ZDOTDIR"] == nil)
        #expect(environment["KITE_SHELL_INTEGRATION_NONCE"] == nil)
        #expect(Self.plan(Self.setup, shell: nil).1 == .off)
    }

    @Test func anInheritedUserZDOTDIRNeverOutlivesTheUsersOwnValue() throws {
        let (launch, _) = Self.plan(Self.setup, shell: Self.shell("zsh"))
        let environment = try Self.build(
            ["KITE_USER_ZDOTDIR": "stale"], launch: #require(launch) as ShellIntegrationLaunch
        )
        #expect(environment["KITE_USER_ZDOTDIR"] == nil)
    }

    @Test func eachSessionGetsAFreshRandomNonce() throws {
        let nonces = try (0 ..< 8).map { _ in try #require(Self.plan(Self.setup, shell: Self.shell("zsh")).0).nonce }
        #expect(Set(nonces).count == nonces.count)
        for nonce in nonces {
            #expect(nonce.count >= 32)
            #expect(nonce.allSatisfy { $0.isHexDigit && !$0.isUppercase })
        }
    }

    @Test func theNonceComesFromTheGenerator() {
        var zeros = FixedRandomNumberGenerator(value: 0)
        #expect(ShellIntegrationNonce.make(using: &zeros) == String(repeating: "0", count: 32))
        var ones = FixedRandomNumberGenerator(value: UInt64.max)
        #expect(ShellIntegrationNonce.make(using: &ones) == String(repeating: "f", count: 32))
    }
}

/// Always returns `value`.
private struct FixedRandomNumberGenerator: RandomNumberGenerator {
    let value: UInt64

    mutating func next() -> UInt64 {
        value
    }
}
