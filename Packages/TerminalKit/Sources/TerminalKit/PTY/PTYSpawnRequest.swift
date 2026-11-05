import Foundation

/// What to run on a PTY: an executable resolved by the caller (never looked up on PATH here), its full `argv`
/// (including `argv[0]`), the complete environment and the working directory.
struct PTYSpawnRequest: Equatable, Sendable {
    var executable: URL
    /// The whole argument vector, `argv[0]` first (e.g. `"-zsh"` for a login shell).
    var arguments: [String]
    /// The child's whole environment; nothing is inherited from Kite.
    var environment: [String: String]
    var workingDirectory: URL

    /// `KEY=value` entries, sorted by key so the child's `envp` is deterministic.
    var environmentEntries: [String] {
        environment.sorted { $0.key < $1.key }.map { "\($0.key)=\($0.value)" }
    }
}
