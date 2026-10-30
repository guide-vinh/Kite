import AppKit
@testable import Kite
import Testing

/// Quick Open (step 19) over the editor tab strip in the top row (brief 21 fix round 2), through the window's real
/// hit test (frame view, title-bar area included). The card starts below the row; its scrim is meant to cover the
/// whole window, the row included, so the overlay — not a tab or the window-drag view — should get clicks there.
///
/// Known issue (report 21, "Fix round 2"): on the merged code the scrim is hit only below the title-bar row. In the
/// row the tab and the drag view are hit while Quick Open is shown. The fix belongs to `QuickOpenOverlay` (step 19),
/// outside this brief; those claims are `withKnownIssue`, so the suite fails once they hold and the marker must then
/// be removed.
@MainActor
struct QuickOpenTopRowHitTests {
    private static func presentedHarness() async throws -> TopRowHarness {
        let harness = try await TopRowHarness.make(opensFile: true)
        harness.workspace.quickOpen.present()
        let window = harness.window
        #expect(await Poll.until { field(in: window) != nil })
        try await Task.sleep(for: SnapshotRenderer.settleTime)
        window.layoutIfNeeded()
        return harness
    }

    private static func field(in window: NSWindow) -> FocusOnAppearTextField? {
        TopRowHarness.firstView(of: FocusOnAppearTextField.self, in: window)
    }

    @Test func theOverlayIsHitOverTheTabAndTheEmptyStripSpace() async throws {
        let harness = try await Self.presentedHarness()
        let window = harness.window
        let editor = try harness.editorFrame()
        let drag = try #require(harness.dragViews().first)
        let points = try [
            harness.topRowPoint(x: editor.minX + Layout.editorTabMinWidth / 2), // Over the tab.
            harness.topRowPoint(x: drag.frame.midX), // Over empty strip space.
        ]
        // Just below the row the scrim is hit (SwiftUI content is hit as the root hosting view), over the editor.
        let belowRow = try NSPoint(x: drag.frame.midX, y: harness.topRowPoint(x: 0).y - drag.frame.height)
        #expect(harness.hit(at: belowRow) === window.contentView)
        withKnownIssue("The scrim does not cover the title-bar row (report 21, fix round 2)") {
            for point in points {
                let hit = harness.hit(at: point)
                #expect(hit === window.contentView, "\(point): \(String(describing: hit))")
                #expect(!(hit is WindowDragView))
            }
        }
        await harness.close()
    }

    /// The card does not reach the row: its top edge lies `Layout.quickOpenTopInset` below the row (window y from
    /// `window height - rowHeight` to `window height` is the row). At the card's highest point and at its field, the
    /// overlay is hit.
    @Test func theCardStartsBelowTheRowAndIsHitAtItsTop() async throws {
        let harness = try await Self.presentedHarness()
        let window = harness.window
        let geometry = try #require(TitlebarGeometry(window: window))
        let field = try #require(Self.field(in: window))
        let fieldFrame = field.convert(field.bounds, to: nil)
        let cardTop = fieldFrame.midY + Layout.quickOpenFieldHeight / 2
        let rowBottom = window.frame.height - geometry.rowHeight
        #expect(abs(rowBottom - cardTop - Layout.quickOpenTopInset) <= Layout.hairlineWidth)
        let topPoint = NSPoint(x: fieldFrame.midX, y: cardTop - Layout.hairlineWidth)
        #expect(harness.hit(at: topPoint) === window.contentView) // The card's SwiftUI background.
        let fieldHit = try #require(harness.hit(at: NSPoint(x: fieldFrame.midX, y: fieldFrame.midY)))
        #expect(fieldHit === field || fieldHit.isDescendant(of: field))
        await harness.close()
    }
}
