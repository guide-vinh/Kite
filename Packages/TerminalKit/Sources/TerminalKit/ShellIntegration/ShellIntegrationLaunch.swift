import CoreKit
import Foundation

/// How one session starts its shell with shell integration (brief 49 Peer 1, FR-TERM-19): the wrapper folder and a
/// fresh nonce. Pure; `TerminalEnvironmentBuilder` applies it to the child environment.
struct ShellIntegrationLaunch: Sendable, Equatable {
    /// The only shell Kite integrates with this step (DECISIONS: zsh first; bash and fish later).
    static let supportedShellName = "zsh"

    let wrapperFolder: URL
    let nonce: String

    /// The launch for a session with `setup` and `shell`, and the session's first status: without a setup
    /// `.unavailable` when the install failed (`failure`), else `.off`; `.off` without a shell; `.unsupportedShell`
    /// for a shell other than zsh (no launch); else `.waiting`.
    static func plan(
        setup: ShellIntegrationSetup?,
        failure: ShellIntegrationError? = nil,
        shell: URL?,
        generator: inout some RandomNumberGenerator
    ) -> (launch: ShellIntegrationLaunch?, status: ShellIntegrationStatus) {
        guard let setup else {
            return (nil, failure.map(ShellIntegrationStatus.unavailable) ?? .off)
        }
        guard let shell else {
            return (nil, .off)
        }
        let name = shell.lastPathComponent
        guard name == supportedShellName else {
            return (nil, .unsupportedShell(name))
        }
        let launch = ShellIntegrationLaunch(
            wrapperFolder: setup.wrapperFolder,
            nonce: ShellIntegrationNonce.make(using: &generator)
        )
        return (launch, .waiting)
    }

    /// Points zsh at the wrapper: `KITE_USER_ZDOTDIR` gets the user's `ZDOTDIR` from `environment` (left out when
    /// the user has none, which is how the wrapper tells "unset" from "empty"), then `ZDOTDIR` the wrapper and
    /// `KITE_SHELL_INTEGRATION_NONCE` the nonce.
    func apply(to environment: inout [String: String]) {
        environment[TerminalEnvironmentKey.userZshDotDirectory] = environment[TerminalEnvironmentKey.zshDotDirectory]
        environment[TerminalEnvironmentKey.zshDotDirectory] = wrapperFolder.path(percentEncoded: false)
        environment[TerminalEnvironmentKey.shellIntegrationNonce] = nonce
    }
}
