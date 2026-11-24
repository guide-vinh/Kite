import AppKit
@testable import Kite
import SwiftUI
import Testing

/// Review C, m1: when the window's keyboard moves away from the responder the card opened over (a project switch
/// drops it from inside `ProjectSlotHost.updateNSView`), the presenter hides the card at once but tells its owner
/// (`onDismiss`, which writes SwiftUI state) only after the current update, as `close()` does for a hidden anchor.
/// Before, `onDismiss` ran inside the responder change, so inside another view's update.
@MainActor
@Suite(.serialized)
struct ClickPanelResponderCloseTests {
    private static let size = NSSize(width: 320, height: 200)
    private static let viewSize = NSSize(width: 40, height: 20)
    private static let gap: CGFloat = 4

    @Test func aResponderChangeHidesTheCardNowAndTellsItsOwnerLater() async throws {
        let window = HostingWindowFactory.makeWindow(with: EmptyView(), size: Self.size)
        window.orderFront(nil)
        let content = try #require(window.contentView)
        let opening = FocusableView(frame: NSRect(origin: .zero, size: Self.viewSize))
        let other = FocusableView(frame: NSRect(origin: NSPoint(x: 0, y: Self.viewSize.height), size: Self.viewSize))
        content.addSubview(opening)
        content.addSubview(other)
        #expect(window.makeFirstResponder(opening))
        let presenter = ClickPanelPresenter()
        var dismissals = 0
        presenter.onDismiss = { dismissals += 1 }
        presenter.show(AnyView(Text(verbatim: "Info")), below: opening, gap: Self.gap)
        #expect(presenter.isShown)

        #expect(window.makeFirstResponder(other))
        #expect(!presenter.isShown, "the card is hidden at once")
        #expect(dismissals == 0, "its owner is not told inside the responder change")
        #expect(await Poll.until { dismissals == 1 }, "its owner is told after it, once")
        presenter.hide()
        window.close()
    }
}
