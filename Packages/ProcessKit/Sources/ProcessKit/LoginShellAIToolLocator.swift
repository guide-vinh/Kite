import CoreKit
import Foundation
import os

/// Decides whether the user's shell can run a tool: first by `PATH` (every time: it is a file check), then by asking a
/// login shell, which also knows the user's aliases and functions; that answer is cached per environment
/// (`AIToolProbeCache`).
///
/// The name reaches the probe only as an environment variable, never as text the shell parses, and the probe's output
/// is neither read nor logged.
public struct LoginShellAIToolLocator: AIToolLocating {
    /// The variable the probe reads the name from.
    static let probeNameVariable = "KITE_AI_TOOL_PROBE_NAME"
    static let probeCommand = "command -v -- \"$\(probeNameVariable)\""
    /// Shells where `command -v` answers for aliases and functions too. Elsewhere its exit status would not mean "no
    /// such command" (csh has no `command`, fish does not look at functions), so the answer stays undetermined.
    static let probeableShellNames: Set<String> = ["sh", "bash", "zsh", "dash", "ksh"]
    private static let pathSeparator: Character = "/"
    private static let absolutePathPrefix = "/"
    /// `command -v`'s exit statuses for "not found" (127 where the shell itself reports the failure).
    private static let notFoundExitCodes: Set<Int32> = [1, 127]

    private let executableLocator: any ExecutableLocating
    private let runner: any ProcessRunner
    private let logger: Logger
    private let timeout: Duration
    /// The probe's answers (UX1-10): one login shell per tool and environment, not one per New AI Session. Shared by
    /// copies of this locator.
    private let probeCache = AIToolProbeCache()

    public init(
        executableLocator: any ExecutableLocating,
        runner: any ProcessRunner,
        logger: Logger,
        timeout: Duration = ProcessKitTiming.aiToolProbeTimeout
    ) {
        self.executableLocator = executableLocator
        self.runner = runner
        self.logger = logger
        self.timeout = timeout
    }

    public func availability(of toolName: String, in environment: ShellEnvironment) async -> AIToolAvailability {
        if toolName.contains(Self.pathSeparator) {
            return availabilityOfPath(toolName)
        }
        if executableLocator.locate(toolName, in: environment) != nil {
            return .found
        }
        return await probeCache.availability(of: toolName, in: environment) { [self] in
            await probe(toolName, in: environment)
        }
    }

    /// A file check for an absolute path. A relative path is undetermined: it depends on the session's folder.
    private func availabilityOfPath(_ path: String) -> AIToolAvailability {
        guard path.hasPrefix(Self.absolutePathPrefix) else {
            return .undetermined
        }
        return ExecutableFileCheck.isExecutableFile(atPath: path) ? .found : .notFound
    }

    /// One bounded `$SHELL -l -i -c 'command -v …'`. Any failure to get an answer is `.undetermined`.
    private func probe(_ name: String, in environment: ShellEnvironment) async -> AIToolAvailability {
        guard let shell = environment.shell, Self.probeableShellNames.contains(shell.lastPathComponent) else {
            return .undetermined
        }
        var variables = environment.variables
        variables[Self.probeNameVariable] = name
        let result: ProcessResult
        do {
            result = try await runner.run(
                executable: shell,
                arguments: LoginShellEnvironmentProvider.shellArguments + [Self.probeCommand],
                environment: variables,
                currentDirectory: nil,
                timeout: timeout
            )
        } catch {
            logger.warning("Could not ask the login shell about the AI tool; typing the command anyway")
            return .undetermined
        }
        switch result.status {
        case .exited(0):
            return .found
        case let .exited(code) where Self.notFoundExitCodes.contains(code):
            return .notFound
        case .exited, .signaled:
            logger.warning("The login shell gave no answer about the AI tool; typing the command anyway")
            return .undetermined
        }
    }
}
