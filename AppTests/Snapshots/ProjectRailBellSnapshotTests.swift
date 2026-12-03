import AppKit
import CoreKit
@testable import Kite
import SwiftUI
import Testing

/// Opt-in visual evidence (`KITE_SNAPSHOT_DIR`, files
/// `rail-bell-<collapsed|expanded>-<medium|extraLarge>-<light|dark>`) for brief 42 Peer 4: the rail's bell badge
/// (top-left accent dot) on a tile with all four badges (the current project), on one with changes and a running
/// terminal beside it (maple-web), alone (SwiftTerm), next to tiles without it.
@MainActor
@Suite(.tags(.rendering), .runsRendering)
struct ProjectRailBellSnapshotTests {
    private static let sizes: [UITextSize] = [.medium, .extraLarge]
    /// The tiles that rang: the current one (Claude, changes), maple-web (changes, terminal), SwiftTerm (clean).
    private static let ringing = [SnapshotProject.root, ProjectRailFixture.others[0], ProjectRailFixture.others[1]]
    /// Tall enough for the six tiles, the header and the footer at Medium without scrolling (grows with the scale).
    private static let baseHeight: CGFloat = 460

    private static func fixture(expanded: Bool) async -> ProjectRailFixture {
        let settings = FakeSettingsStore()
        settings.set(expanded, for: AppSettings.projectRailIsExpanded)
        let fixture = ProjectRailFixture(settings: settings)
        for url in ringing {
            let snapshot = fixture.source.railSnapshot(for: url)
            fixture.source.snapshots[url] = ProjectRailSnapshot(
                head: snapshot?.head, changedFileCount: snapshot?.changedFileCount ?? 0, hasBellMark: true
            )
        }
        await fixture.pollOnce()
        return fixture
    }

    @Test(.enabled(if: SnapshotRenderer.isEnabled)) func railBellBadge() async throws {
        let directory = try #require(try SnapshotRenderer.outputDirectory())
        let palette = Palette(theme: .kiteSky)
        for (name, expanded) in [("collapsed", false), ("expanded", true)] {
            let fixture = await Self.fixture(expanded: expanded)
            #expect(fixture.rail.items.filter(\.hasBellMark).count == Self.ringing.count)
            for size in RenderMatrix(suite: Self.self).sizes(Self.sizes) {
                let scale = size.scale
                let rail = ProjectRailView(viewModel: fixture.rail, current: SnapshotProject.root, errors: nil)
                    .frame(width: fixture.rail.railWidth(at: scale))
                    .background(palette.shellBackground)
                    .environment(\.palette, palette)
                    .environment(\.uiScale, scale)
                let windowSize = NSSize(
                    width: fixture.rail.railWidth(at: scale), height: (Self.baseHeight * scale.factor).rounded()
                )
                let matrix = RenderMatrix(suite: Self.self).with(size: size, in: Self.sizes)
                for (appearanceName, appearance) in matrix.appearances() {
                    let window = SnapshotRenderer.window(with: rail, appearance: appearance, size: windowSize)
                    try await SnapshotRenderer.render(
                        window, name: "rail-bell-\(name)-\(size.rawValue)", appearance: appearanceName, in: directory
                    )
                    window.close()
                }
            }
            fixture.stop()
        }
    }
}
