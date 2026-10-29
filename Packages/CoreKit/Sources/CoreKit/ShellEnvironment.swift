import Foundation

/// The user's shell and the environment used for terminal sessions and git calls.
public struct ShellEnvironment: Sendable, Equatable {
    /// The user's login shell; `nil` only when no usable shell exists.
    public let shell: URL?
    public let variables: [String: String]
    public let source: ShellEnvironmentSource

    public init(shell: URL?, variables: [String: String], source: ShellEnvironmentSource) {
        self.shell = shell
        self.variables = variables
        self.source = source
    }
}
