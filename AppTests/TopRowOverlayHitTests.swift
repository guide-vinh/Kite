import AppKit
@testable import Kite
import SwiftUI
import Testing

/// The window-drag view in the editor tab strip takes clicks only where it is the frontmost view: a control layered
/// over the strip's empty space (as a Quick Open field would be) gets the click there, through the window's real hit
/// test (frame view, title-bar area included); without the overlay the same point hits the drag view.
@MainActor
struct TopRowOverlayHitTests {
    private static let overlaySize = CGSize(width: 80, height: 24)
    /// Trailing inset of the overlay: clear of the Info button, well right of the single tab.
    private static let overlayTrailingInset: CGFloat = 200
    private static let overlayTopInset: CGFloat = 8

    /// The overlay's center in window coordinates.
    private static func overlayCenter(in window: NSWindow) -> NSPoint {
        NSPoint(
            x: window.frame.width - overlayTrailingInset - overlaySize.width / 2,
            y: window.frame.height - overlayTopInset - overlaySize.height / 2
        )
    }

    /// `content` placed at the overlay's frame, from the window's top edge (title-bar area included).
    private static func overlay(_ content: some View) -> AnyView {
        AnyView(
            content
                .frame(width: overlaySize.width, height: overlaySize.height)
                .padding(.trailing, overlayTrailingInset)
                .padding(.top, overlayTopInset)
                .ignoresSafeArea()
        )
    }

    @Test func withoutAnOverlayThePointHitsTheDragView() async throws {
        let harness = try await TopRowHarness.make(opensFile: true)
        let point = Self.overlayCenter(in: harness.window)
        let drag = try #require(harness.dragViews().first)
        #expect(drag.frame.contains(point)) // The point is empty strip space.
        #expect(harness.hit(at: point) === drag.view)
        await harness.close()
    }

    @Test func anAppKitOverlayOverTheStripGetsTheClick() async throws {
        let probe = NSView()
        let harness = try await TopRowHarness.make(opensFile: true, overlay: Self.overlay(OverlayProbe(view: probe)))
        let point = Self.overlayCenter(in: harness.window)
        let drag = try #require(harness.dragViews().first)
        #expect(drag.frame.contains(point))
        #expect(probe.convert(probe.bounds, to: nil).contains(point))
        #expect(harness.hit(at: point) === probe)
        await harness.close()
    }

    @Test func aSwiftUIButtonOverTheStripGetsTheClick() async throws {
        let anchor = NSView() // Under the button, only to locate it.
        let button = Button {} label: {
            Color.clear.contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .background(OverlayProbe(view: anchor))
        let harness = try await TopRowHarness.make(opensFile: true, overlay: Self.overlay(button))
        let point = Self.overlayCenter(in: harness.window)
        #expect(anchor.convert(anchor.bounds, to: nil).contains(point))
        let hit = harness.hit(at: point)
        // SwiftUI controls are hit as their hosting view, which then runs the button.
        #expect(hit === harness.window.contentView)
        #expect(!(hit is WindowDragView))
        await harness.close()
    }
}
