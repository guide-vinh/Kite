import CoreGraphics

/// One status badge on a rail avatar and where it sits (project rail spec §1): Claude running top-right (14 pt disc),
/// terminal running bottom-right (9 pt dot), uncommitted changes bottom-left (8 pt dot), each centred
/// `Layout.projectRailBadgeInset` inside the avatar's corner. Its 2 pt ring is a hole cut out of the avatar
/// (`cutout(inAvatarOf:)`), so what shows in the ring is always exactly the surface behind the tile (rail, hover plate
/// or active plate), also while a plate fades in. Pure geometry, in the avatar's coordinates (origin top-left).
struct ProjectRailBadge: Sendable, Hashable {
    enum Kind: Sendable, Hashable, CaseIterable {
        case claude
        case terminal
        case dirty
    }

    let kind: Kind

    /// The badges an item shows, back to front.
    static func badges(for item: ProjectRailItem) -> [ProjectRailBadge] {
        var badges: [ProjectRailBadge] = []
        if item.claude == .running {
            badges.append(ProjectRailBadge(kind: .claude))
        }
        if item.isTerminalRunning {
            badges.append(ProjectRailBadge(kind: .terminal))
        }
        if item.isDirty {
            badges.append(ProjectRailBadge(kind: .dirty))
        }
        return badges
    }

    /// The disc's diameter (without its ring).
    var diameter: CGFloat {
        switch kind {
        case .claude:
            Layout.projectRailClaudeBadgeSize
        case .terminal:
            Layout.projectRailTerminalBadgeSize
        case .dirty:
            Layout.projectRailDirtyBadgeSize
        }
    }

    /// The disc's centre in an avatar of `side` × `side`.
    func centre(inAvatarOf side: CGFloat) -> CGPoint {
        let near = Layout.projectRailBadgeInset
        let far = side - Layout.projectRailBadgeInset
        switch kind {
        case .claude:
            return CGPoint(x: far, y: near)
        case .terminal:
            return CGPoint(x: far, y: far)
        case .dirty:
            return CGPoint(x: near, y: far)
        }
    }

    /// The disc plus its ring: the circle cut out of the avatar.
    func cutout(inAvatarOf side: CGFloat) -> CGRect {
        let centre = centre(inAvatarOf: side)
        let radius = diameter / 2 + Layout.projectRailBadgeRingWidth
        return CGRect(x: centre.x - radius, y: centre.y - radius, width: 2 * radius, height: 2 * radius)
    }
}
