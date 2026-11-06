import AppKit
@testable import Kite
import Testing

/// Opt-in visual evidence (`KITE_SNAPSHOT_DIR`), files `popup-min-<card>-<size>-dark.png`: Search Everywhere (All),
/// Go to File (the Files tab) and Recent Files in the real project window at the minimum window size, Medium and
/// Extra Large, each with more rows than fit (step 31 fix round 1, F1 and F2).
@MainActor
struct PopupMinimumWindowSnapshotTests {
    @Test(
        .enabled(if: SnapshotRenderer.isEnabled), arguments: PopupCardWindow.Card.allCases,
        [UITextSize.medium, .extraLarge]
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
}
