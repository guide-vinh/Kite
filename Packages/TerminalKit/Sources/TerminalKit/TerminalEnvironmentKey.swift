/// Names of the environment variables TerminalKit sets or inspects.
enum TerminalEnvironmentKey {
    static let term = "TERM"
    static let colorTerm = "COLORTERM"
    static let lang = "LANG"
    static let characterType = "LC_CTYPE"
    /// Prefix of the terminal recorder's control variables (its folder variable, brief T16). They configure Kite
    /// itself and are removed from every child environment, in every build. A prefix, not the full name, so the normal
    /// app binary and sources never contain the recorder's variable name (the recorder gates
    /// `scripts/check-recorder-symbols.sh` and `scripts/check-recorder-sources.sh` look for it).
    static let recorderVariablePrefix = "KITE_TERMREC_"
}
