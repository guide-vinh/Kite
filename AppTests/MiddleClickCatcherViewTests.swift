import AppKit
import CoreGraphics
@testable import Kite
import Testing

/// Middle-click on an editor tab: the AppKit bridge reports a middle-button click and nothing else, and takes no
/// part in hit testing for other events (left and right clicks reach the SwiftUI tab under it).
@MainActor
struct MiddleClickCatcherViewTests {
    private static let frame = NSRect(x: 0, y: 0, width: 120, height: 30)

    private func mouseEvent(_ type: CGEventType, button: CGMouseButton) throws -> NSEvent {
        let cgEvent = try #require(CGEvent(
            mouseEventSource: nil, mouseType: type, mouseCursorPosition: .zero, mouseButton: button
        ))
        return try #require(NSEvent(cgEvent: cgEvent))
    }

    @Test func middleButtonUpRunsTheAction() throws {
        let view = MiddleClickCatcherView(frame: Self.frame)
        var clicks = 0
        view.onMiddleClick = { clicks += 1 }
        let up = try mouseEvent(.otherMouseUp, button: .center)
        #expect(up.buttonNumber == MiddleClickCatcherView.middleButtonNumber)
        try view.otherMouseDown(with: mouseEvent(.otherMouseDown, button: .center))
        #expect(clicks == 0, "a click completes on mouse up")
        view.otherMouseUp(with: up)
        #expect(clicks == 1)
    }

    @Test(arguments: [CGMouseButton.left, .right])
    func otherButtonsAreNotMiddleClicks(button: CGMouseButton) throws {
        let type: CGEventType = button == .left ? .leftMouseUp : .rightMouseUp
        #expect(try !MiddleClickCatcherView.isMiddleClick(mouseEvent(type, button: button)))
    }

    /// Button 3 or higher (side buttons) arrive as "other mouse" events too, but are not the middle button.
    @Test func sideButtonsDoNotClose() throws {
        let view = MiddleClickCatcherView(frame: Self.frame)
        var clicks = 0
        view.onMiddleClick = { clicks += 1 }
        let side = try #require(CGMouseButton(rawValue: 3))
        try view.otherMouseUp(with: mouseEvent(.otherMouseUp, button: side))
        #expect(clicks == 0)
    }

    /// Outside an "other mouse" event (here: no current event) the view is transparent to hit testing.
    @Test func isTransparentToOtherEvents() {
        let view = MiddleClickCatcherView(frame: Self.frame)
        #expect(view.hitTest(NSPoint(x: 10, y: 10)) == nil)
    }
}
