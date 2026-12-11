import Foundation
import Observation

/// A project's closed tabs, newest last, for Reopen Closed Tab (REOPENTAB, ADR 2026-12-11-reopen-closed-tab). In
/// memory only: it goes with the project's workspace (project closed, Kite quit). At most `limit` entries; the oldest
/// is forgotten beyond it. Editor and terminal tabs share the one list, so the last tab closed comes back first.
@MainActor
@Observable
final class ClosedTabHistory {
    private(set) var entries: [ClosedTab] = []
    @ObservationIgnored let limit: Int

    init(limit: Int = Limits.maxClosedTabs) {
        self.limit = max(limit, 0)
    }

    /// Whether Reopen Closed Tab has anything to bring back (the menu items are disabled otherwise).
    var canReopen: Bool {
        !entries.isEmpty
    }

    /// Notes a closed tab as the newest entry.
    func push(_ entry: ClosedTab) {
        entries.append(entry)
        if entries.count > limit {
            entries.removeFirst(entries.count - limit)
        }
    }

    /// Takes the newest entry; `nil` when there is none.
    func pop() -> ClosedTab? {
        entries.popLast()
    }
}
