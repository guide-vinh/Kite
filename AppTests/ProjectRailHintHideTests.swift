import AppKit
@testable import Kite
import Observation
import SwiftUI
import Testing

/// Review A m1: a rail tile's hint closes when the tile's view is hidden by an ancestor, as a keyboard project switch
/// hides the project's whole hosting view (a hidden tile gets no hover exit), and the tile is told so it forgets the
/// hover. Here the window's hosting view is hidden, as `ProjectSlotHost` hides a project's.
@MainActor
@Suite(.serialized)
struct ProjectRailHintHideTests {
    /// The tile's hint state (shown after the rest delay, as in the app) and the anchor's `onHide` calls.
    @MainActor
    @Observable
    final class Tile {
        var showsHint = false
        @ObservationIgnored var hides = 0
    }

    /// A tile with its hint anchor.
    private struct TileView: View {
        let tile: Tile

        var body: some View {
            ProjectRailHintAnchor(
                isPresented: tile.showsHint, gap: ProjectRailHintHideTests.gap,
                content: AnyView(Text(verbatim: "harbor"))
            ) { tile.hides += 1 }
                .frame(width: ProjectRailHintHideTests.tile, height: ProjectRailHintHideTests.tile)
        }
    }

    private static let size = NSSize(width: 240, height: 160)
    fileprivate static let gap: CGFloat = 4
    fileprivate static let tile: CGFloat = 40

    private var hints: [NSWindow] {
        NSApp.windows.filter { $0.isVisible && $0.identifier == ProjectRailHintPresenter.panelIdentifier }
    }

    @Test func aShownHintClosesWhenItsTileIsHidden() async throws {
        let tile = Tile()
        let window = HostingWindowFactory.makeWindow(with: TileView(tile: tile), size: Self.size)
        window.orderFront(nil)
        // The tile is in the window, as after the delay (review C m9: a wait on it, not a fixed time).
        #expect(await Poll.until {
            TopRowHarness.firstView(of: ProjectRailHintAnchorView.self, in: window) != nil
        }, "the tile's hint anchor is in the window")
        tile.showsHint = true
        #expect(await Poll.until { !hints.isEmpty }, "the hint shows")
        let host = try #require(window.contentView)

        host.isHidden = true
        #expect(hints.isEmpty, "gone at once with its tile")
        #expect(await Poll.until { tile.hides == 1 }, "the tile was told")
        host.isHidden = false
        window.close()
    }
}
