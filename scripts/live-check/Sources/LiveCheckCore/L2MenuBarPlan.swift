import Foundation

/// The menu bar checks' expectations, pure (FR-TERM-84 order, FR-TERM-85 keyboard): which row order the panel must
/// show for known sessions, and which row ↓ / ↑ presses end on.
public enum L2MenuBarPlan {
    /// One fixture session: its name, project, tab index in that project, kind and whether it needs the user.
    public struct Session: Sendable, Equatable {
        public let name: String
        public let project: String
        public let tab: Int
        public let kind: AgentStubKind
        public let needsUser: Bool

        public init(name: String, project: String, tab: Int, kind: AgentStubKind, needsUser: Bool) {
            self.name = name
            self.project = project
            self.tab = tab
            self.kind = kind
            self.needsUser = needsUser
        }
    }

    public enum Move: String, Sendable {
        case down
        case up
    }

    /// The names in the order FR-TERM-84 gives: rows that need the user first (inside and across groups), each part
    /// in rail order of the projects, then tab order.
    public static func expectedOrder(_ sessions: [Session], rail: [String]) -> [String] {
        func railIndex(_ project: String) -> Int {
            rail.firstIndex(of: project) ?? rail.count
        }
        let sorted = sessions.sorted { lhs, rhs in
            if lhs.needsUser != rhs.needsUser {
                return lhs.needsUser
            }
            if railIndex(lhs.project) != railIndex(rhs.project) {
                return railIndex(lhs.project) < railIndex(rhs.project)
            }
            return lhs.tab < rhs.tab
        }
        return sorted.map(\.name)
    }

    /// The focused row after `moves` from no focus, over `count` rows (`MenuBarRowNavigation`): from none ↓ goes to the
    /// first and ↑ to the last; the ends stay put. `nil` without rows or moves.
    public static func focusedIndex(after moves: [Move], count: Int) -> Int? {
        guard count > 0 else { return nil }
        var index: Int?
        for move in moves {
            switch (move, index) {
            case (.down, nil): index = 0
            case (.up, nil): index = count - 1
            case let (.down, current?): index = min(current + 1, count - 1)
            case let (.up, current?): index = max(current - 1, 0)
            }
        }
        return index
    }
}
