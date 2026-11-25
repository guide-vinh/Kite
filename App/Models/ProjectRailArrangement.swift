import Foundation

/// The rail's tiles as drawn (G5-C phase 1, pure): which open projects are linked worktrees (from their
/// `ProjectWorktreeFact`) and, for variant B, the order with each main repository's worktrees right under it.
/// `key` spells a folder canonically (`ProjectWorktreeFact.comparablePath`; tests pass plain paths).
enum ProjectRailArrangement {
    static func entries(
        _ items: [ProjectRailItem],
        facts: (URL) -> ProjectWorktreeFact?,
        style: ProjectRailWorktreeStyle,
        key: (URL) -> String = ProjectWorktreeFact.comparablePath
    ) -> [ProjectRailEntry] {
        let worktrees = items.map { worktree(of: $0, fact: facts($0.url)) }
        switch style {
        case .ownTiles:
            return items.indices.map { index in
                let role: ProjectRailEntry.Role = worktrees[index].map { .worktree($0.shown) } ?? .project
                return ProjectRailEntry(item: items[index], role: role, railIndex: index)
            }
        case .grouped:
            return grouped(items, worktrees: worktrees, key: key)
        }
    }

    /// Variant B: a linked worktree whose main repository is open follows that tile (in rail order among its
    /// siblings); the others stay in rail order, marked as in A.
    private static func grouped(
        _ items: [ProjectRailItem], worktrees: [Linked?], key: (URL) -> String
    ) -> [ProjectRailEntry] {
        let openKeys = items.map { key($0.url) }
        let parentIndex: [Int?] = worktrees.map { linked in
            linked.flatMap { openKeys.firstIndex(of: key($0.main)) }
        }
        var entries: [ProjectRailEntry] = []
        for index in items.indices where parentIndex[index] == nil {
            let role: ProjectRailEntry.Role = worktrees[index].map { .worktree($0.shown) } ?? .project
            entries.append(ProjectRailEntry(item: items[index], role: role, railIndex: index))
            for child in items.indices where parentIndex[child] == index {
                guard let linked = worktrees[child] else { continue }
                entries.append(ProjectRailEntry(item: items[child], role: .child(linked.shown), railIndex: child))
            }
        }
        return entries
    }

    /// The rail's drop slot for a slot between the drawn entries: before the entry at `slot` (a child counts as the
    /// end of its group, so nothing lands inside a group), or after the last one.
    static func railSlot(forEntrySlot slot: Int, entries: [ProjectRailEntry], count: Int) -> Int {
        guard slot >= 0 else { return 0 }
        let next = entries.dropFirst(slot).first { !$0.isChild }
        return next?.railIndex ?? count
    }

    private struct Linked {
        let main: URL
        let shown: ProjectRailEntry.Worktree
    }

    private static func worktree(of item: ProjectRailItem, fact: ProjectWorktreeFact?) -> Linked? {
        guard let fact, fact.isLinked, let main = fact.mainWorktree else { return nil }
        let folder = fact.worktreeFolder?.lastPathComponent ?? item.name
        return Linked(main: main, shown: .init(mainName: main.lastPathComponent, branch: fact.branch ?? folder))
    }
}
