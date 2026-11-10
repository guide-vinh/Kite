import CoreKit
import Foundation
@testable import Kite
import SwiftUI
import Testing

/// The rail badges' geometry (spec §1, brief 28 fix round 3): which badges show, where they sit, their rings cut out
/// of the avatar, and the active bar kept clear.
struct ProjectRailBadgeTests {
    private static let side = Layout.projectRailAvatarSize.base
    /// The avatar's left edge in the 52 pt tile (centred).
    private static let avatarX = (Layout.projectRailWidth.base - Layout.projectRailAvatarSize.base) / 2

    private func item(
        changes: Int, terminal: Bool, claude: ProjectClaudeActivity, bell: Bool = false
    ) -> ProjectRailItem {
        ProjectRailItem(
            url: URL(filePath: "/projects/kite", directoryHint: .isDirectory),
            snapshot: ProjectRailSnapshot(branch: "main", changedFileCount: changes, hasBellMark: bell),
            terminal: ProjectTerminalStatus(isTerminalRunning: terminal, claude: claude)
        )
    }

    @Test func badgesFollowTheItemsStatus() {
        let all = ProjectRailBadge.badges(for: item(changes: 3, terminal: true, claude: .running))
        #expect(all.map(\.kind) == [.claude, .terminal, .dirty])
        #expect(ProjectRailBadge.badges(for: item(changes: 0, terminal: false, claude: .none)).isEmpty)
        #expect(ProjectRailBadge.badges(for: item(changes: 1, terminal: false, claude: .none)).map(\.kind) == [.dirty])
    }

    /// The bell badge (brief 42 Peer 4): shown with the others, alone, and top-left at 8 pt, scaled at Extra Large.
    @Test func bellBadgeFollowsTheMarkAndSitsTopLeft() {
        let all = ProjectRailBadge.badges(for: item(changes: 3, terminal: true, claude: .running, bell: true))
        #expect(all.map(\.kind) == [.claude, .terminal, .dirty, .bell])
        #expect(ProjectRailBadge.badges(for: item(changes: 0, terminal: false, claude: .none, bell: true))
            .map(\.kind) == [.bell])
        let bell = ProjectRailBadge(kind: .bell)
        #expect(bell.diameter(at: .medium) == 8)
        #expect(bell.centre(inAvatarOf: 32, scale: .medium) == CGPoint(x: 2, y: 2))
        let extraLarge = UITextSize.extraLarge.scale
        #expect(bell.diameter(at: extraLarge) > bell.diameter(at: .medium))
        let side = extraLarge.length(Layout.projectRailAvatarSize)
        let cutouts = all.map { $0.cutout(inAvatarOf: side, scale: extraLarge) }
        for (index, cutout) in cutouts.enumerated() {
            for other in cutouts.dropFirst(index + 1) {
                #expect(!cutout.intersects(other), "badges overlap at Extra Large")
            }
        }
    }

    @Test func sizesAndCornersMatchTheSpec() {
        let claude = ProjectRailBadge(kind: .claude)
        let terminal = ProjectRailBadge(kind: .terminal)
        let dirty = ProjectRailBadge(kind: .dirty)
        #expect([claude.diameter(at: .medium), terminal.diameter(at: .medium), dirty.diameter(at: .medium)] == [
            14,
            9,
            8,
        ])
        #expect(claude.centre(inAvatarOf: 32, scale: .medium) == CGPoint(x: 30, y: 2)) // Top-right.
        #expect(terminal.centre(inAvatarOf: 32, scale: .medium) == CGPoint(x: 30, y: 30)) // Bottom-right.
        #expect(dirty.centre(inAvatarOf: 32, scale: .medium) == CGPoint(x: 2, y: 30)) // Bottom-left.
    }

    @Test func cutoutIsTheDiscPlusATwoPointRing() {
        for kind in ProjectRailBadge.Kind.allCases {
            let badge = ProjectRailBadge(kind: kind)
            let cutout = badge.cutout(inAvatarOf: Self.side, scale: .medium)
            #expect(cutout.width == badge.diameter(at: .medium) + 4)
            #expect(cutout.height == cutout.width)
            #expect(CGPoint(x: cutout.midX, y: cutout.midY) == badge.centre(inAvatarOf: Self.side, scale: .medium))
        }
    }

    /// The avatar has holes where the badges sit, so the ring shows whatever is behind the tile.
    @Test func avatarShapeIsCutOutUnderEveryBadge() {
        let badges = ProjectRail.allBadges
        let rect = CGRect(x: 0, y: 0, width: Self.side, height: Self.side)
        let path = ProjectRailAvatarShape(cutouts: badges.map { $0.cutout(inAvatarOf: Self.side, scale: .medium) })
            .path(in: rect)
        #expect(path.contains(CGPoint(x: rect.midX, y: rect.midY)))
        for badge in badges {
            let centre = badge.centre(inAvatarOf: Self.side, scale: .medium)
            let towardsAvatar: CGFloat = badge.kind == .claude ? 1 : -1 // Vertically, into the avatar.
            let ringPoint = CGPoint(x: centre.x, y: centre.y + towardsAvatar * (badge.diameter(at: .medium) / 2 + 1))
            #expect(!path.contains(centre), "\(badge.kind)")
            #expect(!path.contains(ringPoint), "\(badge.kind) ring")
        }
        let underClaudeRing = CGPoint(x: 26, y: 6) // Inside the avatar's rounded corner and the Claude ring.
        #expect(ProjectRailAvatarShape().path(in: rect).contains(underClaudeRing))
        #expect(!path.contains(underClaudeRing))
    }

    /// On the active tile no badge (ring included) touches the 3 × 20 accent bar, and none is clipped by the rail.
    @Test func badgesKeepClearOfTheActiveBarAndInsideTheRail() {
        for badge in ProjectRail.allBadges {
            let cutout = badge.cutout(inAvatarOf: Self.side, scale: .medium).offsetBy(dx: Self.avatarX, dy: 0)
            #expect(cutout.minX > Layout.projectRailActiveBarSize.width, "\(badge.kind)")
            #expect(cutout.maxX <= Layout.projectRailWidth.base, "\(badge.kind)")
        }
    }
}

/// Every badge kind, for the geometry tests.
private enum ProjectRail {
    static let allBadges = ProjectRailBadge.Kind.allCases.map { ProjectRailBadge(kind: $0) }
}
