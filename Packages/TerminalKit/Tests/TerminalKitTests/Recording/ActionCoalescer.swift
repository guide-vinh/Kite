import TerminalCore

/// Joins adjacent `.printRun` actions: the parser may end a print run at any `feed` boundary, so only the coalesced
/// list is comparable across chunkings (TE-PAR-02).
enum ActionCoalescer {
    static func coalesced(_ actions: [TerminalAction]) -> [TerminalAction] {
        var result: [TerminalAction] = []
        result.reserveCapacity(actions.count)
        for action in actions {
            if case let .printRun(next) = action, case let .printRun(previous)? = result.last {
                result[result.count - 1] = .printRun(previous + next)
            } else {
                result.append(action)
            }
        }
        return result
    }
}
