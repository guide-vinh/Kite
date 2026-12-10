import Foundation

/// One tile of the rail as drawn (G5-C): the project and how it relates to a worktree.
struct ProjectRailEntry: Sendable, Equatable, Identifiable {
    /// What a linked worktree's tile names: its main repository's folder name and its branch.
    struct Worktree: Sendable, Equatable {
        /// The main worktree's folder name ("harbor").
        let mainName: String
        /// The worktree's branch, else its folder name (detached).
        let branch: String
    }

    enum Role: Sendable, Equatable {
        /// An ordinary project (or a main worktree).
        case project
        /// A linked worktree whose main repository is not open: its own tile, marked with the branch glyph.
        case worktree(Worktree)
        /// A linked worktree drawn under its main repository's tile, smaller, in that tile's colour.
        case child(Worktree)
    }

    let item: ProjectRailItem
    let role: Role
    /// The item's index in rail order (`ProjectRailViewModel.items`), for drops.
    let railIndex: Int
    /// The `railIndex` of the group's top tile: a child's main repository, else the entry's own.
    let group: Int

    init(item: ProjectRailItem, role: Role, railIndex: Int, group: Int? = nil) {
        self.item = item
        self.role = role
        self.railIndex = railIndex
        self.group = group ?? railIndex
    }

    var id: URL {
        item.url
    }

    /// The worktree it shows, for either worktree role.
    var worktree: Worktree? {
        switch role {
        case .project: nil
        case let .worktree(worktree), let .child(worktree): worktree
        }
    }

    var isChild: Bool {
        role.isChild
    }

    /// A child is never a drag source: it moves with its group (its main repository's tile is dragged), so it can
    /// never be dropped outside the group.
    var isDraggable: Bool {
        !isChild
    }

    /// How each of `shown` (the tiles drawn, in order) joins the tile above it: a child right under its main
    /// repository or a sibling is joined; a child the overflow drew away from its group (the current tile in the last
    /// place) is not joined to a stranger.
    static func joins(of shown: [ProjectRailEntry]) -> [ProjectRailJoin] {
        shown.indices.map { position in
            let entry = shown[position]
            guard entry.isChild, position > 0, shown[position - 1].group == entry.group else {
                return .none
            }
            return shown[position - 1].isChild ? .sibling : .parent
        }
    }
}

extension ProjectRailEntry.Role {
    /// The worktree of a tile marked as its own (`.worktree`); `nil` for a project or a child.
    var ownTileWorktree: ProjectRailEntry.Worktree? {
        if case let .worktree(worktree) = self {
            return worktree
        }
        return nil
    }

    var isChild: Bool {
        if case .child = self {
            return true
        }
        return false
    }
}
