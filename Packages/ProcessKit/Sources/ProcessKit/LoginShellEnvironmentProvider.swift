import CoreKit
import Foundation
import os

/// Captures the environment of the user's login shell (`$SHELL -l -i -c ...`), so PATH includes
/// what rc files add (brew, nvm, ...).
///
/// The shell starts from a clean, launchd-like base environment (`LoginShellBaseEnvironmentKey.all`: account
/// `HOME`/`USER`/`LOGNAME`, `SHELL`, `TMPDIR`, `LANG` or `LC_CTYPE`, the system default `PATH`,
/// `__CF_USER_TEXT_ENCODING`, launchd's `SSH_AUTH_SOCK`),
/// never from Kite's own process environment, so the result depends only on the account and the shell's startup
/// files, not on how Kite was launched. On any failure the same clean base is returned with a `.fallback` source.
/// Stateless: resolving once at startup is the composition root's job.
public struct LoginShellEnvironmentProvider: ShellEnvironmentProvider {
    /// Printed before `env -0`; everything the rc files print earlier is ignored.
    public static let environmentMarker = "__KITE_ENV_BEGIN_6F1C2A9E-3B7D-4E58-9A0C-D2B4E8F17A35__"
    /// Login, interactive (so `.zshrc`/`.bashrc` run), then the command string.
    static let shellArguments = ["-l", "-i", "-c"]
    static let captureCommand = "printf '%s' '\(environmentMarker)'; env -0"

    private let runner: any ProcessRunner
    private let shellResolver: LoginShellResolver
    private let inheritedEnvironment: [String: String]
    private let systemValues: LoginShellSystemValues
    private let logger: Logger
    private let timeout: Duration
    private let parser = EnvironmentOutputParser(marker: environmentMarker)

    /// - Parameters:
    ///   - inheritedEnvironment: Kite's own process environment. Only `__CF_USER_TEXT_ENCODING` and
    ///     `SSH_AUTH_SOCK` are read from it; nothing else is passed to the shell or returned.
    ///   - systemValues: sources for the clean base environment (`LoginShellSystemValues.live()` in the app).
    public init(
        runner: any ProcessRunner,
        shellResolver: LoginShellResolver,
        inheritedEnvironment: [String: String],
        systemValues: LoginShellSystemValues,
        logger: Logger,
        timeout: Duration = ProcessKitTiming.loginShellEnvironmentTimeout
    ) {
        self.runner = runner
        self.shellResolver = shellResolver
        self.inheritedEnvironment = inheritedEnvironment
        self.systemValues = systemValues
        self.logger = logger
        self.timeout = timeout
    }

    /// Same as the designated init with `systemValues: .live()`.
    /// - Parameter baseEnvironment: treated as the **inherited** environment (Kite's process environment):
    ///   only `__CF_USER_TEXT_ENCODING` and `SSH_AUTH_SOCK` are read from it. It is no longer passed to the shell
    ///   or used as fallback.
    public init(
        runner: any ProcessRunner,
        shellResolver: LoginShellResolver,
        baseEnvironment: [String: String],
        logger: Logger,
        timeout: Duration = ProcessKitTiming.loginShellEnvironmentTimeout
    ) {
        self.init(
            runner: runner,
            shellResolver: shellResolver,
            inheritedEnvironment: baseEnvironment,
            systemValues: .live(),
            logger: logger,
            timeout: timeout
        )
    }

    public func resolve() async -> ShellEnvironment {
        guard let shell = shellResolver.resolve() else {
            return fallback(shell: nil, reason: .noUsableShell)
        }
        let base = baseEnvironment(shell: shell)
        let result: ProcessResult
        do {
            result = try await runner.run(
                executable: shell,
                arguments: Self.shellArguments + [Self.captureCommand],
                environment: base,
                currentDirectory: nil,
                timeout: timeout
            )
        } catch {
            return fallback(shell: shell, reason: .processFailed(error))
        }
        guard result.succeeded else {
            return fallback(shell: shell, reason: .unsuccessfulExit(result.status))
        }
        do {
            let variables = try parser.parse(result.standardOutput)
            let cleaned = LoginShellBaseEnvironment.removingUnusedLocaleSeed(from: variables, base: base)
            return ShellEnvironment(shell: shell, variables: cleaned, source: .loginShell)
        } catch {
            switch error {
            case .markerMissing: return fallback(shell: shell, reason: .markerMissing)
            case .noEntries: return fallback(shell: shell, reason: .unparsableOutput)
            }
        }
    }

    private func baseEnvironment(shell: URL?) -> [String: String] {
        LoginShellBaseEnvironment.make(inherited: inheritedEnvironment, shell: shell, values: systemValues)
    }

    /// Logs the shell path and the reason only — never variable names, values or process output.
    private func fallback(shell: URL?, reason: ShellEnvironmentFallbackReason) -> ShellEnvironment {
        let shellPath = shell?.path ?? "-"
        let reasonText = String(describing: reason)
        logger.warning("Using clean base environment; shell \(shellPath): \(reasonText, privacy: .private)")
        return ShellEnvironment(shell: shell, variables: baseEnvironment(shell: shell), source: .fallback(reason))
    }
}
