import AppKit
@testable import Kite
import Testing

/// The spinner on the button reads as white, like the label (brief 29B r3 fix 1, F1). Checked in pixels: the code said
/// white for the system spinner too, and the render did not.
@MainActor
@Suite(.tags(.rendering), .runsRendering, .serialized)
struct CommitSpinnerTests {
    /// A channel this bright on the accent fill is the spinner's white, not the fill or a dim grey.
    private static let white = 0.9
    /// Pixels the arc covers at the least; its stroke covers far more.
    private static let minimumPixels = 12

    @Test(arguments: [ThemeID.kiteSky, .paper, .fern], [NSAppearance.Name.aqua, .darkAqua])
    func itIsWhite(theme: ThemeID, appearance: NSAppearance.Name) async throws {
        var options = BranchSnapshotWindow.Options(theme: theme, appearance: appearance)
        options.sidebarTab = .changes
        options.status = .success(GitChangesSample.all)
        let probe = CommitControlProbe()
        options.controlProbe = probe
        let hosted = try #require(await BranchSnapshotWindow(options))
        let commit = hosted.workspace.commit
        #expect(await Poll.until { commit.isAvailable })
        await hosted.project.fixture.commit.hold()
        commit.draft = "Subject"
        commit.commit()
        #expect(await Poll.until { commit.isCommitting })
        try await Task.sleep(for: SnapshotRenderer.settleTime)
        let button = try #require(probe.frames[.commitButton])
        #expect(whitePixels(leftOf: button, in: hosted.window) >= Self.minimumPixels)
        await hosted.project.fixture.commit.release()
        await commit.waitUntilIdle()
        await hosted.close()
    }

    /// White pixels in the button's first spinner-wide stretch, past its padding: the label starts after it.
    private func whitePixels(leftOf button: CGRect, in window: NSWindow) -> Int {
        let spinner = CGRect(
            x: button.minX + Layout.emptyStateButtonPadding.base, y: button.minY,
            width: Layout.commitSpinnerSize.base, height: button.height
        )
        return PixelProbe.colors(in: window, rect: spinner)
            .filter { min($0.red, $0.green, $0.blue) >= Self.white }
            .count
    }
}
