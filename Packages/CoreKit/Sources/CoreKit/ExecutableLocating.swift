import Foundation

/// Finds executables (e.g. `git`) by name at runtime instead of hardcoding paths.
public protocol ExecutableLocating: Sendable {
    /// Returns the first executable file named `name` on the environment's `PATH`, or `nil`.
    func locate(_ name: String, in environment: ShellEnvironment) -> URL?
}
