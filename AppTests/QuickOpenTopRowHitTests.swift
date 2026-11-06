import AppKit
@testable import Kite
import Testing

/// Quick Open (step 19) over the title-bar row (the sidebar's title row and the editor tab strip, brief 21), through
/// the window's real hit test (frame view, title-bar area included). The card starts below the row; its scrim
/// (`QuickOpenScrimView`) covers the whole window content, the row included, so the scrim — not a tab, the
/// window-drag view or the sidebar — gets clicks there, while the traffic lights, outside the content view, keep
/// theirs (brief 23).
@MainActor
struct QuickOpenTopRowHitTests {
    private static func presentedHarness() async throws -> TopRowHarness {
        let harness = try await TopRowHarness.make(opensFile: true)
        try await harness.presentQuickOpen()
        return harness
    }

    private static func field(in window: NSWindow) -> FocusOnAppearTextField? {
        TopRowHarness.firstView(of: FocusOnAppearTextField.self, in: window)
    }

    /// In the row (over the sidebar's title row, the tab and empty strip space) and just below it, the window's hit
    /// test returns the scrim view itself: not the sidebar's hosting view, a tab, or `WindowDragView`, and a view that
    /// does not let a mouse-down move the window.
    @Test func theOverlayIsHitOverTheTabAndTheEmptyStripSpace() async throws {
        let harness = try await Self.presentedHarness()
        let window = harness.window
        let geometry = try #require(TitlebarGeometry(window: window))
        let scrim = try #require(harness.quickOpenScrim())
        let editor = try harness.editorFrame()
        let drag = try #require(harness.dragViews().first)
        let points = try [
            harness.topRowPoint(x: (geometry.leadingInset + editor.minX) / 2), // Over the sidebar's title row.
            harness.topRowPoint(x: editor.minX + Layout.editorTabMinWidth.base / 2), // Over the tab.
            harness.topRowPoint(x: drag.frame.midX), // Over empty strip space.
        ]
        // Just below the row, over the editor, the scrim is hit the same way.
        let belowRow = try NSPoint(x: drag.frame.midX, y: harness.topRowPoint(x: 0).y - drag.frame.height)
        for point in points + [belowRow] {
            let hit = harness.hit(at: point)
            #expect(hit === scrim, "\(point): \(String(describing: hit))")
            #expect(!(hit is WindowDragView))
            #expect(hit?.mouseDownCanMoveWindow == false)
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
        let cardTop = fieldFrame.midY + Layout.quickOpenFieldHeight.base / 2
        let rowBottom = window.frame.height - geometry.rowHeight
        #expect(abs(rowBottom - cardTop - Layout.quickOpenTopInset) <= Layout.hairlineWidth)
        let topPoint = NSPoint(x: fieldFrame.midX, y: cardTop - Layout.hairlineWidth)
        #expect(harness.hit(at: topPoint) === window.contentView) // The card's SwiftUI background.
        let fieldHit = try #require(harness.hit(at: NSPoint(x: fieldFrame.midX, y: fieldFrame.midY)))
        #expect(fieldHit === field || fieldHit.isDescendant(of: field))
        await harness.close()
    }

    /// The traffic lights live in the title-bar container, outside the content view the scrim covers: with Quick Open
    /// shown, the window's hit test at each button's centre still returns that button (or a view inside it).
    @Test func trafficLightsAreHitWhileQuickOpenIsShown() async throws {
        let harness = try await Self.presentedHarness()
        let window = harness.window
        #expect(harness.quickOpenScrim() != nil)
        for type in [NSWindow.ButtonType.closeButton, .miniaturizeButton, .zoomButton] {
            let button = try #require(window.standardWindowButton(type))
            let frame = button.convert(button.bounds, to: nil)
            let hit = try #require(harness.hit(at: NSPoint(x: frame.midX, y: frame.midY)))
            #expect(hit === button || hit.isDescendant(of: button), "\(type.rawValue): \(hit)")
        }
        await harness.close()
    }
}
