import AppKit
@testable import Kite
import Testing

/// Opt-in visual evidence (`KITE_SNAPSHOT_DIR`), files `popup-min-<card>-<size>-dark.png`: Search Everywhere (All),
/// Go to File (the Files tab) and Recent Files in the real project window at the minimum window size, Medium and
/// Extra Large, each with more rows than fit (step 31 fix round 1, F1 and F2).
@MainActor
@Suite(.tags(.rendering), .runsRendering)
struct PopupMinimumWindowSnapshotTests {
    /// One appearance per test, so the size is the only variant axis: both sizes are kept in the reduced matrix.
    nonisolated static let sizes: [UITextSize] = [.medium, .extraLarge]

    @Test(
        .enabled(if: SnapshotRenderer.isEnabled), arguments: PopupCardWindow.Card.allCases,
        RenderMatrix(suite: PopupMinimumWindowSnapshotTests.self).sizes(PopupMinimumWindowSnapshotTests.sizes)
    )
    func everyListCardAtTheMinimumWindow(card: PopupCardWindow.Card, size: UITextSize) async throws {
        let directory = try #require(try SnapshotRenderer.outputDirectory())
        let hosted = try await PopupCardWindow.make(card, textSize: size)
        #expect(await hosted.field() != nil)
        try await SnapshotRenderer.render(
            hosted.window, name: "popup-min-\(card.rawValue)-\(size.rawValue)", appearance: "dark", in: directory
        )
        await hosted.close()
    }

    /// Search Everywhere with its editor tabs behind it, in light (step 37 items 4 to 6 need both appearances).
    @Test(
        .enabled(if: SnapshotRenderer.isEnabled),
        arguments: RenderMatrix(suite: PopupMinimumWindowSnapshotTests.self)
            .sizes(PopupMinimumWindowSnapshotTests.sizes)
    )
    func searchEverywhereAtTheMinimumWindowInLight(size: UITextSize) async throws {
        let directory = try #require(try SnapshotRenderer.outputDirectory())
        let hosted = try await PopupCardWindow.make(.se, textSize: size, appearance: .aqua)
        #expect(await hosted.field() != nil)
        try await SnapshotRenderer.render(
            hosted.window, name: "popup-min-se-\(size.rawValue)", appearance: "light", in: directory
        )
        await hosted.close()
    }
}
