import AppKit
import CoreKit
@testable import Kite
import SwiftUI
import Testing

/// G3-B layout assertion: the sessions board's card, with the fixture's 7 rows (more than fit at Extra Large), stays
/// inside the project window with the popup cards' bottom margin (`Layout.findPopupVerticalWindowMargin`, the margin
/// `PopupGeometry.room` keeps), at each text size, in the render window and in a short one. The card's frame comes
/// from `PopupCardFrameProbe` (window content coordinates, y down from the top).
@MainActor
@Suite(.serialized)
struct SessionsBoardCardLayoutTests {
    /// A window lower than the default: the list must scroll well before its own budget.
    private nonisolated static let shortHeight: CGFloat = 560
    /// The render window (`SnapshotRenderer.windowSize`) and the short one.
    nonisolated static let windowSizes = [
        NSSize(width: Layout.windowDefaultWidth, height: Layout.windowDefaultHeight),
        NSSize(width: Layout.windowDefaultWidth, height: shortHeight),
    ]

    @Test(arguments: [UITextSize.medium, .extraLarge], SessionsBoardCardLayoutTests.windowSizes)
    func theCardKeepsTheBottomMargin(size: UITextSize, windowSize: NSSize) async throws {
        let project = FileManager.default.temporaryDirectory
            .appending(path: "kite-sessions-board-layout-" + UUID().uuidString, directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: project, withIntermediateDirectories: true)
        defer {
            // Best-effort cleanup of the test's own temporary folder; a leftover there harms nothing.
            try? FileManager.default.removeItem(at: project)
        }
        let fixture = WorkspaceFixture()
        let board = SessionsBoardFixture().board
        let probe = PopupCardFrameProbe()
        let workspace = fixture.makeWorkspace(project: project)
        let window = SnapshotRenderer.window(
            with: ProjectWindowContent(viewModel: workspace)
                .appTheme(TextSizeSnapshotTests.theme(size, store: fixture.store))
                .environment(\.sessionsBoard, board)
                .environment(\.popupCardFrameProbe, probe),
            appearance: .aqua, size: windowSize
        )
        workspace.sessionsBoardCard.toggle(rows: board.rows)
        try await Task.sleep(for: SnapshotRenderer.settleTime)
        window.layoutIfNeeded()
        let card = try #require(probe.frame, "the card was placed")
        let content = try #require(window.contentView).frame.height
        let limit = content - Layout.findPopupVerticalWindowMargin
        #expect(card.maxY <= limit + LayoutAuditLimits.textFitTolerance, "card \(card), content \(content)")
        window.close()
        workspace.close()
    }
}
