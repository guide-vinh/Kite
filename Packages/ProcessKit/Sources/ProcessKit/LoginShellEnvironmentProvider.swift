import CoreKit
import Foundation
import os

/// Captures the environment of the user's login shell (`$SHELL -l -i -c ...`), so PATH includes
/// what rc files add (brew, nvm, ...). Falls back to `baseEnvironment` on any failure.
/// Stateless: resolving once at startup is the composition root's job.
public struct LoginShellEnvironmentProvider: ShellEnvironmentProvider {
    /// Printed before `env -0`; everything the rc files print earlier is ignored.
    public static let environmentMarker = "__KITE_ENV_BEGIN_6F1C2A9E-3B7D-4E58-9A0C-D2B4E8F17A35__"
    /// Login, interactive (so `.zshrc`/`.bashrc` run), then the command string.
    static let shellArguments = ["-l", "-i", "-c"]
    static let captureCommand = "printf '%s' '\(environmentMarker)'; env -0"

    private let runner: any ProcessRunner
    private let shellResolver: LoginShellResolver
    private let baseEnvironment: [String: String]
    private let logger: Logger
    private let timeout: Duration
    private let parser = EnvironmentOutputParser(marker: environmentMarker)

    public init(
        runner: any ProcessRunner,
        shellResolver: LoginShellResolver,
        baseEnvironment: [String: String],
        logger: Logger,
        timeout: Duration = ProcessKitTiming.loginShellEnvironmentTimeout
    ) {
        self.runner = runner
        self.shellResolver = shellResolver
        self.baseEnvironment = baseEnvironment
        self.logger = logger
        self.timeout = timeout
    }

    public func resolve() async -> ShellEnvironment {
        guard let shell = shellResolver.resolve() else {
            return fallback(shell: nil, reason: .noUsableShell)
        }
        let result: ProcessResult
        do {
            result = try await runner.run(
                executable: shell,
                arguments: Self.shellArguments + [Self.captureCommand],
                environment: baseEnvironment,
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
            return ShellEnvironment(shell: shell, variables: variables, source: .loginShell)
        } catch {
            switch error {
            case .markerMissing: return fallback(shell: shell, reason: .markerMissing)
            case .noEntries: return fallback(shell: shell, reason: .unparsableOutput)
            }
        }
    }

    /// Logs the shell path and the reason only — never variable names, values or process output.
    private func fallback(shell: URL?, reason: ShellEnvironmentFallbackReason) -> ShellEnvironment {
        let shellPath = shell?.path ?? "-"
        let reasonText = String(describing: reason)
        logger.warning("Using app environment; shell \(shellPath): \(reasonText, privacy: .public)")
        return ShellEnvironment(shell: shell, variables: baseEnvironment, source: .fallback(reason))
    }
}
