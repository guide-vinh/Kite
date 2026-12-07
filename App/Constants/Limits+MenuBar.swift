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
    /// The share of the model's window from which a row's context bar is drawn in the warning colour, and from which
    /// in the critical colour (`MenuBarContextLevel`).
    static let menuBarContextWarningFraction = 0.8
    static let menuBarContextCriticalFraction = 0.95
    /// The percentage from which a usage window is near its limit: bold beside the icon, the warning glyph in the
    /// panel, and the week beside the icon. Where the bar turns to the warning colour.
    static let accountUsageNearPercent = Int(menuBarContextWarningFraction * 100)
    /// The most context samples kept per AI session, in memory (G6, `AgentContextSampler`): an hour of changes at one
    /// per `Timing.agentContextSampleInterval`.
    static let agentContextSampleCap = 120
    /// The fewest points a row's context sparkline is drawn with (one point is no line).
    static let agentContextSparklineMinPoints = 2
    /// The share of the window from which a row warns that the session is near its window (G6, glyph and text,
    /// `MenuBarNearWindowLabel`): where its context bar turns to the warning colour.
    static let agentContextNearWindowFraction = menuBarContextWarningFraction
}
