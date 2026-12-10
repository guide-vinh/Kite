/// Where a terminal tab's session baseline is (`TerminalTabsViewModel+SessionBaseline`).
enum AISessionBaselineState: Sendable, Equatable {
    /// The snapshot is being taken.
    case pending
    case ready(AISessionBaseline)
    case failed(AISessionBaselineFailure)

    var baseline: AISessionBaseline? {
        if case let .ready(baseline) = self {
            return baseline
        }
        return nil
    }
}
