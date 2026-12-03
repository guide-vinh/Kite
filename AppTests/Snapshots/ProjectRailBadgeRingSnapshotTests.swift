import AppKit
import CoreKit
@testable import Kite
import SwiftUI
import Testing

/// Opt-in visual evidence (`KITE_SNAPSHOT_DIR`) for the badges without cut-outs (ADR 2026-12-02
/// rail-badges-without-cut-outs): files `railbadge-<collapsed|expanded>-<size>-<light|dark>`. The PO's mix: the
/// current tile with an opaque icon and three badges, a transparent icon on its plate with the agent mark and the
/// terminal dot, an initials tile with the agent mark and two dots, a dark transparent glyph, plain initials. Collapsed
/// at Medium dark (the PO's setup) and Small light; expanded at Medium dark.
@MainActor
@Suite(.tags(.rendering), .runsRendering)
struct ProjectRailBadgeRingSnapshotTests {
    private static let baseHeight: CGFloat = 460
    private static let collapsedCells: [(UITextSize, NSAppearance.Name, String)] = [
        (.medium, .darkAqua, "dark"), (.small, .aqua, "light"),
    ]

    @Test(.enabled(if: SnapshotRenderer.isEnabled)) func railMix() async throws {
        let directory = try #require(try SnapshotRenderer.outputDirectory())
        let icons = await ProjectIconRenderFixture.store()
        let cells = Self.collapsedCells.map { ($0.0, $0.1, $0.2, false) } + [(.medium, .darkAqua, "dark", true)]
        for (size, appearance, appearanceName, expanded) in cells {
            let fixture = await ProjectRailFixture.badgeMix(expanded: expanded)
            let window = Self.window(fixture: fixture, size: size, appearance: appearance, icons: icons)
            try await SnapshotRenderer.render(
                window, name: "railbadge-\(expanded ? "expanded" : "collapsed")-\(size.rawValue)",
                appearance: appearanceName, in: directory
            )
            window.close()
            fixture.stop()
        }
    }

    private static func window(
        fixture: ProjectRailFixture, size: UITextSize, appearance: NSAppearance.Name, icons: ProjectIconStore
    ) -> NSWindow {
        let scale = size.scale
        let palette = Palette(theme: .kiteSky)
        let railWidth = fixture.rail.railWidth(at: scale)
        let width = max(railWidth, Layout.trafficLightsTrailingEdge + Layout.trafficLightsLeadingEdge)
        let rail = ProjectRailView(viewModel: fixture.rail, current: SnapshotProject.root, errors: nil)
            .frame(width: railWidth)
            .frame(width: width, alignment: .leading)
            .background(palette.shellBackground)
            .environment(\.palette, palette)
            .environment(\.uiScale, scale)
            .environment(\.projectIcons, icons)
        let frame = NSSize(width: width, height: (baseHeight * scale.factor).rounded())
        return SnapshotRenderer.window(with: rail, appearance: appearance, size: frame)
    }
}
