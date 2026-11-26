import Foundation

/// Previous / Next Agent Turn (G7, FR-TERM-104): which turn mark a jump lands on. Pure; every line is an absolute
/// line of Kite's engine.
///
/// - After a jump that left the view where it put it, the next jump steps from the turn it landed on (`chained`),
///   so two turns on one screen (the view clamped at the live bottom) are each reached in turn.
/// - Otherwise a jump starts from the view: Previous lands on the last turn above the view's bottom (the latest one
///   on screen, else the nearest above it), Next on the first turn below the view's top row.
public enum TerminalAgentTurns {
    /// Where a jump starts: the turn the last jump landed on while the view has not moved since, else the view.
    public enum Origin: Sendable, Equatable {
        case chained(turnLine: Int)
        case view(topLine: Int, rows: Int)
    }

    /// The turn a jump lands on, or `nil` when there is none that way. `lines` are ascending.
    public static func target(from origin: Origin, older: Bool, in lines: [Int]) -> Int? {
        switch origin {
        case let .chained(turnLine):
            return older ? lines.last { $0 < turnLine } : lines.first { $0 > turnLine }
        case let .view(topLine, rows):
            let bottom = topLine + max(rows, 1)
            return older ? lines.last { $0 < bottom } : lines.first { $0 > topLine }
        }
    }
}
