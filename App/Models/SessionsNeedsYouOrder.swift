import Foundation

/// The sessions that wait for the user, in the order "Next session that needs you" visits them (G3), pure.
///
/// - **Waiting:** a row whose state needs the user (Needs you or Error, `MenuBarSessionState.needsUser`, the test the
///   menu bar's attention icon uses). Working and Idle rows are never in it.
/// - **Order:** oldest first by the row's time (`since`); a row with no known time comes after every row with one;
///   equal times, and rows with no time, keep the snapshot's order (rail order, then tab order).
struct SessionsNeedsYouOrder: Sendable, Equatable {
    /// The waiting rows, in visiting order.
    let rows: [MenuBarSessionRow]

    /// - Parameter rows: the snapshot's rows, in its order.
    init(rows: [MenuBarSessionRow]) {
        let waiting = rows.enumerated().filter(\.element.state.needsUser)
        self.rows = waiting.sorted(by: Self.precedes).map(\.element)
    }

    var isEmpty: Bool {
        rows.isEmpty
    }

    func contains(_ target: TerminalNotificationTarget) -> Bool {
        rows.contains { $0.target == target }
    }

    /// The waiting row after `current`, wrapping to the first; the first when `current` is `nil` or not waiting;
    /// `nil` when nothing waits.
    func next(after current: TerminalNotificationTarget?) -> MenuBarSessionRow? {
        guard let first = rows.first else {
            return nil
        }
        guard let current, let index = rows.firstIndex(where: { $0.target == current }) else {
            return first
        }
        return rows[(index + 1) % rows.count]
    }

    private static func precedes(
        _ lhs: (offset: Int, element: MenuBarSessionRow), _ rhs: (offset: Int, element: MenuBarSessionRow)
    ) -> Bool {
        switch (lhs.element.since, rhs.element.since) {
        case let (left?, right?) where left != right:
            left < right
        case (.some, nil):
            true
        case (nil, .some):
            false
        default:
            lhs.offset < rhs.offset // Equal or both unknown: the snapshot's order.
        }
    }
}
