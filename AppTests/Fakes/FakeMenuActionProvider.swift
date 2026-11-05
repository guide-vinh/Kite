@testable import Kite

/// Search Everywhere's actions without a real menu: returns `entries` and records every action run (a disabled
/// entry, or one not in `entries`, does not run).
@MainActor
final class FakeMenuActionProvider: MenuActionProviding {
    var entries: [MenuActionEntry]
    private(set) var performed: [[String]] = []
    private(set) var snapshotCount = 0

    init(entries: [MenuActionEntry] = []) {
        self.entries = entries
    }

    func actions() -> [MenuActionEntry] {
        snapshotCount += 1
        return entries
    }

    func perform(_ entry: MenuActionEntry) -> Bool {
        guard entries.contains(where: { $0.path == entry.path && $0.isEnabled }) else {
            return false
        }
        performed.append(entry.path)
        return true
    }
}
