import AppKit
import CoreKit
@testable import TerminalKit
import Testing

/// The "new output below" pill on the real Kite terminal view (brief KX-05), hosted as `GridMouseHarness` hosts it
/// (first responder of a window never shown; events built with `NSEvent.mouseEvent`, nothing posted to the system):
/// it shows only when output arrives below a scrolled-up view, hides at the bottom by each route, never on the
/// alternate screen; a click goes to the pill (not the grid), returns to live and leaves the focus in the terminal.
/// The SwiftTerm view has no pill.
@MainActor
struct TerminalNewOutputPillTests {
    /// 200 lines, then the view scrolled 40 lines up (past a whole screen: it shows scrollback lines only).
    private static func scrolledUp() throws -> GridMouseHarness {
        let harness = try GridMouseHarness()
        harness.feedLines(200)
        harness.scroll(lines: 40)
        _ = harness.drawnTexts // The display frame: the scroll is flushed (KX-07).
        try #require(!harness.view.viewport.isAtBottom)
        #expect(!harness.view.isNewOutputPillShown, "scrolling alone shows nothing")
        harness.feed("new line\r\n")
        try #require(harness.view.isNewOutputPillShown)
        return harness
    }

    /// The pill's centre in window coordinates.
    private static func pillCentre(_ harness: GridMouseHarness) -> CGPoint {
        let pill = harness.view.newOutputPill
        return pill.convert(CGPoint(x: pill.bounds.midX, y: pill.bounds.midY), to: nil)
    }

    private static func mouse(_ type: NSEvent.EventType, at point: CGPoint, in window: NSWindow) throws -> NSEvent {
        try #require(NSEvent.mouseEvent(
            with: type, location: point, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
            windowNumber: window.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1
        ))
    }

    /// The view the window would hand a click at `point` (its frame view's hit test, as `NSWindow.sendEvent` does).
    private static func hitView(at point: CGPoint, in window: NSWindow) -> NSView? {
        window.contentView?.superview?.hitTest(point)
    }

    @Test func outputAtTheBottomShowsNothing() throws {
        let harness = try GridMouseHarness()
        harness.feedLines(200)
        #expect(!harness.view.isNewOutputPillShown)
        harness.scroll(lines: 10)
        _ = harness.drawnTexts
        #expect(!harness.view.isNewOutputPillShown, "the output came before the scroll")
    }

    @Test func aChangeStillInViewShowsNothing() throws {
        let harness = try GridMouseHarness()
        harness.feedLines(200)
        harness.feed("\u{1B}[H") // Cursor to the top row of the screen.
        harness.scroll(lines: 2)
        _ = harness.drawnTexts
        harness.feed("top") // Row 0 of the screen: drawn in view row 2.
        #expect(!harness.view.isNewOutputPillShown)
        harness.feed("\u{1B}[\(harness.gridRows);1Hbottom") // The last screen row: below the view.
        #expect(harness.view.isNewOutputPillShown)
    }

    @Test func aClickGoesToThePillReturnsToLiveAndKeepsTheFocus() throws {
        let harness = try Self.scrolledUp()
        let pill = harness.view.newOutputPill
        let point = Self.pillCentre(harness)
        let hit = try #require(Self.hitView(at: point, in: harness.window))
        #expect(hit === pill, "the click reaches the pill, not the grid under it")
        #expect(pill.acceptsFirstMouse(for: nil), "the first click acts, also in a window that is not key")
        #expect(!pill.acceptsFirstResponder)
        try hit.mouseDown(with: Self.mouse(.leftMouseDown, at: point, in: harness.window))
        #expect(pill.isPressed)
        try hit.mouseUp(with: Self.mouse(.leftMouseUp, at: point, in: harness.window))
        #expect(harness.view.viewport.isAtBottom)
        #expect(!harness.view.isNewOutputPillShown, "hidden at once")
        #expect(Self.hitView(at: point, in: harness.window) !== pill, "a hidden pill takes no click")
        #expect(harness.window.firstResponder === harness.view, "the next key goes to the program")
        #expect(harness.view.selection == nil, "no text selection started under the pill")
        #expect(harness.bytes.isEmpty, "nothing reached the program")
    }

    @Test func aPressReleasedOutsideDoesNothing() throws {
        let harness = try Self.scrolledUp()
        let pill = harness.view.newOutputPill
        let point = Self.pillCentre(harness)
        let outside = CGPoint(x: point.x, y: point.y + pill.bounds.height * 2)
        try pill.mouseDown(with: Self.mouse(.leftMouseDown, at: point, in: harness.window))
        try pill.mouseDragged(with: Self.mouse(.leftMouseDragged, at: outside, in: harness.window))
        #expect(!pill.isPressed)
        try pill.mouseUp(with: Self.mouse(.leftMouseUp, at: outside, in: harness.window))
        #expect(!harness.view.viewport.isAtBottom)
        #expect(harness.view.isNewOutputPillShown)
    }

    @Test func theBottomKeyHidesIt() throws {
        let harness = try Self.scrolledUp()
        #expect(harness.view.moveViewport(.bottom))
        #expect(!harness.view.isNewOutputPillShown)
    }

    @Test func pagingDownStaysUntilTheBottom() throws {
        let harness = try Self.scrolledUp()
        #expect(harness.view.moveViewport(.pageDown))
        #expect(harness.view.isNewOutputPillShown, "still scrolled up")
        while harness.view.moveViewport(.pageDown) {}
        #expect(harness.view.viewport.isAtBottom)
        #expect(!harness.view.isNewOutputPillShown)
    }

    @Test func theWheelToTheBottomHidesIt() throws {
        let harness = try Self.scrolledUp()
        harness.scroll(lines: -1000)
        #expect(harness.view.viewport.isAtBottom)
        #expect(!harness.view.isNewOutputPillShown, "hidden before the next display frame")
    }

    @Test func theKnobToTheBottomHidesIt() throws {
        let harness = try Self.scrolledUp()
        harness.view.scrollViewport(toScrollerPosition: 1)
        #expect(!harness.view.isNewOutputPillShown)
    }

    @Test func typingHidesIt() throws {
        let harness = try Self.scrolledUp()
        harness.view.insertText("a", replacementRange: NSRange(location: NSNotFound, length: 0))
        #expect(harness.bytes == Array("a".utf8))
        #expect(harness.view.viewport.isAtBottom)
        #expect(!harness.view.isNewOutputPillShown)
    }

    @Test func theAlternateScreenHidesItAndNeverShowsIt() throws {
        let harness = try Self.scrolledUp()
        harness.feed("\u{1B}[?1049h")
        #expect(!harness.view.isNewOutputPillShown)
        harness.feed("full-screen program\r\nmore\r\n")
        #expect(!harness.view.isNewOutputPillShown)
        harness.feed("\u{1B}[?1049l")
        #expect(!harness.view.isNewOutputPillShown)
    }

    @Test func streamingKeepsItShownWithoutReadingOrMoving() throws {
        let harness = try Self.scrolledUp()
        let pill = harness.view.newOutputPill
        let frame = pill.frame
        let reads = harness.view.viewportScroll.reads
        for index in 0 ..< 30 {
            harness.feed("streamed \(index)\r\n")
            #expect(harness.view.isNewOutputPillShown)
            #expect(pill.frame == frame)
        }
        #expect(harness.view.viewportScroll.reads == reads, "no snapshot per frame for the pill")
    }

    @Test func hoverIsDroppedWhenItHides() throws {
        let harness = try Self.scrolledUp()
        let pill = harness.view.newOutputPill
        let point = Self.pillCentre(harness)
        try pill.mouseEntered(with: Self.mouse(.mouseMoved, at: point, in: harness.window))
        #expect(pill.isHovered)
        #expect(harness.view.moveViewport(.bottom))
        #expect(!pill.isHovered, "no hover left on a hidden pill")
    }

    @Test func itSitsAtTheBottomCentreClearOfTheScrollerTheFindBarAndTheHint() throws {
        let harness = try Self.scrolledUp()
        let view = harness.view
        let pill = view.newOutputPill
        #expect(view.bounds.contains(pill.frame))
        #expect(abs(pill.frame.midX - view.bounds.midX) <= 1)
        #expect(pill.frame.maxY == view.bounds.maxY - TerminalNewOutputLayout.margin)
        #expect(!pill.frame.intersects(view.overlayScroller.frame))
        let needed = try #require(pill.label.cell?.cellSize(forBounds: NSRect(
            x: 0, y: 0, width: CGFloat.greatestFiniteMagnitude, height: .greatestFiniteMagnitude
        )))
        #expect(pill.label.frame.width >= needed.width, "the label is whole")
        view.showFindBar()
        view.layoutSubtreeIfNeeded()
        let bar = try #require(view.find?.bar)
        #expect(!pill.frame.intersects(bar.frame))
        view.transfer.hintDuration = .seconds(60)
        view.transfer.showHint(TerminalTransferStrings.imageHint)
        #expect(pill.frame.maxY <= view.transfer.hintView.frame.minY - TerminalNewOutputLayout.hintSpacing)
        #expect(!pill.frame.intersects(view.transfer.hintView.frame))
    }

    @Test func voiceOverSeesAButtonThatReturnsToLive() throws {
        let harness = try Self.scrolledUp()
        let pill = harness.view.newOutputPill
        #expect(pill.isAccessibilityElement())
        #expect(pill.accessibilityRole() == .button)
        #expect(pill.accessibilityLabel() == TerminalNewOutputStrings.title)
        #expect(pill.toolTip == TerminalNewOutputStrings.help)
        #expect(pill.accessibilityPerformPress())
        #expect(harness.view.viewport.isAtBottom)
        #expect(!pill.isAccessibilityElement(), "hidden: not an element")
    }

    @Test func theSwiftTermViewHasNoPill() throws {
        let hosted = try ScrollerTestSupport.hostedSwiftTerm()
        defer { hosted.window.close() }
        let view = hosted.view
        view.feed(text: ScrollerTestSupport.lines(200))
        view.scrollUp(lines: 40)
        view.feed(text: "new line\r\n")
        func pills(in view: NSView) -> [TerminalNewOutputPill] {
            view.subviews.compactMap { $0 as? TerminalNewOutputPill } + view.subviews.flatMap { pills(in: $0) }
        }
        #expect(pills(in: view).isEmpty)
    }
}
