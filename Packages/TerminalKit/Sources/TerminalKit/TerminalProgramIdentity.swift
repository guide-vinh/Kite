/// Who the terminal says it is to the programs in it (step 50 A10): `TERM_PROGRAM` and `TERM_PROGRAM_VERSION`. Claude
/// Code and Codex choose their notification channel and key handling from them. The App builds it from its bundle
/// (CLAUDE.md §4: no literal here); `nil` sets neither variable (inherited ones are removed either way).
public struct TerminalProgramIdentity: Sendable, Equatable {
    /// The app's name, e.g. `Kite`.
    public let name: String
    /// The app's short version, e.g. `0.1.0`; empty when the bundle has none (then no version variable is set).
    public let version: String

    public init(name: String, version: String) {
        self.name = name
        self.version = version
    }
}
