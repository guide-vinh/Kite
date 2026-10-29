/// Resolves the user's shell environment.
public protocol ShellEnvironmentProvider: Sendable {
    /// Never fails: on any problem it returns a fallback environment whose `source` says why.
    func resolve() async -> ShellEnvironment
}
