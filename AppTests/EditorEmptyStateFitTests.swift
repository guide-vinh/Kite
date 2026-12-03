import AppKit
import CoreKit
@testable import Kite
import Testing

/// "No file open" in the real workspace at the minimum window (brief 31 F12): the split's sizes stay as they are, so
/// the state fits the panel or drops its lower parts, whether the window starts there or is resized down to it.
/// Overflow pins the stack to the panel's top (`EmptyStateWindow.inkGaps`), so a blank row on both sides means nothing
/// is cut, not even what lies wholly below the panel's edge.
@MainActor
@Suite(.tags(.rendering), .runsRendering)
struct EditorEmptyStateFitTests {
    private nonisolated static let sizes: [UITextSize] = [.small, .medium, .large, .extraLarge]

    private func expectInsidePanel(_ hosted: EmptyStateWindow, _ context: String) throws {
        let gaps = try #require(hosted.inkGaps(), "nothing drawn: \(context)")
        #expect(gaps.top > 0, "against the tab strip's line: \(context), \(gaps)")
        #expect(gaps.bottom > 0, "cut at the panel's bottom: \(context), \(gaps)")
        #expect(gaps.left > 0, "cut at the panel's side: \(context), \(gaps)")
        #expect(gaps.right > 0, "cut at the panel's side: \(context), \(gaps)")
    }

    @Test(arguments: sizes)
    func fitsWhenTheWindowStartsAtItsMinimum(textSize: UITextSize) async throws {
        let hosted = try await EmptyStateWindow.make(textSize: textSize, appearance: .aqua) { rail in
            EmptyStateWindow.minimumSize(textSize, rail: rail)
        }
        try await hosted.settle()
        try expectInsidePanel(hosted, "started, \(textSize)")
        await hosted.close()
    }

    @Test(arguments: sizes)
    func fitsWhenTheWindowIsResizedDownToItsMinimum(textSize: UITextSize) async throws {
        let hosted = try await EmptyStateWindow.make(textSize: textSize, appearance: .aqua) { _ in
            SnapshotRenderer.windowSize
        }
        try await hosted.settle()
        try await hosted.resize(to: EmptyStateWindow.minimumSize(textSize, rail: hosted.rail))
        try expectInsidePanel(hosted, "resized, \(textSize)")
        await hosted.close()
    }

    /// An error banner takes the top of the body too: the bottom edge is what can still be cut. (The banner is ink of
    /// its own, so the top gap says nothing here.)
    @Test(arguments: sizes)
    func fitsUnderAnErrorBanner(textSize: UITextSize) async throws {
        let hosted = try await EmptyStateWindow.make(textSize: textSize, appearance: .aqua) { rail in
            EmptyStateWindow.minimumSize(textSize, rail: rail)
        }
        hosted.workspace.errors.report(SnapshotProject.watchFailure)
        try await hosted.settle()
        let gaps = try #require(hosted.inkGaps())
        #expect(gaps.bottom > 0, "cut at the panel's bottom under a banner: \(textSize), \(gaps)")
        await hosted.close()
    }

    /// The default window keeps the whole state: the side padding and the stack's gaps leave blank on every side.
    @Test(arguments: sizes)
    func theDefaultWindowFits(textSize: UITextSize) async throws {
        let hosted = try await EmptyStateWindow.make(textSize: textSize, appearance: .aqua) { _ in
            SnapshotRenderer.windowSize
        }
        try await hosted.settle()
        try expectInsidePanel(hosted, "default, \(textSize)")
        await hosted.close()
    }
}
