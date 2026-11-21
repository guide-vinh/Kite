import Foundation

/// Where ↑ and ↓ move the keyboard focus in the menu bar's session list (step 52): to the next or previous row in
/// the order shown (needing rows first); from no focused row, ↓ goes to the first and ↑ to the last; the ends stay put.
/// Pure.
enum MenuBarRowNavigation {
    enum Move: Sendable, Equatable {
        case up
        case down
    }

    static func target(from current: UUID?, move: Move, in ids: [UUID]) -> UUID? {
        guard let current, let index = ids.firstIndex(of: current) else {
            return move == .down ? ids.first : ids.last
        }
        switch move {
        case .down: return ids[min(index + 1, ids.count - 1)]
        case .up: return ids[max(index - 1, 0)]
        }
    }
}
