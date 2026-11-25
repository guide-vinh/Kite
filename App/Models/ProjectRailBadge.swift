import CoreGraphics

/// One status badge on a rail avatar and where it sits (project rail spec §1): Claude running top-right (14 pt disc),
/// terminal running bottom-right (9 pt dot), uncommitted changes bottom-left (8 pt dot), each centred
/// `Layout.projectRailBadgeInset` inside the avatar's corner. Its 2 pt ring is a hole cut out of the avatar
/// (`cutout(inAvatarOf:)`), so what shows in the ring is always exactly the surface behind the tile (rail, hover plate
/// or active plate), also while a plate fades in. Pure geometry, in the avatar's coordinates (origin top-left). The
/// discs and their inset follow the UI text size (`scale`); the ring's width does not (a stroke).
struct ProjectRailBadge: Sendable, Hashable {
    enum Kind: Sendable, Hashable, CaseIterable {
        case claude
        case terminal
        case dirty
        case bell
        /// A linked worktree whose main repository is not open (G5-C): the branch disc at the avatar's bottom centre.
        case worktree
    }

    let kind: Kind

    /// Most marks a child tile (a linked worktree under its main repository, drawn smaller) shows; the rest are in
    /// its expanded row and its accessibility value.
    static let childLimit = 2

    /// The badges an item shows, back to front. `.worktree` adds the branch disc. A child shows at most `childLimit`,
    /// agent state first (Claude running, then the attention mark), then changes, then the terminal (which Claude's
    /// running already implies).
    static func badges(
        for item: ProjectRailItem, role: ProjectRailEntry.Role = .project
    ) -> [ProjectRailBadge] {
        guard !role.isChild else {
            let ranked: [(Bool, Kind)] = [
                (item.claude == .running, .claude), (item.showsAttentionMark, .bell), (item.isDirty, .dirty),
                (item.isTerminalRunning, .terminal),
            ]
            return ranked.filter(\.0).prefix(childLimit).map { ProjectRailBadge(kind: $0.1) }
        }
        var badges: [ProjectRailBadge] = []
        if role.ownTileWorktree != nil {
            badges.append(ProjectRailBadge(kind: .worktree))
        }
        if item.claude == .running {
            badges.append(ProjectRailBadge(kind: .claude))
        }
        if item.isTerminalRunning {
            badges.append(ProjectRailBadge(kind: .terminal))
        }
        if item.isDirty {
            badges.append(ProjectRailBadge(kind: .dirty))
        }
        if item.showsAttentionMark {
            badges.append(ProjectRailBadge(kind: .bell))
        }
        return badges
    }

    /// The disc's diameter (without its ring) at `scale`.
    func diameter(at scale: UIScale) -> CGFloat {
        switch kind {
        case .claude:
            scale.length(Layout.projectRailClaudeBadgeSize)
        case .terminal:
            scale.length(Layout.projectRailTerminalBadgeSize)
        case .dirty, .bell:
            scale.length(Layout.projectRailDirtyBadgeSize)
        case .worktree:
            scale.length(Layout.projectRailWorktreeBadgeSize)
        }
    }

    /// The disc's centre in an avatar of `side` × `side` at `scale`.
    func centre(inAvatarOf side: CGFloat, scale: UIScale) -> CGPoint {
        let near = scale.length(Layout.projectRailBadgeInset)
        let far = side - near
        switch kind {
        case .claude:
            return CGPoint(x: far, y: near)
        case .terminal:
            return CGPoint(x: far, y: far)
        case .dirty:
            return CGPoint(x: near, y: far)
        case .bell:
            return CGPoint(x: near, y: near)
        case .worktree:
            return CGPoint(x: side / 2, y: far)
        }
    }

    /// The disc plus its ring: the circle cut out of the avatar.
    func cutout(inAvatarOf side: CGFloat, scale: UIScale) -> CGRect {
        let centre = centre(inAvatarOf: side, scale: scale)
        let radius = diameter(at: scale) / 2 + Layout.projectRailBadgeRingWidth
        return CGRect(x: centre.x - radius, y: centre.y - radius, width: 2 * radius, height: 2 * radius)
    }
}
