/// Limits of the menu bar's AI session rows (step 52).
extension Limits {
    /// The most characters of a model id a row shows when it has no short form (`MenuBarModelName`).
    static let menuBarModelNameLength = 18
    /// The most characters of a tool name a row shows ("Running <tool>"); MCP tool names can be long.
    static let menuBarToolNameLength = 32
    /// Tokens from which a count reads in millions ("1.2M"); below, in thousands ("124k").
    static let menuBarTokensPerMillion = 1_000_000
    /// Tokens per "k".
    static let menuBarTokensPerThousand = 1000
}
