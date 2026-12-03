import AppKit
@testable import Kite
import Testing

/// Opt-in visual evidence (`KITE_SNAPSHOT_DIR`), brief 29B merge fix: every card of `BranchMinimumWindow` in the real
/// project window at the minimum size. Kite Sky, light and dark, Medium and Extra Large, the sidebar shown; files
/// `min-<shot>-<size>-<light|dark>.png`, and `min-hidden-…` with the sidebar hidden.
@MainActor
@Suite(.tags(.rendering), .runsRendering)
struct BranchMinimumWindowSnapshotTests {
    nonisolated static let sizes: [UITextSize] = [.medium, .extraLarge]

    @Test(
        .enabled(if: SnapshotRenderer.isEnabled), arguments: BranchMinimumWindow.Shot.allCases,
        RenderMatrix(suite: BranchMinimumWindowSnapshotTests.self).sizes(BranchMinimumWindowSnapshotTests.sizes)
    )
    func everyCard(shot: BranchMinimumWindow.Shot, size: UITextSize) async throws {
        let directory = try #require(try SnapshotRenderer.outputDirectory())
        let matrix = RenderMatrix(suite: Self.self).with(size: size, in: Self.sizes)
        for (name, appearance) in matrix.appearances() {
            for sidebarShown in [true, false] {
                let hosted = try #require(await BranchMinimumWindow.make(
                    shot, size: size, sidebarShown: sidebarShown, appearance: appearance
                ))
                let prefix = sidebarShown ? "min" : "min-hidden"
                try await SnapshotRenderer.render(
                    hosted.window.window, name: "\(prefix)-\(shot.rawValue)-\(size.rawValue)", appearance: name,
                    in: directory
                )
                await hosted.close()
            }
        }
    }
}
