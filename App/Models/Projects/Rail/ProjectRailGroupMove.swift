import Foundation

/// Move Up / Move Down on the grouped rail (G5-C review, pure): a group, a main repository's tile with its linked
/// worktrees' child tiles (`ProjectRailArrangement`), moves as one past the neighbouring tile or group; an ungrouped
/// tile is a group of one. A child moves only with its group, so it has no move items at all.
enum ProjectRailGroupMove {
    /// The rail as drawn, as groups of project URLs: each group's top tile first, then its children.
    static func groups(of entries: [ProjectRailEntry]) -> [[URL]] {
        var groups: [[URL]] = []
        for entry in entries {
            if entry.isChild, let last = groups.indices.last {
                groups[last].append(entry.id)
            } else {
                groups.append([entry.id])
            }
        }
        return groups
    }

    /// The top tile of the group `url`'s group moves past with `offset` (its sign: up or down), `nil` when it does
    /// not move: `url` is a child or not on the rail, or its group is at that end.
    static func neighbour(of url: URL, by offset: Int, in groups: [[URL]]) -> URL? {
        guard let (_, target) = indices(of: url, by: offset, in: groups) else {
            return nil
        }
        return groups[target].first
    }

    /// The 1-based place of `url`'s tile as drawn after its group moved by `offset`; `nil` when it does not move.
    static func position(afterMoving url: URL, by offset: Int, in groups: [[URL]]) -> Int? {
        guard let (index, target) = indices(of: url, by: offset, in: groups) else {
            return nil
        }
        var moved = groups
        moved.swapAt(index, target)
        return Array(moved.joined()).firstIndex(of: url).map { $0 + 1 }
    }

    /// The menu's move items for `url`: Move Up and Move Down on a group's top tile (each enabled where the group
    /// moves), none on a child, which would do nothing (G5-C review).
    static func items(for url: URL, in groups: [[URL]]) -> [ProjectRailMoveItem] {
        guard groups.contains(where: { $0.first == url }) else {
            return []
        }
        return ProjectRailMoveItem.Direction.allCases.map { direction in
            ProjectRailMoveItem(
                direction: direction, isEnabled: neighbour(of: url, by: direction.offset, in: groups) != nil
            )
        }
    }

    /// The index of the group `url` tops and of the group it moves past.
    private static func indices(of url: URL, by offset: Int, in groups: [[URL]]) -> (Int, Int)? {
        guard offset != 0, let index = groups.firstIndex(where: { $0.first == url }) else {
            return nil
        }
        let target = index + offset.signum()
        return groups.indices.contains(target) ? (index, target) : nil
    }
}
