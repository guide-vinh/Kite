/// Tells whether the user's shell can run a tool, before a new AI session tab is opened for it.
public protocol AIToolLocating: Sendable {
    /// - Parameters:
    ///   - toolName: a bare name or a path, from `AISessionCommand.toolNameToCheck`.
    ///   - environment: the resolved login-shell environment.
    func availability(of toolName: String, in environment: ShellEnvironment) async -> AIToolAvailability
}
