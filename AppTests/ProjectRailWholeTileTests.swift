import AppKit
@testable import Kite
import SwiftUI
import Testing

/// RAILBADGE (PO 2026-12-02: "the icons now look badly cut"; ADR 2026-12-02 rail-badges-without-cut-outs): a collapsed
/// tile is drawn whole. Around every badge, just outside its ring, the avatar shows its own fill (no hole cut for the
/// badge), and on the current tile the plate ends at its rounded square (no bump under a badge: the same colour just
/// outside the plate at a corner with a badge as at the mirrored corner without one). Measured on a capture at every
/// text size, light and dark; the badges' place inside the rail and out of the gaps is `ProjectRailCentringTests`.
@MainActor
@Suite(.tags(.rendering), .runsRendering, .serialized)
struct ProjectRailWholeTileTests {
    /// The badge mix's tiles with badges: the current tile, maple-web and SwiftTerm (agent mark and two dots), dotfiles
    /// (one dot). No icon store: every avatar shows its initials on its plain fill.
    private static let badgedTiles = [0, 1, 2, 5]
    /// How far outside a badge's ring the avatar is sampled (clear of the ring's anti-aliased edge).
    private static let avatarProbeDistance: CGFloat = 0.75
    /// How far outside a badge's ring the space beyond the plate is sampled.
    private static let plateProbeDistance: CGFloat = 0.5
    /// Directions around a badge, in degrees.
    private static let angleStep = 15
    /// The share of the avatar around its centre that the initials may cover (not sampled).
    private static let initialsShare = CGSize(width: 0.6, height: 0.5)
    /// The least avatar points a tile must have been judged on.
    private static let minimumProbes = 6

    @Test(arguments: UITextSize.allCases)
    func tilesAreWholeUnderTheirBadges(size: UITextSize) async throws {
        let fixture = await ProjectRailFixture.badgeMix()
        defer { fixture.stop() }
        for (appearance, name) in [(NSAppearance.Name.aqua, "light"), (.darkAqua, "dark")] {
            let rail = try await ProjectRailCentringTests.RailCapture.make(
                rail: fixture.rail, size: size, appearance: appearance
            )
            for index in Self.badgedTiles {
                let item = fixture.rail.items[index]
                try checkAvatar(item, tile: index, in: rail, label: "\(size) \(name) tile \(index)")
            }
            try checkPlate(fixture.rail.items[0], in: rail, label: "\(size) \(name) current tile")
        }
    }

    /// Every probe just outside a badge's ring, inside the avatar and off the initials, shows the avatar's fill.
    private func checkAvatar(
        _ item: ProjectRailItem, tile: Int, in rail: ProjectRailCentringTests.RailCapture, label: String
    ) throws {
        let avatar = avatarRect(tile: tile, in: rail)
        let fill = try #require(color(at: CGPoint(x: avatar.minX + avatar.width * 0.12, y: avatar.midY), in: rail))
        let footprints = footprints(of: item, on: avatar, in: rail)
        let inside = RoundedRectangle(cornerRadius: Layout.Radius.avatar - 1, style: .continuous)
            .path(in: avatar.insetBy(dx: 1, dy: 1))
        let initials = avatar.insetBy(
            dx: avatar.width * (1 - Self.initialsShare.width) / 2,
            dy: avatar.height * (1 - Self.initialsShare.height) / 2
        )
        var probes = 0
        for footprint in footprints {
            for point in ring(around: footprint, distance: Self.avatarProbeDistance)
                where inside.contains(point) && !initials.contains(point)
                && !footprints.contains(where: { covers($0, point, margin: Self.avatarProbeDistance / 2) })
            {
                probes += 1
                let pixel = try #require(color(at: point, in: rail))
                #expect(CapturePixels.same(pixel, fill), "\(label): no avatar ink at \(point) next to a badge")
            }
        }
        #expect(probes >= Self.minimumProbes, "\(label): only \(probes) probes")
    }

    /// Beyond the current tile's plate, next to its agent mark (top-right), the colour is the one at the mirrored
    /// top-left corner, which has no badge: the plate has no bump under the badge.
    private func checkPlate(
        _ item: ProjectRailItem,
        in rail: ProjectRailCentringTests.RailCapture,
        label: String
    ) throws {
        let avatar = avatarRect(tile: 0, in: rail)
        let agent = try #require(footprints(of: item, on: avatar, in: rail, kinds: [.claude]).first)
        let radius = agent.width / 2 + Self.plateProbeDistance
        let centre = CGPoint(x: agent.midX, y: agent.midY)
        let plateHalf = rail.tileScale.length(Layout.projectRailPlateSize) / 2
        for point in [CGPoint(x: centre.x + radius, y: centre.y), CGPoint(x: centre.x, y: centre.y - radius)] {
            #expect(
                abs(point.x - avatar.midX) > plateHalf || abs(point.y - avatar.midY) > plateHalf,
                "\(label): probe inside the plate"
            )
            let mirrored = CGPoint(x: 2 * avatar.midX - point.x, y: point.y)
            let here = try #require(color(at: point, in: rail))
            let there = try #require(color(at: mirrored, in: rail))
            #expect(CapturePixels.same(here, there), "\(label): the plate bulges under the badge at \(point)")
        }
    }

    /// Tile `tile`'s avatar, in the content's points: centred in the rail column and the tile's row.
    private func avatarRect(tile: Int, in rail: ProjectRailCentringTests.RailCapture) -> CGRect {
        let side = rail.tileScale.length(Layout.projectRailAvatarSize)
        let row = rail.tileBand(tile)
        return CGRect(x: (rail.columnWidth - side) / 2, y: row.midY - side / 2, width: side, height: side)
    }

    private func footprints(
        of item: ProjectRailItem, on avatar: CGRect, in rail: ProjectRailCentringTests.RailCapture,
        kinds: Set<ProjectRailBadge.Kind> = Set(ProjectRailBadge.Kind.allCases)
    ) -> [CGRect] {
        ProjectRailBadge.badges(for: item).filter { kinds.contains($0.kind) }.map {
            $0.footprint(inAvatarOf: avatar.width, scale: rail.tileScale).offsetBy(dx: avatar.minX, dy: avatar.minY)
        }
    }

    /// Whether `point` lies within `margin` of the round `footprint`.
    private func covers(_ footprint: CGRect, _ point: CGPoint, margin: CGFloat) -> Bool {
        hypot(point.x - footprint.midX, point.y - footprint.midY) < footprint.width / 2 + margin
    }

    private func ring(around footprint: CGRect, distance: CGFloat) -> [CGPoint] {
        let radius = footprint.width / 2 + distance
        return stride(from: 0, to: 360, by: Self.angleStep).map { degrees in
            let angle = CGFloat(degrees) * .pi / 180
            return CGPoint(x: footprint.midX + radius * cos(angle), y: footprint.midY + radius * sin(angle))
        }
    }

    private func color(at point: CGPoint, in rail: ProjectRailCentringTests.RailCapture) -> NSColor? {
        let place = CGPoint(x: point.x + rail.contentOrigin.x, y: point.y + rail.contentOrigin.y)
        return CapturePixels.color(in: rail.image, at: place, frameView: rail.frameView)
    }
}
