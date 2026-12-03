import AppKit
import CoreKit
@testable import Kite
import Testing

/// Step 37 item 2: while the discard or the amend card is open, the editor's "No file open" content is hidden, read
/// from the panel's own pixels in the real window (the cards and the scrim are drawn outside that panel). The panel
/// stays, and the content returns in the same place when the card closes.
@MainActor
@Suite(.tags(.rendering), .runsRendering, .serialized)
struct EditorEmptyStateCardTests {
    enum Card: CaseIterable, Sendable {
        case discard, amend
    }

    private func hosted() async throws -> EmptyStateWindow {
        let hosted = try await EmptyStateWindow.make(
            textSize: .medium, appearance: .aqua, gitStatus: GitChangesSample.all
        ) { _ in SnapshotRenderer.windowSize }
        await hosted.project.fixture.diff.setResult(.success(.diff(GitChangesSample.diff)))
        let workspace = hosted.workspace
        #expect(await Poll.until { workspace.changes.presentation != nil && workspace.commit.isAvailable })
        try await hosted.settle()
        return hosted
    }

    private func open(_ card: Card, in hosted: EmptyStateWindow) async throws {
        let workspace = hosted.workspace
        switch card {
        case .discard:
            let rows = workspace.changes.presentation?.rows(in: .unstaged) ?? []
            workspace.changes.requestDiscard(Array(rows.prefix(1)))
            await workspace.changes.waitUntilCountsLoad()
            #expect(workspace.changes.discardRequest != nil)
        case .amend:
            workspace.commit.toggleAmend()
            #expect(await Poll.until { workspace.commit.amendCard != nil })
        }
        try await hosted.settle()
    }

    private func close(_ card: Card, in hosted: EmptyStateWindow) async throws {
        switch card {
        case .discard: hosted.workspace.changes.cancelDiscard()
        case .amend: hosted.workspace.commit.cancelAmend()
        }
        try await hosted.settle()
    }

    @Test func theContentShowsWithNoCard() async throws {
        let hosted = try await hosted()
        #expect(hosted.workspace.editorTabs.activeTab == nil)
        #expect(hosted.inkGaps() != nil, "no card, so the empty state is drawn")
        await hosted.close()
    }

    /// The waits are on what the test proves, not on time (POL1, runner flake): the content is gone once the card is
    /// up, and back where it was once the card is dismissed and its fade-in (`Motion.popupDismiss`) has drawn it whole.
    @Test(arguments: Card.allCases)
    func theContentHidesUnderTheCardAndReturnsInPlace(card: Card) async throws {
        let hosted = try await hosted()
        let workspace = hosted.workspace
        let shown = try #require(hosted.inkGaps(), "nothing drawn before the card: \(card)")
        try await open(card, in: hosted)
        #expect(workspace.hidesEditorEmptyState, "the \(card) card is not up")
        #expect(await Poll.until { hosted.inkGaps() == nil }, "the empty state is still drawn under the \(card) card")
        try await close(card, in: hosted)
        #expect(!workspace.hidesEditorEmptyState, "the \(card) card is still up")
        let returned = await Poll.until { hosted.inkGaps().map { Self.sameGaps($0, shown) } ?? false }
        let last = hosted.inkGaps()
        #expect(returned, "not back in place after the \(card) card: \(String(describing: last)), \(shown)")
        await hosted.close()
    }

    private static func sameGaps(_ first: NSEdgeInsets, _ second: NSEdgeInsets) -> Bool {
        first.top == second.top && first.bottom == second.bottom && first.left == second.left
            && first.right == second.right
    }
}
