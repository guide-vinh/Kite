/// Names of the environment variables TerminalKit sets or inspects.
enum TerminalEnvironmentKey {
    static let term = "TERM"
    static let colorTerm = "COLORTERM"
    /// Prefix of the terminal recorder's control variables (its folder variable, brief T16). They configure Kite
    /// itself and are removed from every child environment, in every build. A prefix, not the full name, so the normal
    /// app binary and sources never contain the recorder's variable name (the recorder gates
    /// `scripts/check-recorder-symbols.sh` and `scripts/check-recorder-sources.sh` look for it).
    static let recorderVariablePrefix = "KITE_TERMREC_"
    /// zsh's folder of startup files; points at the shell integration wrapper while zsh starts (brief 49 Peer 1).
    static let zshDotDirectory = "ZDOTDIR"
    /// The user's own `ZDOTDIR` for the wrapper; absent when the user has none. The wrapper removes it.
    static let userZshDotDirectory = "KITE_USER_ZDOTDIR"
    /// The session's shell integration nonce for the wrapper; the wrapper removes it before any user file runs.
    static let shellIntegrationNonce = "KITE_SHELL_INTEGRATION_NONCE"
    /// The integration's own variables: removed from every child environment unless this session sets them.
    static let shellIntegrationVariables: Set<String> = [userZshDotDirectory, shellIntegrationNonce]
}
